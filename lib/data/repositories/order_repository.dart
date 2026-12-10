import '../../core/network/api_client.dart';
import '../../core/network/api_config.dart';
import '../models/order_detail_model.dart';

/// Repository for Order Details APIs:
/// - `GET /api/v1/orders/{id}`
/// - `GET /api/v1/orders/{id}/items`
/// - `GET /api/v1/orders/{id}/tracking`
/// - `GET /api/v1/orders/{id}/status-history`
class OrderRepository {
  OrderRepository({ApiClient? client}) : _client = client ?? ApiClient.instance;

  final ApiClient _client;

  /// GET /api/v1/orders/{id}
  Future<OrderDetailModel> getOrderById(String id) async {
    final res = await _client.get(OrderEndpoints.byId(id));
    final data = res.dataMap;
    final json = data['order'] is Map
        ? Map<String, dynamic>.from(data['order'] as Map)
        : data;
    return OrderDetailModel.fromJson(json);
  }

  /// GET /api/v1/orders/{id}/items
  Future<List<OrderItemModel>> getOrderItems(String id) async {
    final res = await _client.get(OrderEndpoints.items(id));
    final list = res.data is List
        ? res.data as List
        : (res.data is Map && (res.data as Map)['items'] is List
            ? (res.data as Map)['items'] as List
            : const []);
    return list
        .whereType<Map>()
        .map((m) => OrderItemModel.fromJson(Map<String, dynamic>.from(m)))
        .toList();
  }

  /// GET /api/v1/orders/{id}/tracking
  Future<OrderTrackingModel> getOrderTracking(String id) async {
    final res = await _client.get(OrderEndpoints.tracking(id));
    final data = res.dataMap;
    final json = data['tracking'] is Map
        ? Map<String, dynamic>.from(data['tracking'] as Map)
        : data;
    return OrderTrackingModel.fromJson(json);
  }

  /// GET /api/v1/orders/{id}/status-history
  Future<List<OrderStatusHistoryModel>> getOrderStatusHistory(String id) async {
    final res = await _client.get(OrderEndpoints.statusHistory(id));
    final list = res.data is List
        ? res.data as List
        : (res.data is Map && (res.data as Map)['history'] is List
            ? (res.data as Map)['history'] as List
            : const []);
    return list
        .whereType<Map>()
        .map((m) =>
            OrderStatusHistoryModel.fromJson(Map<String, dynamic>.from(m)))
        .toList();
  }

  /// Fetches the complete order details by calling:
  /// - `GET /api/v1/orders/{id}`
  /// - `GET /api/v1/orders/{id}/items`
  /// - `GET /api/v1/orders/{id}/tracking`
  /// - `GET /api/v1/orders/{id}/status-history`
  /// in parallel and merging their responses cleanly.
  Future<OrderDetailModel> getFullOrderDetails(String id) async {
    final orderFuture = getOrderById(id);
    final itemsFuture =
        getOrderItems(id).catchError((_) => const <OrderItemModel>[]);
    final trackingFuture =
        getOrderTracking(id).catchError((_) => const OrderTrackingModel());
    final historyFuture = getOrderStatusHistory(id)
        .catchError((_) => const <OrderStatusHistoryModel>[]);

    final order = await orderFuture;
    final items = await itemsFuture;
    final tracking = await trackingFuture;
    final history = await historyFuture;

    return order.copyWith(
      items: items.isNotEmpty ? items : order.items,
      tracking: tracking,
      statusHistory: history.isNotEmpty ? history : order.statusHistory,
    );
  }
}
