import '../../core/network/api_client.dart';
import '../../core/network/api_config.dart';
import '../models/chat_models.dart';

class ChatMessagesPayload {
  final ChatRoomModel? room;
  final List<ChatMessageModel> items;
  final int unreadCount;

  const ChatMessagesPayload({
    this.room,
    this.items = const [],
    this.unreadCount = 0,
  });
}

class ChatRepository {
  ChatRepository({ApiClient? client}) : _client = client ?? ApiClient.instance;

  final ApiClient _client;

  /// GET /api/v1/chat/orders/:orderId/room
  Future<ChatRoomModel> getRoom(String orderId) async {
    final res = await _client.get(ChatEndpoints.orderRoom(orderId));
    return ChatRoomModel.fromJson(res.dataMap);
  }

  /// GET /api/v1/chat/orders/:orderId/messages
  Future<ChatMessagesPayload> getMessages(
    String orderId, {
    int page = 1,
    int limit = 100,
  }) async {
    final res = await _client.get(
      ChatEndpoints.orderMessages(orderId),
      query: {'page': page, 'limit': limit},
    );
    final data = res.dataMap;
    ChatRoomModel? room;
    if (data['room'] is Map) {
      room = ChatRoomModel.fromJson(
        Map<String, dynamic>.from(data['room'] as Map),
      );
    }

    List<ChatMessageModel> parseList(Map<String, dynamic> d, dynamic rawData) {
      final rawItems = d['items'] is List
          ? d['items'] as List
          : (d['messages'] is List
              ? d['messages'] as List
              : (d['records'] is List
                  ? d['records'] as List
                  : (rawData is List ? rawData : const [])));
      return rawItems
          .whereType<Map>()
          .map((e) => ChatMessageModel.fromJson(Map<String, dynamic>.from(e)))
          .toList();
    }

    final items = parseList(data, res.data);

    // If backend paginated messages (e.g. > limit), fetch remaining pages so latest messages always show.
    final meta = res.meta is Map
        ? Map<String, dynamic>.from(res.meta as Map)
        : const <String, dynamic>{};
    final totalPages = meta['totalPages'] is num
        ? (meta['totalPages'] as num).toInt()
        : int.tryParse('${meta['totalPages'] ?? 1}') ?? 1;
    if (page == 1 && totalPages > 1) {
      final maxPages = totalPages > 5 ? 5 : totalPages;
      for (var p = 2; p <= maxPages; p++) {
        try {
          final nextRes = await _client.get(
            ChatEndpoints.orderMessages(orderId),
            query: {'page': p, 'limit': limit},
          );
          items.addAll(parseList(nextRes.dataMap, nextRes.data));
        } catch (_) {
          break;
        }
      }
    }

    items.sort((a, b) => a.createdAt.compareTo(b.createdAt));

    final unread = data['unreadCount'] is int
        ? data['unreadCount'] as int
        : int.tryParse('${data['unreadCount'] ?? 0}') ?? 0;

    return ChatMessagesPayload(
      room: room,
      items: items,
      unreadCount: unread,
    );
  }

  /// POST /api/v1/chat/orders/:orderId/messages
  Future<ChatMessageModel> sendMessage({
    required String orderId,
    required String messageText,
    required String clientMessageId,
    String messageType = 'TEXT',
  }) async {
    final res = await _client.post(
      ChatEndpoints.orderMessages(orderId),
      data: {
        'messageText': messageText,
        'messageType': messageType,
        'clientMessageId': clientMessageId,
      },
    );
    final data = res.dataMap;
    if (data['message'] is Map) {
      return ChatMessageModel.fromJson(
        Map<String, dynamic>.from(data['message'] as Map),
      );
    }
    return ChatMessageModel.fromJson(data);
  }

  /// PATCH / PUT /api/v1/chat/orders/:orderId/messages/:messageId
  /// (fallback: /api/v1/chat/messages/:messageId)
  Future<ChatMessageModel> editMessage({
    required String orderId,
    required String messageId,
    required String messageText,
  }) async {
    final payload = {'messageText': messageText};
    ApiResponse res;
    try {
      res = await _client.patch(
        ChatEndpoints.editOrderMessage(orderId, messageId),
        data: payload,
      );
    } catch (_) {
      try {
        res = await _client.patch(
          ChatEndpoints.editMessage(messageId),
          data: payload,
        );
      } catch (_) {
        res = await _client.put(
          ChatEndpoints.editMessage(messageId),
          data: payload,
        );
      }
    }
    final data = res.dataMap;
    final parsed = data['message'] is Map
        ? ChatMessageModel.fromJson(
            Map<String, dynamic>.from(data['message'] as Map),
          )
        : ChatMessageModel.fromJson(data);
    return parsed.copyWith(isEdited: true);
  }

  /// DELETE /api/v1/chat/orders/:orderId/messages/:messageId
  /// (fallback: /api/v1/chat/messages/:messageId)
  Future<void> deleteMessage({
    required String orderId,
    required String messageId,
  }) async {
    try {
      await _client.delete(
        ChatEndpoints.deleteOrderMessage(orderId, messageId),
      );
    } catch (_) {
      await _client.delete(ChatEndpoints.deleteMessage(messageId));
    }
  }

  /// DELETE /api/v1/chat/orders/:orderId/messages (clears all messages sent by current user)
  Future<void> clearMyMessages(String orderId) async {
    await _client.delete(ChatEndpoints.clearOrderMessages(orderId));
  }

  /// PATCH /api/v1/chat/messages/:messageId/read
  Future<void> markMessageRead(String messageId) async {
    if (messageId.trim().isEmpty) return;
    await _client.patch(ChatEndpoints.markMessageRead(messageId));
  }

  /// PATCH /api/v1/chat/orders/:orderId/read-all
  Future<void> markAllRead(String orderId) async {
    await _client.patch(ChatEndpoints.markAllRead(orderId));
  }

  /// GET /api/v1/chat/orders/:orderId/unread-count
  Future<int> getUnreadCount(String orderId) async {
    try {
      final res = await _client.get(ChatEndpoints.unreadCount(orderId));
      final data = res.dataMap;
      if (data['unreadCount'] is num) {
        return (data['unreadCount'] as num).toInt();
      }
      return int.tryParse('${data['unreadCount'] ?? 0}') ?? 0;
    } catch (_) {
      return 0;
    }
  }
}
