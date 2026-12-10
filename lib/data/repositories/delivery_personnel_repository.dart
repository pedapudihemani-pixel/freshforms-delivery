import '../../core/network/api_client.dart';
import '../../core/network/api_config.dart';
import '../../core/network/token_storage.dart';
import '../models/delivery_personnel_model.dart';
import 'auth_repository.dart';

/// Repository for Delivery Personnel Profile & KYC APIs:
/// - `GET /api/v1/delivery-personnel/me` (or `GET /api/v1/auth/profile`)
/// - `PATCH /api/v1/delivery-personnel/me` (or `PATCH /api/v1/auth/profile`)
/// - `POST /api/v1/delivery-personnel/me/image` (or `POST /api/v1/auth/profile/image`)
/// - `POST /api/v1/delivery-personnel/me/address-proof`
/// - `PATCH /api/v1/delivery-personnel/{id}/availability`
class DeliveryPersonnelRepository {
  DeliveryPersonnelRepository({ApiClient? client, TokenStorage? storage})
      : _client = client ?? ApiClient.instance,
        _storage = storage ?? TokenStorage.instance;

  final ApiClient _client;
  final TokenStorage _storage;

  Future<DeliveryPersonnelModel?> cachedProfile() async {
    final json = await _storage.readDriverProfileJson();
    return json == null ? null : DeliveryPersonnelModel.fromJson(json);
  }

  DeliveryPersonnelModel _parse(
    ApiResponse res, {
    DeliveryPersonnelModel? fallback,
  }) {
    final data = res.dataMap;
    Map<String, dynamic> driverJson;
    if (data['driver'] is Map) {
      driverJson = Map<String, dynamic>.from(data['driver'] as Map);
    } else if (data['deliveryPersonnel'] is Map) {
      driverJson = Map<String, dynamic>.from(data['deliveryPersonnel'] as Map);
    } else if (data['user'] is Map) {
      driverJson = Map<String, dynamic>.from(data['user'] as Map);
    } else {
      driverJson = Map<String, dynamic>.from(data);
    }

    final topImage = (data['profileImage'] ?? '').toString().trim();
    if (topImage.isNotEmpty &&
        (driverJson['profileImage'] == null ||
            driverJson['profileImage'].toString().trim().isEmpty)) {
      driverJson['profileImage'] = topImage;
    }

    final topAddressProof = (data['addressProof'] ?? '').toString().trim();
    if (topAddressProof.isNotEmpty &&
        (driverJson['addressProof'] == null ||
            driverJson['addressProof'].toString().trim().isEmpty)) {
      driverJson['addressProof'] = topAddressProof;
    }

    var parsed = DeliveryPersonnelModel.fromJson(driverJson);
    if (fallback != null && parsed.id.isEmpty) {
      parsed = fallback.copyWith(
        profileImage:
            topImage.isNotEmpty ? topImage : fallback.profileImage,
        addressProof: topAddressProof.isNotEmpty
            ? topAddressProof
            : fallback.addressProof,
      );
    } else {
      if (topImage.isNotEmpty && parsed.profileImage.isEmpty) {
        parsed = parsed.copyWith(profileImage: topImage);
      }
      if (topAddressProof.isNotEmpty && parsed.addressProof.isEmpty) {
        parsed = parsed.copyWith(addressProof: topAddressProof);
      }
    }
    return parsed;
  }

  /// 1. GET Delivery Driver Profile (with profileImage, addressProof & Vehicle Info)
  Future<DeliveryPersonnelModel> getProfile([String id = '']) async {
    final endpoints = <String>[
      DeliveryPersonnelEndpoints.me,
      AuthEndpoints.profile,
      if (id.trim().isNotEmpty) DeliveryPersonnelEndpoints.byId(id.trim()),
    ];

    Object? lastError;
    for (final ep in endpoints) {
      try {
        final res = await _client.get(ep);
        var model = _parse(res);
        if (model.id.isNotEmpty ||
            model.firstName.isNotEmpty ||
            model.phone.isNotEmpty) {
          if (model.addressProof.trim().isEmpty) {
            try {
              final proofModel = await getAddressProof();
              if (proofModel.addressProof.trim().isNotEmpty) {
                model = model.copyWith(addressProof: proofModel.addressProof);
              }
            } catch (_) {}
          }
          await _storage.saveDriverProfileJson(model.toJson());
          return model;
        }
      } catch (e) {
        lastError = e;
      }
    }
    if (lastError != null) throw lastError;
    throw Exception('Unable to load delivery driver profile.');
  }

  /// GET /api/v1/delivery-personnel/me/address-proof
  Future<DeliveryPersonnelModel> getAddressProof() async {
    final cached = await cachedProfile();
    final res = await _client.get(DeliveryPersonnelEndpoints.meAddressProof);
    final data = res.dataMap;
    final hasProof = data['isUploaded'] == true &&
        (data['addressProof'] ?? '').toString().trim().isNotEmpty;
    var model = _parse(res, fallback: cached);
    if (!hasProof && data['isUploaded'] == false) {
      model = model.copyWith(addressProof: '');
    }
    await _storage.saveDriverProfileJson(model.toJson());
    return model;
  }

