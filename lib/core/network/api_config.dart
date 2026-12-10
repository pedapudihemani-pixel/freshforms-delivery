import 'package:flutter/foundation.dart';

/// Central API configuration for Freshies Farms Delivery Partner App.
class ApiConfig {
  ApiConfig._();

  static const String _envBaseUrl = String.fromEnvironment('API_BASE_URL');

  /// Candidate backend URLs in priority order for Physical Android Devices
  /// (Wi-Fi LAN, USB Tethering, ADB Reverse) and Android Emulator / Web.
  static List<String> get candidateBaseUrls {
    if (_envBaseUrl.isNotEmpty) return [_envBaseUrl];
    if (kIsWeb) return ['http://localhost:3000/api/v1'];
    if (defaultTargetPlatform == TargetPlatform.android) {
      return const [
        'http://localhost:3000/api/v1',
        'http://192.168.1.35:3000/api/v1',
        'http://192.168.218.146:3000/api/v1',
        'http://10.0.2.2:3000/api/v1',
      ];
    }
    return const [
      'http://localhost:3000/api/v1',
      'http://192.168.1.35:3000/api/v1',
    ];
  }

  static String get baseUrl => candidateBaseUrls.first;

  static const Duration connectTimeout = Duration(seconds: 8);
  static const Duration receiveTimeout = Duration(seconds: 25);

  /// Account type sent to auth endpoints for this Delivery Partner app.
  static const String accountType = 'DELIVERY_PERSONNEL';

  /// Google Maps API key for Maps SDK, Geocoding, and Directions.
  static const String googleMapsApiKey = String.fromEnvironment(
    'GOOGLE_MAPS_API_KEY',
    defaultValue: 'AIzaSyAih6HI6R7RKWLQDz7pM1cFUdFt0pc1ya8',
  );
}

/// Authentication endpoints (relative to [ApiConfig.baseUrl]).
class AuthEndpoints {
  AuthEndpoints._();

  static const String login = '/auth/login';
  static const String register = '/auth/register';
  static const String refreshToken = '/auth/refresh-token';
  static const String refresh = '/auth/refresh';
  static const String logout = '/auth/logout';
  static const String forgotPassword = '/auth/forgot-password';
  static const String resetPassword = '/auth/reset-password';
  static const String changePassword = '/auth/change-password';
  static const String profile = '/auth/profile';
  static const String profileImage = '/auth/profile/image';

  static const Set<String> noRefresh = {
    login,
    register,
    refreshToken,
    refresh,
    forgotPassword,
    resetPassword,
  };
}

/// Delivery Personnel Profile endpoints (relative to [ApiConfig.baseUrl]).
class DeliveryPersonnelEndpoints {
  DeliveryPersonnelEndpoints._();

  static const String me = '/delivery-personnel/me';
  static const String meImage = '/delivery-personnel/me/image';
  static const String meAddressProof = '/delivery-personnel/me/address-proof';
  static const String meAvailability = '/delivery-personnel/me/availability';
  static String byId(String id) => '/delivery-personnel/$id';
  static String availability(String id) =>
      '/delivery-personnel/$id/availability';
}

/// Delivery Assignments endpoints (relative to [ApiConfig.baseUrl]).
class DeliveryAssignmentEndpoints {
  DeliveryAssignmentEndpoints._();

  static const String myAssignments = '/delivery-assignments/my-assignments';
  static String byId(String id) => '/delivery-assignments/$id';
  static String status(String id) => '/delivery-assignments/$id/status';
  static String cancelRequest(String id) =>
      '/delivery-assignments/$id/cancel-request';
  static String location(String id) => '/delivery-assignments/$id/location';
  static String proof(String id) => '/delivery-assignments/$id/proof';
  static String proofById(String id, String proofId) =>
      '/delivery-assignments/$id/proof/$proofId';
  static String verifyOtp(String id) => '/delivery-assignments/$id/verify-otp';
}

/// Order Details endpoints (relative to [ApiConfig.baseUrl]).
class OrderEndpoints {
  OrderEndpoints._();

  static String byId(String id) => '/orders/$id';
  static String items(String id) => '/orders/$id/items';
  static String tracking(String id) => '/orders/$id/tracking';
  static String statusHistory(String id) => '/orders/$id/status-history';
  static String verifyOtp(String id) => '/orders/$id/verify-otp';
}

/// Notifications endpoints (relative to [ApiConfig.baseUrl]).
class NotificationEndpoints {
  NotificationEndpoints._();

  static const String list = '/notifications';
  static String markRead(String id) => '/notifications/$id/read';
  static const String readAll = '/notifications/read-all';
  static String delete(String id) => '/notifications/$id';
}

/// Order-linked Customer <-> Delivery Partner Chat endpoints.
class ChatEndpoints {
  ChatEndpoints._();

  // GET
  static String orderRoom(String orderId) => '/chat/orders/$orderId/room';
  static String orderMessages(String orderId) => '/chat/orders/$orderId/messages';
  static String orderUnreadCount(String orderId) =>
      '/chat/orders/$orderId/unread-count';
  static String unreadCount(String orderId) => orderUnreadCount(orderId);

  // POST
  static String sendMessage(String orderId) => '/chat/orders/$orderId/messages';

  // EDIT (PATCH / PUT)
  static String editMessage(String messageId) => '/chat/messages/$messageId';
  static String editOrderMessage(String orderId, String messageId) =>
      '/chat/orders/$orderId/messages/$messageId';
  static String markMessageRead(String messageId) =>
      '/chat/messages/$messageId/read';
  static String orderReadAll(String orderId) => '/chat/orders/$orderId/read-all';
  static String markAllRead(String orderId) => orderReadAll(orderId);

  // DELETE
  static String deleteMessage(String messageId) => '/chat/messages/$messageId';
  static String deleteOrderMessage(String orderId, String messageId) =>
      '/chat/orders/$orderId/messages/$messageId';
  static String clearOrderMessages(String orderId) =>
      '/chat/orders/$orderId/messages';
}
