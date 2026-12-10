import '../../core/network/api_client.dart';
import '../../core/network/api_config.dart';
import '../models/notification_model.dart';
import '../models/paginated_result.dart';

/// Repository for Notifications APIs:
/// - `GET /api/v1/notifications`
/// - `PATCH /api/v1/notifications/{id}/read`
/// - `PATCH /api/v1/notifications/read-all`
/// - `DELETE /api/v1/notifications/{id}`
class NotificationRepository {
  NotificationRepository({ApiClient? client})
      : _client = client ?? ApiClient.instance;

  final ApiClient _client;

  /// GET /api/v1/notifications
  Future<PaginatedResult<NotificationModel>> getNotifications({
    int page = 1,
    int limit = 20,
    bool unreadOnly = false,
  }) async {
    final res = await _client.get(
      NotificationEndpoints.list,
      query: {
        'page': page,
        'limit': limit,
        if (unreadOnly) 'unreadOnly': true,
      },
    );
    return PaginatedResult.fromResponse(
      res.data,
      res.meta,
      NotificationModel.fromJson,
    );
  }

  Future<int> getUnreadCount() async {
    final result = await getNotifications(limit: 1, unreadOnly: true);
    return result.total;
  }

  /// PATCH /api/v1/notifications/{id}/read
  Future<void> markAsRead(String id) =>
      _client.patch(NotificationEndpoints.markRead(id));

  /// PATCH /api/v1/notifications/read-all
  Future<void> markAllAsRead() => _client.patch(NotificationEndpoints.readAll);

  /// DELETE /api/v1/notifications/{id}
  Future<void> deleteNotification(String id) =>
      _client.delete(NotificationEndpoints.delete(id));
}
