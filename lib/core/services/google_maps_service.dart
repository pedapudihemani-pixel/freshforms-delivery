import 'dart:math' as math;
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../data/models/delivery_assignment_model.dart';
import '../../data/models/order_detail_model.dart';
import '../network/api_client.dart';
import '../network/api_config.dart';
import '../utils/app_ui.dart';

class GeocodedPlace {
  final String placeId;
  final String title;
  final double latitude;
  final double longitude;
  final String formattedAddress;

  const GeocodedPlace({
    this.placeId = '',
    this.title = '',
    required this.latitude,
    required this.longitude,
    this.formattedAddress = '',
  });
}

class ResolvedRouteEndpoints {
  final LatLng? storeLatLng;
  final String storeName;
  final String storeAddress;
  final LatLng? driverLatLng;
  final String driverAddress;
  final LatLng? customerLatLng;
  final String customerAddress;

  const ResolvedRouteEndpoints({
    this.storeLatLng,
    this.storeName = '',
    this.storeAddress = '',
    this.driverLatLng,
    this.driverAddress = '',
    this.customerLatLng,
    this.customerAddress = '',
  });
}

class GoogleMapsService {
  GoogleMapsService._();
  static final GoogleMapsService instance = GoogleMapsService._();

  static const String googleMapsApiKey = ApiConfig.googleMapsApiKey;

