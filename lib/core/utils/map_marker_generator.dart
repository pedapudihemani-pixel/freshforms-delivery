import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

class MapMarkerGenerator {
  MapMarkerGenerator._();

  static BitmapDescriptor? _store;
  static BitmapDescriptor? _driver;
  static BitmapDescriptor? _customer;

  static Future<
      ({
        BitmapDescriptor? store,
        BitmapDescriptor? driver,
        BitmapDescriptor? customer,
      })> loadAll() async {
    try {
      final res = await Future.wait([
        storeMarker(),
        driverMarker(),
        customerMarker(),
      ]);
      return (store: res[0], driver: res[1], customer: res[2]);
    } catch (_) {
      return (store: null, driver: null, customer: null);
    }
  }

  static Future<BitmapDescriptor> storeMarker() async =>
      _store ??= await _buildPin(
        primary: const Color(0xFF0C831F),
        badge: const Color(0xFF064E3B),
        icon: Icons.storefront_rounded,
        label: 'PICKUP',
      );

  static Future<BitmapDescriptor> driverMarker() async =>
      _driver ??= await _buildPin(
        primary: const Color(0xFFEA580C),
        badge: const Color(0xFF9A3412),
        icon: Icons.electric_moped_rounded,
        label: 'RIDER',
      );

  static Future<BitmapDescriptor> customerMarker() async =>
      _customer ??= await _buildPin(
        primary: const Color(0xFFDC2626),
        badge: const Color(0xFF7F1D1D),
        icon: Icons.location_on_rounded,
        label: 'DROP',
      );

  static Future<BitmapDescriptor> _buildPin({
    required Color primary,
    required Color badge,
    required IconData icon,
    required String label,
  }) async {
    const w = 136.0, h = 156.0, cx = w / 2, cy = 54.0, r = 38.0;
    final rec = ui.PictureRecorder();
    final c = Canvas(rec);

    c.drawOval(
      Rect.fromCenter(center: const Offset(cx, h - 18), width: 42, height: 12),
      Paint()
        ..color = Colors.black.withOpacity(0.24)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
    );

    final tail = Path()
      ..moveTo(cx - 17, cy + 25)
      ..lineTo(cx, h - 18)
      ..lineTo(cx + 17, cy + 25)
      ..close();
    c.drawPath(tail, Paint()..color = primary);
    c.drawCircle(const Offset(cx, cy), r + 4, Paint()..color = Colors.white);
    c.drawCircle(const Offset(cx, cy), r, Paint()..color = primary);
    c.drawCircle(const Offset(cx, cy), r - 8, Paint()..color = Colors.white);

    final ip = TextPainter(
      text: TextSpan(
        text: String.fromCharCode(icon.codePoint),
        style: TextStyle(
          fontSize: 34,
          fontFamily: icon.fontFamily,
          package: icon.fontPackage,
          color: primary,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    ip.paint(c, Offset(cx - ip.width / 2, cy - ip.height / 2));

    final lp = TextPainter(
      text: TextSpan(
        text: label,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 13,
          fontWeight: FontWeight.w900,
          letterSpacing: 0.7,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final rr = RRect.fromRectAndRadius(
      Rect.fromCenter(
          center: const Offset(cx, 14), width: lp.width + 18, height: 22),
      const Radius.circular(11),
    );
    c.drawRRect(rr, Paint()..color = badge);
    lp.paint(c, Offset(cx - lp.width / 2, 14 - lp.height / 2));

    final img = await rec.endRecording().toImage(w.toInt(), h.toInt());
    final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
    return BitmapDescriptor.fromBytes(bytes!.buffer.asUint8List());
  }
}