  /// 2. PATCH Update Delivery Driver Profile + profileImage + addressProof
  Future<DeliveryPersonnelModel> updateProfile({
    String id = '',
    String? firstName,
    String? lastName,
    String? email,
    String? phone,
    String? vehicleNumber,
    String? vehicleType,
    String? profileImage,
    String? addressProof,
    bool? isAvailable,
  }) async {
    final payload = <String, dynamic>{
      if (firstName != null && firstName.trim().isNotEmpty)
        'firstName': firstName.trim(),
      if (lastName != null && lastName.trim().isNotEmpty)
        'lastName': lastName.trim(),
      if (email != null && email.trim().isNotEmpty) 'email': email.trim(),
      if (phone != null && phone.trim().isNotEmpty)
        'phone': AuthRepository.normalizePhone(phone.trim()),
      if (vehicleNumber != null) 'vehicleNumber': vehicleNumber.trim(),
      if (vehicleType != null) 'vehicleType': vehicleType.trim(),
      if (profileImage != null && profileImage.trim().isNotEmpty)
        'profileImage': profileImage.trim(),
      if (addressProof != null && addressProof.trim().isNotEmpty)
        'addressProof': addressProof.trim(),
      if (isAvailable != null) 'isAvailable': isAvailable,
    };

    final cached = await cachedProfile();
    final endpoints = <String>[
      DeliveryPersonnelEndpoints.me,
      AuthEndpoints.profile,
      if (id.trim().isNotEmpty) DeliveryPersonnelEndpoints.byId(id.trim()),
    ];

    Object? lastError;
    for (final ep in endpoints) {
      try {
        final res = await _client.patch(ep, data: payload);
        final model = _parse(res, fallback: cached);
        await _storage.saveDriverProfileJson(model.toJson());
        return model;
      } catch (e) {
        lastError = e;
      }
    }
    if (lastError != null) throw lastError;
    throw Exception('Unable to update delivery driver profile.');
  }

  /// 3. POST Upload / Update Delivery Driver Profile Image Only
  Future<DeliveryPersonnelModel> uploadProfileImage({
    required String base64Data,
    String fileName = 'driver-photo.jpg',
    String id = '',
  }) async {
    final formattedBase64 = base64Data.startsWith('data:image/')
        ? base64Data
        : 'data:image/jpeg;base64,$base64Data';

    final payload = <String, dynamic>{
      'base64Data': formattedBase64,
      'fileName': fileName.trim().isEmpty ? 'driver-photo.jpg' : fileName.trim(),
    };

    final cached = await cachedProfile();
    final endpoints = <String>[
      DeliveryPersonnelEndpoints.meImage,
      AuthEndpoints.profileImage,
    ];

    Object? lastError;
    for (final ep in endpoints) {
      try {
        final res = await _client.post(ep, data: payload);
        final model = _parse(res, fallback: cached);
        await _storage.saveDriverProfileJson(model.toJson());
        return model;
      } catch (e) {
        lastError = e;
      }
    }

    try {
      return await updateProfile(
        id: id,
        profileImage: formattedBase64,
      );
    } catch (_) {
      if (lastError != null) throw lastError;
      rethrow;
    }
  }

  /// 4. POST / PATCH / PUT Driver Address Proof Document (KYC / Aadhaar / Driving License)
  /// Upload: `POST /api/v1/delivery-personnel/me/address-proof`
  /// Edit:   `PATCH /api/v1/delivery-personnel/me/address-proof` (fallback `PUT`)
  Future<DeliveryPersonnelModel> uploadAddressProof({
    required String base64Data,
    String fileName = 'aadhaar-kyc.jpg',
    bool isEdit = false,
    String id = '',
  }) async {
    final formattedBase64 = (base64Data.startsWith('data:image/') ||
            base64Data.startsWith('http://') ||
            base64Data.startsWith('https://'))
        ? base64Data
        : 'data:image/jpeg;base64,$base64Data';

    final payload = <String, dynamic>{
      'base64Data': formattedBase64,
      'fileName': fileName.trim().isEmpty ? 'aadhaar-kyc.jpg' : fileName.trim(),
    };

    final cached = await cachedProfile();
    try {
      ApiResponse res;
      if (isEdit) {
        try {
          res = await _client.patch(
            DeliveryPersonnelEndpoints.meAddressProof,
            data: payload,
          );
        } catch (_) {
          res = await _client.put(
            DeliveryPersonnelEndpoints.meAddressProof,
            data: payload,
          );
        }
      } else {
        res = await _client.post(
          DeliveryPersonnelEndpoints.meAddressProof,
          data: payload,
        );
      }
      final model = _parse(res, fallback: cached);
      await _storage.saveDriverProfileJson(model.toJson());
      return model;
    } catch (firstErr) {
      try {
        return await updateProfile(
          id: id,
          addressProof: formattedBase64,
        );
      } catch (_) {
        throw firstErr;
      }
    }
  }