  final Dio _dio = Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 12),
      receiveTimeout: const Duration(seconds: 12),
      headers: const {
        'Accept': 'application/json',
        'Accept-Language': 'en',
        'User-Agent': 'FreshiesFarmsDeliveryApp/1.0',
      },
    ),
  );

  final Map<String, LatLng> _geocodeCache = <String, LatLng>{};
  final Map<String, GeocodedPlace> _reverseCache = <String, GeocodedPlace>{};

  bool isValidCoord(double? lat, double? lng) =>
      lat != null &&
      lng != null &&
      lat.abs() > 0.01 &&
      lng.abs() > 0.01 &&
      lat.abs() <= 90 &&
      lng.abs() <= 180;

  Future<Map<String, dynamic>> getStoreSettings() async {
    try {
      final res = await ApiClient.instance.get('/store-settings', auth: false);
      return res.dataMap;
    } catch (_) {
      return const <String, dynamic>{};
    }
  }

  Future<bool> ensureLocationPermission({BuildContext? context}) async {
    try {
      final enabled = await Geolocator.isLocationServiceEnabled();
      if (!enabled) {
        if (context != null && context.mounted) {
          AppSnackBar.warning(
            context,
            'Please enable GPS Location Services on your device.',
          );
        }
        return false;
      }
      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) {
        perm = await Geolocator.requestPermission();
      }
      if (perm == LocationPermission.denied ||
          perm == LocationPermission.deniedForever) {
        if (context != null && context.mounted) {
          AppSnackBar.warning(
            context,
            'Location permission is required for live delivery navigation.',
          );
        }
        return false;
      }
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<Position?> getCurrentPosition({BuildContext? context}) async {
    try {
      final ok = await ensureLocationPermission(context: context);
      if (!ok) return null;
      try {
        final pos = await Geolocator.getCurrentPosition(
          desiredAccuracy: LocationAccuracy.bestForNavigation,
          timeLimit: const Duration(seconds: 7),
        );
        if (isValidCoord(pos.latitude, pos.longitude)) return pos;
      } catch (_) {}
      final last = await Geolocator.getLastKnownPosition();
      if (last != null && isValidCoord(last.latitude, last.longitude)) {
        return last;
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  Stream<Position> getPositionStream({int distanceFilterMeters = 5}) =>
      Geolocator.getPositionStream(
        locationSettings: LocationSettings(
          accuracy: LocationAccuracy.bestForNavigation,
          distanceFilter: distanceFilterMeters,
        ),
      );

  /// Resolves Store Hub, Live Driver, and Customer Destination strictly from
  /// Backend APIs + multi-step Geocoding, rejecting invalid (0,0) coordinates.
  Future<ResolvedRouteEndpoints> resolveEndpoints({
    required DeliveryAssignmentModel assignment,
    OrderDetailModel? order,
    LatLng? currentStoreLatLng,
    String currentStoreName = '',
    String currentStoreAddress = '',
    LatLng? currentDriverLatLng,
  }) async {
    LatLng? storeLatLng = currentStoreLatLng;
    var storeName = currentStoreName;
    var storeAddress = currentStoreAddress;
    LatLng? driverLatLng = currentDriverLatLng;

    final tracking = order?.tracking;
    final addr = assignment.deliveryAddress.addressLine1.isNotEmpty
        ? assignment.deliveryAddress
        : (order?.deliveryAddress ?? assignment.deliveryAddress);

    if (storeLatLng == null) {
      if (isValidCoord(tracking?.storeLatitude, tracking?.storeLongitude)) {
        storeLatLng =
            LatLng(tracking!.storeLatitude!, tracking.storeLongitude!);
      }
      if (tracking != null &&
          tracking.storeName.isNotEmpty &&
          storeName.isEmpty) {
        storeName = tracking.storeName;
      }
      if (tracking != null &&
          tracking.storeAddress.isNotEmpty &&
          storeAddress.isEmpty) {
        storeAddress = tracking.storeAddress;
      }
    }

    if (storeLatLng == null || storeName.isEmpty) {
      final settings = await getStoreSettings();
      if (settings.isNotEmpty) {
        final sLat = _toDouble(settings['latitude'] ?? settings['lat']);
        final sLng = _toDouble(settings['longitude'] ?? settings['lng']);
        final sName = (settings['storeName'] ?? '').toString().trim();
        final sAddr = (settings['address'] ?? '').toString().trim();
        if (sName.isNotEmpty && storeName.isEmpty) storeName = sName;
        if (sAddr.isNotEmpty && storeAddress.isEmpty) storeAddress = sAddr;
        if (storeLatLng == null) {
          if (isValidCoord(sLat, sLng)) {
            storeLatLng = LatLng(sLat!, sLng!);
          } else if (sAddr.isNotEmpty) {
            storeLatLng = await geocodeAddress(sAddr);
          }
        }
      }
    }

    if (storeLatLng != null && storeAddress.isEmpty) {
      final place =
          await reverseGeocode(storeLatLng.latitude, storeLatLng.longitude);
      if (place != null && place.formattedAddress.isNotEmpty) {
        storeAddress = place.formattedAddress;
      }
    }

    if (driverLatLng == null &&
        isValidCoord(tracking?.driverLatitude, tracking?.driverLongitude)) {
      driverLatLng =
          LatLng(tracking!.driverLatitude!, tracking.driverLongitude!);
    }

    var driverAddress = '';
    if (driverLatLng != null) {
      final place =
          await reverseGeocode(driverLatLng.latitude, driverLatLng.longitude);
      if (place != null && place.formattedAddress.isNotEmpty) {
        driverAddress = place.formattedAddress;
      }
    }

    LatLng? customerLatLng;
    if (isValidCoord(addr.latitude, addr.longitude)) {
      customerLatLng = LatLng(addr.latitude!, addr.longitude!);
    } else if (isValidCoord(
        tracking?.customerLatitude, tracking?.customerLongitude)) {
      customerLatLng =
          LatLng(tracking!.customerLatitude!, tracking.customerLongitude!);
    }

    // Progressive multi-query geocoding if coordinates were not stored or were (0,0)
    if (customerLatLng == null) {
      final rawQueries = <String>[
        if (addr.fullAddress.trim().length > 6) addr.fullAddress.trim(),
        [
          if (addr.addressLine2.trim().length > 2) addr.addressLine2.trim(),
          if (addr.landmark.trim().length > 2) addr.landmark.trim(),
          if (addr.city.trim().length > 2) addr.city.trim(),
          if (addr.state.trim().length > 2) addr.state.trim(),
          if (addr.postalCode.trim().length == 6) addr.postalCode.trim(),
        ].join(', '),
        [
          if (addr.city.trim().length > 2) addr.city.trim(),
          if (addr.state.trim().length > 2) addr.state.trim(),
        ].join(', '),
        if (addr.postalCode.trim().length == 6)
          '${addr.postalCode.trim()}, India',
        if (tracking != null && tracking.customerCity.trim().length > 2)
          [
            if (tracking.customerAddressLine.trim().length > 2)
              tracking.customerAddressLine.trim(),
            tracking.customerCity.trim(),
          ].join(', '),
        if (addr.state.trim().isNotEmpty) 'Visakhapatnam, ${addr.state.trim()}',
        if (addr.state.trim().isNotEmpty) '${addr.state.trim()}, India',
      ];

      final seen = <String>{};
      for (final q in rawQueries) {
        final trimmed = q.trim();
        if (trimmed.isEmpty || !seen.add(trimmed.toLowerCase())) continue;
        final candidate = await geocodeAddress(trimmed);
        if (candidate != null) {
          customerLatLng = candidate;
          break;
        }
      }
    }

    var customerAddress = addr.fullAddress;
    if (customerAddress.isEmpty && tracking != null) {
      customerAddress = [
        if (tracking.customerAddressLine.isNotEmpty)
          tracking.customerAddressLine,
        if (tracking.customerLandmark.isNotEmpty)
          'Near ${tracking.customerLandmark}',
        if (tracking.customerCity.isNotEmpty) tracking.customerCity,
      ].join(', ');
    }
    if (customerAddress.isEmpty && customerLatLng != null) {
      final place = await reverseGeocode(
        customerLatLng.latitude,
        customerLatLng.longitude,
      );
      if (place != null && place.formattedAddress.isNotEmpty) {
        customerAddress = place.formattedAddress;
      }
    }

    return ResolvedRouteEndpoints(
      storeLatLng: storeLatLng,
      storeName: storeName,
      storeAddress: storeAddress,
      driverLatLng: driverLatLng,
      driverAddress: driverAddress,
      customerLatLng: customerLatLng,
      customerAddress: customerAddress,
    );
  }

  void fitMapBounds(
    GoogleMapController? ctrl,
    List<LatLng> points, {
    double padding = 56,
  }) {
    final valid =
        points.where((p) => isValidCoord(p.latitude, p.longitude)).toList();
    if (ctrl == null || valid.isEmpty) return;

    // If points span >80 km (e.g. Store Hub in another city), focus on the last 2 points (Driver & Customer)
    var active = valid;
    if (valid.length >= 2 && distanceKm(valid.first, valid.last) > 80) {
      active = [valid.last];
      if (valid.length == 3 &&
          distanceKm(valid[1], valid.last) <= 80) {
        active = [valid[1], valid.last];
      }
    }

    if (active.length == 1) {
      ctrl.animateCamera(CameraUpdate.newLatLngZoom(active.first, 15.2));
      return;
    }
    var minLat = active.first.latitude, maxLat = active.first.latitude;
    var minLng = active.first.longitude, maxLng = active.first.longitude;
    for (final p in active.skip(1)) {
      minLat = math.min(minLat, p.latitude);
      maxLat = math.max(maxLat, p.latitude);
      minLng = math.min(minLng, p.longitude);
      maxLng = math.max(maxLng, p.longitude);
    }
    if ((maxLat - minLat).abs() < 0.0005 && (maxLng - minLng).abs() < 0.0005) {
      ctrl.animateCamera(CameraUpdate.newLatLngZoom(active.first, 15.2));
      return;
    }
    try {
      ctrl.animateCamera(
        CameraUpdate.newLatLngBounds(
          LatLngBounds(
            southwest: LatLng(minLat, minLng),
            northeast: LatLng(maxLat, maxLng),
          ),
          padding,
        ),
      );
    } catch (_) {
      ctrl.animateCamera(CameraUpdate.newLatLngZoom(active.last, 14.5));
    }
  }

  Future<void> openExternalMaps({
    BuildContext? context,
    LatLng? origin,
    LatLng? dest,
    String? address,
  }) async {
    LatLng? activeOrigin =
        (origin != null && isValidCoord(origin.latitude, origin.longitude))
            ? origin
            : null;
    if (activeOrigin == null) {
      final pos = await getCurrentPosition(context: context);
      if (pos != null) {
        activeOrigin = LatLng(pos.latitude, pos.longitude);
      }
    }

    LatLng? activeDest =
        (dest != null && isValidCoord(dest.latitude, dest.longitude))
            ? dest
            : null;
    if (activeDest == null && address != null && address.trim().isNotEmpty) {
      activeDest = await geocodeAddress(address);
    }

    Uri uri;
    if (activeOrigin != null && activeDest != null) {
      uri = Uri.parse(
        'https://www.google.com/maps/dir/?api=1&origin=${activeOrigin.latitude},${activeOrigin.longitude}&destination=${activeDest.latitude},${activeDest.longitude}&travelmode=driving',
      );
    } else if (activeDest != null) {
      uri = Uri.parse(
        'https://www.google.com/maps/dir/?api=1&destination=${activeDest.latitude},${activeDest.longitude}&travelmode=driving',
      );
    } else if (address != null && address.trim().isNotEmpty) {
      final q = Uri.encodeComponent(address.trim());
      if (activeOrigin != null) {
        uri = Uri.parse(
          'https://www.google.com/maps/dir/?api=1&origin=${activeOrigin.latitude},${activeOrigin.longitude}&destination=$q&travelmode=driving',
        );
      } else {
        uri = Uri.parse(
          'https://www.google.com/maps/dir/?api=1&destination=$q&travelmode=driving',
        );
      }
    } else {
      if (context != null && context.mounted) {
        AppSnackBar.warning(context, 'Customer delivery address unavailable.');
      }
      return;
    }

    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  Future<GeocodedPlace?> reverseGeocode(double lat, double lng) async {
    if (!isValidCoord(lat, lng)) return null;
    final key = '${lat.toStringAsFixed(5)},${lng.toStringAsFixed(5)}';
    if (_reverseCache[key] != null) return _reverseCache[key];

    try {
      final res = await _dio.get<Map<String, dynamic>>(
        'https://maps.googleapis.com/maps/api/geocode/json',
        queryParameters: {'latlng': '$lat,$lng', 'key': googleMapsApiKey},
      );
      final results = res.data?['results'];
      if (res.data?['status'] == 'OK' && results is List && results.isNotEmpty) {
        final first = Map<String, dynamic>.from(results.first as Map);
        final formatted = (first['formatted_address'] ?? '').toString().trim();
        if (formatted.isNotEmpty) {
          final place = GeocodedPlace(
            placeId: (first['place_id'] ?? '').toString(),
            title: formatted.split(',').first.trim(),
            latitude: lat,
            longitude: lng,
            formattedAddress: formatted,
          );
          return _reverseCache[key] = place;
        }
      }
    } catch (_) {}

    try {
      final res = await _dio.get<Map<String, dynamic>>(
        'https://nominatim.openstreetmap.org/reverse',
        queryParameters: {
          'format': 'jsonv2',
          'lat': lat,
          'lon': lng,
          'zoom': 18,
          'addressdetails': 1,
        },
      );
      final display = (res.data?['display_name'] ?? '').toString().trim();
      if (display.isNotEmpty) {
        final place = GeocodedPlace(
          placeId: (res.data?['place_id'] ?? '').toString(),
          title: display.split(',').first.trim(),
          latitude: lat,
          longitude: lng,
          formattedAddress: display,
        );
        return _reverseCache[key] = place;
      }
    } catch (_) {}

    return null;
  }

  Future<LatLng?> geocodeAddress(String rawAddress) async {
    final q = rawAddress.trim();
    if (q.isEmpty) return null;
    final key = q.toLowerCase();
    if (_geocodeCache[key] != null) return _geocodeCache[key];

    // 1. Photon (OSM-backed, fast, no strict 1-req/sec rate limit)
    try {
      final res = await _dio.get<Map<String, dynamic>>(
        'https://photon.komoot.io/api/',
        queryParameters: {'q': q, 'limit': 1, 'lang': 'en'},
      );
      final features = res.data?['features'];
      if (features is List && features.isNotEmpty && features.first is Map) {
        final coords =
            (features.first as Map)['geometry']?['coordinates'];
        if (coords is List && coords.length >= 2) {
          final lng = _toDouble(coords[0]);
          final lat = _toDouble(coords[1]);
          if (isValidCoord(lat, lng)) {
            return _geocodeCache[key] = LatLng(lat!, lng!);
          }
        }
      }
    } catch (_) {}

    // 2. OpenStreetMap Nominatim
    try {
      final res = await _dio.get<List<dynamic>>(
        'https://nominatim.openstreetmap.org/search',
        queryParameters: {
          'q': q,
          'format': 'jsonv2',
          'limit': 1,
          'countrycodes': 'in',
        },
      );
      final list = res.data;
      if (list != null && list.isNotEmpty && list.first is Map) {
        final item = list.first as Map;
        final lat = _toDouble(item['lat']), lng = _toDouble(item['lon']);
        if (isValidCoord(lat, lng)) {
          return _geocodeCache[key] = LatLng(lat!, lng!);
        }
      }
    } catch (_) {}

    // 3. Google Geocoding fallback
    try {
      final res = await _dio.get<Map<String, dynamic>>(
        'https://maps.googleapis.com/maps/api/geocode/json',
        queryParameters: {'address': q, 'key': googleMapsApiKey, 'region': 'in'},
      );
      final results = res.data?['results'];
      if (res.data?['status'] == 'OK' && results is List && results.isNotEmpty) {
        final loc = (results.first as Map)['geometry']?['location'];
        if (loc is Map) {
          final lat = _toDouble(loc['lat']), lng = _toDouble(loc['lng']);
          if (isValidCoord(lat, lng)) {
            return _geocodeCache[key] = LatLng(lat!, lng!);
          }
        }
      }
    } catch (_) {}
    return null;
  }

  Future<List<LatLng>> getRoutePolyline(LatLng origin, LatLng dest) async {
    if (!isValidCoord(origin.latitude, origin.longitude) ||
        !isValidCoord(dest.latitude, dest.longitude)) {
      return const [];
    }

    // 1. OSRM road-following driving route (free, accurate A-to-Z street routing)
    try {
      final res = await _dio.get<Map<String, dynamic>>(
        'https://router.project-osrm.org/route/v1/driving/${origin.longitude},${origin.latitude};${dest.longitude},${dest.latitude}',
        queryParameters: const {'overview': 'full', 'geometries': 'polyline'},
      );
      final routes = res.data?['routes'];
      if (res.data?['code'] == 'Ok' && routes is List && routes.isNotEmpty) {
        final geom = (routes.first as Map)['geometry'];
        if (geom is String && geom.isNotEmpty) {
          final decoded = _decodePolyline(geom);
          if (decoded.isNotEmpty) return decoded;
        }
      }
    } catch (_) {}

    // 2. Google Directions fallback
    if (!kIsWeb) {
      try {
        final res = await _dio.get<Map<String, dynamic>>(
          'https://maps.googleapis.com/maps/api/directions/json',
          queryParameters: {
            'origin': '${origin.latitude},${origin.longitude}',
            'destination': '${dest.latitude},${dest.longitude}',
            'mode': 'driving',
            'key': googleMapsApiKey,
          },
        );
        final routes = res.data?['routes'];
        if (res.data?['status'] == 'OK' && routes is List && routes.isNotEmpty) {
          final pts = (routes.first as Map)['overview_polyline']?['points'];
          if (pts is String && pts.isNotEmpty) {
            final decoded = _decodePolyline(pts);
            if (decoded.isNotEmpty) return decoded;
          }
        }
      } catch (_) {}
    }

    return <LatLng>[origin, dest];
  }

  /// Calculates total polyline road distance in kilometers.
  double routeDistanceKm(List<LatLng> points) {
    if (points.length < 2) return 0.0;
    double total = 0.0;
    for (int i = 0; i < points.length - 1; i++) {
      total += distanceKm(points[i], points[i + 1]);
    }
    return total;
  }

  double distanceKm(LatLng a, LatLng b) =>
      Geolocator.distanceBetween(
          a.latitude, a.longitude, b.latitude, b.longitude) /
      1000.0;

  double bearingBetween(LatLng start, LatLng end) => Geolocator.bearingBetween(
      start.latitude, start.longitude, end.latitude, end.longitude);

  double? _toDouble(dynamic v) =>
      v is num ? v.toDouble() : (v == null ? null : double.tryParse('$v'));

  List<LatLng> _decodePolyline(String encoded) {
    final pts = <LatLng>[];
    int i = 0, lat = 0, lng = 0;
    while (i < encoded.length) {
      int b, shift = 0, res = 0;
      do {
        b = encoded.codeUnitAt(i++) - 63;
        res |= (b & 0x1f) << shift;
        shift += 5;
      } while (b >= 0x20 && i < encoded.length);
      lat += (res & 1) != 0 ? ~(res >> 1) : (res >> 1);

      shift = 0;
      res = 0;
      if (i >= encoded.length) break;
      do {
        b = encoded.codeUnitAt(i++) - 63;
        res |= (b & 0x1f) << shift;
        shift += 5;
      } while (b >= 0x20 && i < encoded.length);
      lng += (res & 1) != 0 ? ~(res >> 1) : (res >> 1);
      pts.add(LatLng(lat / 1E5, lng / 1E5));
    }
    return pts;
  }
}
