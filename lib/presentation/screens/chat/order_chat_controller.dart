import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/network/token_storage.dart';
import '../../../data/models/chat_models.dart';
import '../../../data/repositories/chat_repository.dart';

class OrderChatController extends ChangeNotifier with WidgetsBindingObserver {
  OrderChatController({
    required this.orderId,
    this.orderNumber = '',
    this.initialCustomerName = '',
    this.initialCustomerPhone = '',
    this.initialCustomerProfileImage = '',
    ChatRepository? repository,
  }) : _repository = repository ?? ChatRepository();

  final String orderId;
  final String orderNumber;
  final String initialCustomerName;
  final String initialCustomerPhone;
  final String initialCustomerProfileImage;
  final ChatRepository _repository;

  ChatRoomModel? _room;
  final List<ChatMessageModel> _messages = [];
  bool _isLoading = true;
  bool _isConnected = false;
  bool _isCustomerTyping = false;
  bool _isSending = false;
  String? _errorMessage;

  WebSocket? _socket;
  StreamSubscription? _socketSub;
  Timer? _reconnectTimer;
  Timer? _fallbackPollTimer;
  Timer? _typingClearTimer;
  Timer? _typingSendDebounce;
  bool _lastSentTyping = false;
  bool _disposed = false;
  bool _isInForeground = true;
  int _reconnectAttempts = 0;

  ChatRoomModel? get room => _room;
  List<ChatMessageModel> get messages => List.unmodifiable(_messages);
  bool get isLoading => _isLoading;
  bool get isConnected => _isConnected;
  bool get isCustomerTyping => _isCustomerTyping;
  bool get isSending => _isSending;
  String? get errorMessage => _errorMessage;

  bool get canSendMessages {
    if (_room == null) return true;
    return _room!.canSendMessages && !_room!.isClosed;
  }

  String get displayCustomerName {
    final rName = (_room?.customerName ?? '').trim();
    if (rName.isNotEmpty) return rName;
    return initialCustomerName.trim().isNotEmpty
        ? initialCustomerName.trim()
        : 'Customer';
  }

  String get displayCustomerPhone {
    final rPhone = (_room?.customerPhone ?? '').trim();
    if (rPhone.isNotEmpty) return rPhone;
    return initialCustomerPhone.trim();
  }

  String get displayCustomerAvatar {
    final rImg = (_room?.customerProfileImage ?? '').trim();
    if (rImg.isNotEmpty) return rImg;
    return initialCustomerProfileImage.trim();
  }

  String get displayOrderNumber {
    final rNum = (_room?.orderNumber ?? '').trim();
    if (rNum.isNotEmpty) return rNum;
    return orderNumber.trim().isNotEmpty ? orderNumber.trim() : '#$orderId';
  }

  Future<void> init() async {
    WidgetsBinding.instance.addObserver(this);
    await loadHistory(markRead: true);
    await _connectWebSocket();
    _startFallbackPolling();
  }

  @override
  void dispose() {
    _disposed = true;
    WidgetsBinding.instance.removeObserver(this);
    _reconnectTimer?.cancel();
    _fallbackPollTimer?.cancel();
    _typingClearTimer?.cancel();
    _typingSendDebounce?.cancel();
    _disconnectWebSocket(sendLeave: true);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (_disposed) return;
    if (state == AppLifecycleState.resumed) {
      _isInForeground = true;
      loadHistory(markRead: true, silent: true);
      _connectWebSocket();
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive ||
        state == AppLifecycleState.detached) {
      _isInForeground = false;
      _disconnectWebSocket(sendLeave: true);
    }
  }

  Future<void> loadHistory({bool markRead = false, bool silent = false}) async {
    if (!silent) {
      _isLoading = true;
      _errorMessage = null;
      _safeNotify();
    }

    try {
      final payload = await _repository.getMessages(orderId);
      if (payload.room != null) {
        _room = payload.room;
      } else {
        try {
          _room = await _repository.getRoom(orderId);
        } catch (_) {}
      }
      _mergeServerMessages(payload.items);
      _errorMessage = null;
      _isLoading = false;
      _safeNotify();

      if (markRead && _isInForeground && payload.unreadCount > 0) {
        await _markAllRead();
      } else if (markRead && _isInForeground) {
        final hasUnreadIncoming =
            _messages.any((m) => !m.isMine && !m.isSystem && !m.isRead);
        if (hasUnreadIncoming) {
          await _markAllRead();
        }
      }
    } catch (e) {
      _isLoading = false;
      if (!silent) {
        _errorMessage = e is ApiException
            ? e.message
            : 'Unable to load chat messages. Please try again.';
      }
      _safeNotify();
    }
  }