  /// 5. DELETE Driver Address Proof Document
  /// Endpoint: `DELETE /api/v1/delivery-personnel/me/address-proof`
  Future<DeliveryPersonnelModel> deleteAddressProof({String id = ''}) async {
    final cached = await cachedProfile();
    final res = await _client.delete(DeliveryPersonnelEndpoints.meAddressProof);
    final model = _parse(res, fallback: cached).copyWith(addressProof: '');
    await _storage.saveDriverProfileJson(model.toJson());
    return model;
  }

  /// Removes custom profile photo and resets to default profile picture.
  Future<DeliveryPersonnelModel> removeProfileImage({String id = ''}) async {
    final cached = await cachedProfile();
    final endpoints = <String>[
      DeliveryPersonnelEndpoints.me,
      AuthEndpoints.profile,
      if (id.trim().isNotEmpty) DeliveryPersonnelEndpoints.byId(id.trim()),
    ];

    for (final ep in endpoints) {
      try {
        final res = await _client.patch(ep, data: const {'profileImage': ''});
        final model = _parse(res, fallback: cached).copyWith(profileImage: '');
        await _storage.saveDriverProfileJson(model.toJson());
        return model;
      } catch (_) {}
    }

    if (cached != null) {
      final cleared = cached.copyWith(profileImage: '');
      await _storage.saveDriverProfileJson(cleared.toJson());
      return cleared;
    }
    return const DeliveryPersonnelModel(
      id: '',
      userId: '',
      firstName: '',
      lastName: '',
      phone: '',
      profileImage: '',
    );
  }

  bool _parseAvailabilityFlag(
    Map<String, dynamic> data, {
    required bool fallback,
  }) {
    if (data['isAvailable'] is bool) return data['isAvailable'] as bool;
    if (data['isOnDuty'] is bool) return data['isOnDuty'] as bool;
    final dutyStatus = (data['dutyStatus'] ?? '').toString().trim().toUpperCase();
    if (dutyStatus == 'ON_DUTY') return true;
    if (dutyStatus == 'OFF_DUTY') return false;
    return fallback;
  }

  /// GET /api/v1/delivery-personnel/me/availability (or /:id/availability)
  Future<DeliveryPersonnelModel> getAvailability([String id = '']) async {
    final cached = await cachedProfile();
    final endpoints = <String>[
      DeliveryPersonnelEndpoints.meAvailability,
      if (id.trim().isNotEmpty) DeliveryPersonnelEndpoints.availability(id.trim()),
    ];

    Object? lastError;
    for (final ep in endpoints) {
      try {
        final res = await _client.get(ep);
        final data = res.dataMap;
        final isAvail = _parseAvailabilityFlag(
          data,
          fallback: cached?.isAvailable ?? true,
        );
        final activeOrders = data['activeOrderCount'] is num
            ? (data['activeOrderCount'] as num).toInt()
            : int.tryParse('${data['activeOrderCount'] ?? ''}');
        final merged = cached != null
            ? cached.copyWith(
                isAvailable: isAvail,
                activeOrderCount: activeOrders ?? cached.activeOrderCount,
              )
            : _parse(res).copyWith(
                isAvailable: isAvail,
                activeOrderCount: activeOrders,
              );
        await _storage.saveDriverProfileJson(merged.toJson());
        return merged;
      } catch (e) {
        lastError = e;
      }
    }
    if (lastError != null) throw lastError;
    throw Exception('Unable to fetch duty status.');
  }

  /// PATCH /api/v1/delivery-personnel/me/availability (or /:id/availability)
  Future<DeliveryPersonnelModel> updateAvailability({
    String id = '',
    required bool isAvailable,
  }) async {
    final cached = await cachedProfile();
    final payload = {'isAvailable': isAvailable};
    final endpoints = <String>[
      DeliveryPersonnelEndpoints.meAvailability,
      if (id.trim().isNotEmpty) DeliveryPersonnelEndpoints.availability(id.trim()),
    ];

    Object? lastError;
    for (final ep in endpoints) {
      try {
        final res = await _client.patch(ep, data: payload);
        final data = res.dataMap;
        final resolvedAvail = _parseAvailabilityFlag(
          data,
          fallback: isAvailable,
        );
        final statusStr = (data['status'] ?? '').toString().trim();
        final merged = cached != null
            ? cached.copyWith(
                isAvailable: resolvedAvail,
                status: statusStr.isNotEmpty ? statusStr : cached.status,
              )
            : _parse(res).copyWith(isAvailable: resolvedAvail);
        await _storage.saveDriverProfileJson(merged.toJson());
        return merged;
      } catch (e) {
        lastError = e;
      }
    }
    try {
      return await updateProfile(id: id, isAvailable: isAvailable);
    } catch (_) {
      if (lastError != null) throw lastError;
      rethrow;
    }
  }
}