  Future<void> _markAllRead() async {
    try {
      await _repository.markAllRead(orderId);
      final now = DateTime.now();
      for (var i = 0; i < _messages.length; i++) {
        final m = _messages[i];
        if (!m.isMine && !m.isRead) {
          _messages[i] = m.copyWith(isRead: true, readAt: now);
        }
      }
      if (_room != null) {
        _room = _room!.copyWith(unreadCount: 0);
      }
      _safeNotify();
    } catch (_) {}
  }

  void _startFallbackPolling() {
    _fallbackPollTimer?.cancel();
    _fallbackPollTimer = Timer.periodic(const Duration(seconds: 6), (_) {
      if (_disposed || !_isInForeground) return;
      if (!_isConnected) {
        loadHistory(markRead: true, silent: true);
      }
    });
  }

  Uri? _buildWebSocketUri(String token) {
    final base = ApiClient.instance.activeBaseUrl;
    final parsed = Uri.tryParse(base);
    if (parsed == null || parsed.host.isEmpty) return null;
    final wsScheme = parsed.scheme == 'https' ? 'wss' : 'ws';
    return Uri(
      scheme: wsScheme,
      host: parsed.host,
      port: parsed.hasPort ? parsed.port : null,
      path: '/ws/chat',
      queryParameters: {
        'token': token,
        'orderId': orderId,
      },
    );
  }

  Future<void> _connectWebSocket() async {
    if (_disposed || kIsWeb || !_isInForeground) return;
    if (_socket != null) return;

    final tokens = await TokenStorage.instance.readTokens();
    final token = tokens?.accessToken;
    if (token == null || token.trim().isEmpty) return;

    final uri = _buildWebSocketUri(token.trim());
    if (uri == null) return;

    try {
      final ws = await WebSocket.connect(
        uri.toString(),
        headers: {'Authorization': 'Bearer ${token.trim()}'},
      ).timeout(const Duration(seconds: 8));

      if (_disposed || !_isInForeground) {
        await ws.close();
        return;
      }

      _socket = ws;
      _socket!.pingInterval = const Duration(seconds: 20);
      _isConnected = true;
      _reconnectAttempts = 0;
      _safeNotify();

      _sendWsEvent('join_chat', {
        'orderId': orderId,
        'markRead': true,
      });

      _socketSub = _socket!.listen(
        _handleWsRawMessage,
        onError: (_) => _onWsClosed(),
        onDone: _onWsClosed,
        cancelOnError: true,
      );
    } catch (_) {
      _onWsClosed();
    }
  }

  void _disconnectWebSocket({bool sendLeave = false}) {
    if (sendLeave && _socket != null) {
      _sendWsEvent('leave_chat', {'orderId': orderId});
    }
    _socketSub?.cancel();
    _socketSub = null;
    try {
      _socket?.close();
    } catch (_) {}
    _socket = null;
    _isConnected = false;
  }

  void _onWsClosed() {
    _socketSub?.cancel();
    _socketSub = null;
    _socket = null;
    if (_isConnected) {
      _isConnected = false;
      _safeNotify();
    }
    if (_disposed || !_isInForeground) return;

    _reconnectAttempts = (_reconnectAttempts + 1).clamp(1, 6);
    final delaySec = min(2 * _reconnectAttempts, 12);
    _reconnectTimer?.cancel();
    _reconnectTimer = Timer(Duration(seconds: delaySec), () {
      if (!_disposed && _isInForeground) {
        _connectWebSocket();
      }
    });
  }

  void _sendWsEvent(String event, Map<String, dynamic> data) {
    final ws = _socket;
    if (ws == null) return;
    try {
      ws.add(jsonEncode({'event': event, 'data': data}));
    } catch (_) {}
  }

  void _handleWsRawMessage(dynamic raw) {
    if (_disposed || raw == null) return;
    try {
      final decoded = raw is String ? jsonDecode(raw) : raw;
      if (decoded is! Map) return;
      final map = Map<String, dynamic>.from(decoded);
      final event = (map['event'] ?? map['type'] ?? '').toString().trim();
      final payload = map['data'] is Map
          ? Map<String, dynamic>.from(map['data'] as Map)
          : map;

      switch (event) {
        case 'joined_chat':
          final roomMap = payload['room'] is Map
              ? Map<String, dynamic>.from(payload['room'] as Map)
              : payload;
          final parsed = ChatRoomModel.fromJson(roomMap);
          if (parsed.orderId.isNotEmpty || parsed.id.isNotEmpty) {
            _room = parsed;
            _safeNotify();
          }
          break;

        case 'new_message':
          final msgMap = payload['message'] is Map
              ? Map<String, dynamic>.from(payload['message'] as Map)
              : payload;
          final msg = ChatMessageModel.fromJson(msgMap);
          if (msg.messageText.isEmpty && msg.id.isEmpty) break;
          _upsertMessage(msg);
          if (!msg.isMine && !msg.isSystem && _isInForeground) {
            _isCustomerTyping = false;
            if (msg.id.isNotEmpty) {
              _sendWsEvent('mark_read', {'messageId': msg.id});
              _repository.markMessageRead(msg.id).catchError((_) {});
            }
          }
          _safeNotify();
          break;

        case 'message_read':
          final msgId = (payload['messageId'] ?? payload['id'] ?? '').toString();
          final readAt = DateTime.tryParse('${payload['readAt'] ?? ''}')
                  ?.toLocal() ??
              DateTime.now();
          if (msgId.isNotEmpty) {
            for (var i = 0; i < _messages.length; i++) {
              if (_messages[i].id == msgId) {
                _messages[i] =
                    _messages[i].copyWith(isRead: true, readAt: readAt);
                _safeNotify();
                break;
              }
            }
          }
          break;

        case 'messages_read_all':
          final readAt = DateTime.tryParse('${payload['readAt'] ?? ''}')
                  ?.toLocal() ??
              DateTime.now();
          var changed = false;
          for (var i = 0; i < _messages.length; i++) {
            if (_messages[i].isMine && !_messages[i].isRead) {
              _messages[i] =
                  _messages[i].copyWith(isRead: true, readAt: readAt);
              changed = true;
            }
          }
          if (changed) _safeNotify();
          break;

        case 'user_typing':
          final senderType =
              (payload['senderType'] ?? '').toString().toUpperCase();
          if (senderType == 'DELIVERY_PARTNER') break;
          final typing = payload['isTyping'] == true;
          _isCustomerTyping = typing;
          _typingClearTimer?.cancel();
          if (typing) {
            _typingClearTimer = Timer(const Duration(seconds: 5), () {
              if (!_disposed && _isCustomerTyping) {
                _isCustomerTyping = false;
                _safeNotify();
              }
            });
          }
          _safeNotify();
          break;

        case 'message_updated':
          final msgMap = payload['message'] is Map
              ? Map<String, dynamic>.from(payload['message'] as Map)
              : payload;
          final updatedMsg =
              ChatMessageModel.fromJson(msgMap).copyWith(isEdited: true);
          if (updatedMsg.id.isNotEmpty) {
            _upsertMessage(updatedMsg);
            _safeNotify();
          }
          break;

        case 'message_deleted':
          final deletedId =
              (payload['messageId'] ?? payload['id'] ?? '').toString().trim();
          if (deletedId.isNotEmpty) {
            final before = _messages.length;
            _messages.removeWhere((m) => m.id == deletedId);
            if (_messages.length != before) {
              _safeNotify();
            }
          }
          break;

        case 'messages_cleared':
        case 'messages_deleted':
          loadHistory(markRead: false, silent: true);
          break;

        case 'room_status_changed':
          final status = (payload['status'] ?? '').toString().toUpperCase();
          final canSend = payload['canSendMessages'] is bool
              ? payload['canSendMessages'] as bool
              : status == 'ACTIVE';
          if (_room != null) {
            _room = _room!.copyWith(
              status: status.isNotEmpty ? status : _room!.status,
              canSendMessages: canSend,
            );
          } else {
            _room = ChatRoomModel(
              orderId: orderId,
              orderNumber: orderNumber,
              status: status.isNotEmpty ? status : 'ACTIVE',
              canSendMessages: canSend,
            );
          }
          _safeNotify();
          break;
      }
    } catch (_) {}
  }

  void onTypingChanged(String text) {
    final isTypingNow = text.trim().isNotEmpty;
    if (isTypingNow == _lastSentTyping) return;
    _lastSentTyping = isTypingNow;
    _sendWsEvent('typing', {'orderId': orderId, 'isTyping': isTypingNow});

    _typingSendDebounce?.cancel();
    if (isTypingNow) {
      _typingSendDebounce = Timer(const Duration(seconds: 3), () {
        if (!_disposed && _lastSentTyping) {
          _lastSentTyping = false;
          _sendWsEvent('typing', {'orderId': orderId, 'isTyping': false});
        }
      });
    }
  }

  String _generateClientMessageId() {
    final rand = Random().nextInt(999999).toString().padLeft(6, '0');
    return 'dp_${orderId}_${DateTime.now().millisecondsSinceEpoch}_$rand';
  }

  Future<String?> sendMessage(String rawText) async {
    final text = rawText.trim();
    if (text.isEmpty || !canSendMessages) return null;

    if (_lastSentTyping) {
      _lastSentTyping = false;
      _sendWsEvent('typing', {'orderId': orderId, 'isTyping': false});
    }

    final clientMsgId = _generateClientMessageId();
    final optimistic = ChatMessageModel(
      id: clientMsgId,
      chatRoomId: _room?.id ?? '',
      orderId: orderId,
      senderType: 'DELIVERY_PARTNER',
      messageText: text,
      messageType: 'TEXT',
      clientMessageId: clientMsgId,
      isRead: false,
      createdAt: DateTime.now(),
      isPending: true,
    );

    _messages.add(optimistic);
    _isSending = true;
    _safeNotify();

    try {
      final saved = await _repository.sendMessage(
        orderId: orderId,
        messageText: text,
        clientMessageId: clientMsgId,
      );
      if (saved.id.isNotEmpty && saved.messageText.isNotEmpty) {
        _upsertMessage(saved);
      } else {
        await loadHistory(markRead: false, silent: true);
      }
      _isSending = false;
      _safeNotify();
      return null;
    } catch (e) {
      _messages.removeWhere((m) => m.clientMessageId == clientMsgId && m.isPending);
      _isSending = false;
      _safeNotify();
      return e is ApiException
          ? e.message
          : 'Failed to send message. Please try again.';
    }
  }

  Future<String?> editMessage(ChatMessageModel msg, String rawNewText) async {
    final newText = rawNewText.trim();
    if (newText.isEmpty || !canSendMessages || msg.id.isEmpty) return null;
    if (newText == msg.messageText.trim()) return null;

    final idx = _messages.indexWhere((m) => m.id == msg.id);
    final original = idx >= 0 ? _messages[idx] : msg;
    if (idx >= 0) {
      _messages[idx] = original.copyWith(
        messageText: newText,
        isEdited: true,
        updatedAt: DateTime.now(),
      );
      _safeNotify();
    }

    try {
      final saved = await _repository.editMessage(
        orderId: orderId,
        messageId: msg.id,
        messageText: newText,
      );
      if (saved.id.isNotEmpty && saved.messageText.isNotEmpty) {
        _upsertMessage(saved.copyWith(isEdited: true));
      } else {
        await loadHistory(markRead: false, silent: true);
      }
      _safeNotify();
      return null;
    } catch (e) {
      if (idx >= 0 && idx < _messages.length) {
        _messages[idx] = original;
        _safeNotify();
      }
      return e is ApiException
          ? e.message
          : 'Failed to edit message. Please try again.';
    }
  }

  Future<String?> deleteMessage(ChatMessageModel msg) async {
    if (msg.id.isEmpty) return null;
    final idx = _messages.indexWhere((m) => m.id == msg.id);
    final removed = idx >= 0 ? _messages.removeAt(idx) : null;
    if (removed != null) _safeNotify();

    try {
      await _repository.deleteMessage(
        orderId: orderId,
        messageId: msg.id,
      );
      return null;
    } catch (e) {
      if (removed != null) {
        _messages.insert(idx.clamp(0, _messages.length), removed);
        _safeNotify();
      }
      return e is ApiException
          ? e.message
          : 'Failed to delete message. Please try again.';
    }
  }

  Future<String?> clearMyMessages() async {
    final backup = List<ChatMessageModel>.from(_messages);
    _messages.removeWhere((m) => m.isMine && !m.isSystem);
    _safeNotify();

    try {
      await _repository.clearMyMessages(orderId);
      await loadHistory(markRead: false, silent: true);
      return null;
    } catch (e) {
      _messages
        ..clear()
        ..addAll(backup);
      _safeNotify();
      return e is ApiException
          ? e.message
          : 'Failed to clear messages. Please try again.';
    }
  }

  void _mergeServerMessages(List<ChatMessageModel> incoming) {
    final pendingOnly = _messages.where((m) => m.isPending).toList();
    _messages.clear();
    for (final msg in incoming) {
      _upsertMessage(msg);
    }
    for (final p in pendingOnly) {
      final alreadySaved = _messages.any(
        (m) =>
            p.clientMessageId.isNotEmpty &&
            m.clientMessageId == p.clientMessageId,
      );
      if (!alreadySaved) {
        _messages.add(p);
      }
    }
    _messages.sort((a, b) => a.createdAt.compareTo(b.createdAt));
  }

  void _upsertMessage(ChatMessageModel msg) {
    final idx = _messages.indexWhere(
      (m) =>
          (msg.id.isNotEmpty && m.id == msg.id) ||
          (msg.clientMessageId.isNotEmpty &&
              m.clientMessageId == msg.clientMessageId),
    );
    if (idx >= 0) {
      _messages[idx] = msg.copyWith(isPending: false);
    } else {
      _messages.add(msg.copyWith(isPending: false));
      _messages.sort((a, b) => a.createdAt.compareTo(b.createdAt));
    }
  }

  void _safeNotify() {
    if (!_disposed) notifyListeners();
  }
}
