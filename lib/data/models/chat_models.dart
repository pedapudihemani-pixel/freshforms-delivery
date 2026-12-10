import 'package:equatable/equatable.dart';

class ChatRoomModel extends Equatable {
  final String id;
  final String orderId;
  final String orderNumber;
  final String status; // ACTIVE, READ_ONLY, CLOSED
  final bool isAvailable;
  final bool canSendMessages;
  final String customerName;
  final String customerPhone;
  final String customerProfileImage;
  final String deliveryPartnerName;
  final String deliveryPartnerProfileImage;
  final int unreadCount;
  final String lastMessageText;
  final DateTime? lastMessageAt;
  final DateTime? closedAt;

  const ChatRoomModel({
    this.id = '',
    this.orderId = '',
    this.orderNumber = '',
    this.status = 'ACTIVE',
    this.isAvailable = true,
    this.canSendMessages = true,
    this.customerName = '',
    this.customerPhone = '',
    this.customerProfileImage = '',
    this.deliveryPartnerName = '',
    this.deliveryPartnerProfileImage = '',
    this.unreadCount = 0,
    this.lastMessageText = '',
    this.lastMessageAt,
    this.closedAt,
  });

  bool get isClosed =>
      status.toUpperCase() == 'CLOSED' ||
      status.toUpperCase() == 'READ_ONLY' ||
      !canSendMessages;

  factory ChatRoomModel.fromJson(Map<String, dynamic> json) {
    String s(dynamic v) => v == null ? '' : v.toString().trim();
    int i(dynamic v) => v is int ? v : int.tryParse('${v ?? 0}') ?? 0;
    DateTime? dt(dynamic v) =>
        v == null ? null : DateTime.tryParse('$v')?.toLocal();

    final rawStatus = s(json['status']).toUpperCase();
    final status = rawStatus.isEmpty ? 'ACTIVE' : rawStatus;
    final isAvail =
        json['isAvailable'] is bool ? json['isAvailable'] as bool : true;
    final canSend = json['canSendMessages'] is bool
        ? json['canSendMessages'] as bool
        : (status == 'ACTIVE' && isAvail);

    return ChatRoomModel(
      id: s(json['id'] ?? json['chatRoomId']),
      orderId: s(json['orderId'] ?? json['order_id']),
      orderNumber: s(json['orderNumber'] ?? json['order_number']),
      status: status,
      isAvailable: isAvail,
      canSendMessages: canSend,
      customerName: s(json['customerName']),
      customerPhone: s(json['customerPhone']),
      customerProfileImage: s(json['customerProfileImage']),
      deliveryPartnerName: s(json['deliveryPartnerName'] ?? json['driverName']),
      deliveryPartnerProfileImage: s(
        json['deliveryPartnerProfileImage'] ?? json['driverProfileImage'],
      ),
      unreadCount: i(json['unreadCount']),
      lastMessageText: s(json['lastMessageText'] ?? json['last_message_text']),
      lastMessageAt: dt(json['lastMessageAt'] ?? json['last_message_at']),
      closedAt: dt(json['closedAt'] ?? json['closed_at']),
    );
  }

  ChatRoomModel copyWith({
    String? id,
    String? orderId,
    String? orderNumber,
    String? status,
    bool? isAvailable,
    bool? canSendMessages,
    String? customerName,
    String? customerPhone,
    String? customerProfileImage,
    String? deliveryPartnerName,
    String? deliveryPartnerProfileImage,
    int? unreadCount,
    String? lastMessageText,
    DateTime? lastMessageAt,
    DateTime? closedAt,
  }) {
    return ChatRoomModel(
      id: id ?? this.id,
      orderId: orderId ?? this.orderId,
      orderNumber: orderNumber ?? this.orderNumber,
      status: status ?? this.status,
      isAvailable: isAvailable ?? this.isAvailable,
      canSendMessages: canSendMessages ?? this.canSendMessages,
      customerName: customerName ?? this.customerName,
      customerPhone: customerPhone ?? this.customerPhone,
      customerProfileImage: customerProfileImage ?? this.customerProfileImage,
      deliveryPartnerName: deliveryPartnerName ?? this.deliveryPartnerName,
      deliveryPartnerProfileImage:
          deliveryPartnerProfileImage ?? this.deliveryPartnerProfileImage,
      unreadCount: unreadCount ?? this.unreadCount,
      lastMessageText: lastMessageText ?? this.lastMessageText,
      lastMessageAt: lastMessageAt ?? this.lastMessageAt,
      closedAt: closedAt ?? this.closedAt,
    );
  }

  @override
  List<Object?> get props => [
        id,
        orderId,
        orderNumber,
        status,
        isAvailable,
        canSendMessages,
        customerName,
        customerPhone,
        customerProfileImage,
        deliveryPartnerName,
        deliveryPartnerProfileImage,
        unreadCount,
        lastMessageText,
        lastMessageAt,
        closedAt,
      ];
}

class ChatMessageModel extends Equatable {
  final String id;
  final String chatRoomId;
  final String orderId;
  final String senderId;
  final String senderType; // CUSTOMER, DELIVERY_PARTNER, SYSTEM
  final String messageText;
  final String messageType; // TEXT, IMAGE, SYSTEM
  final String clientMessageId;
  final bool isRead;
  final DateTime? readAt;
  final DateTime createdAt;
  final DateTime? updatedAt;
  final bool isPending;
  final bool isEdited;

  const ChatMessageModel({
    required this.id,
    this.chatRoomId = '',
    this.orderId = '',
    this.senderId = '',
    required this.senderType,
    required this.messageText,
    this.messageType = 'TEXT',
    this.clientMessageId = '',
    this.isRead = false,
    this.readAt,
    required this.createdAt,
    this.updatedAt,
    this.isPending = false,
    this.isEdited = false,
  });

  bool get isMine => senderType.toUpperCase() == 'DELIVERY_PARTNER';
  bool get isSystem =>
      senderType.toUpperCase() == 'SYSTEM' ||
      messageType.toUpperCase() == 'SYSTEM';

  factory ChatMessageModel.fromJson(Map<String, dynamic> json) {
    String s(dynamic v) => v == null ? '' : v.toString().trim();
    DateTime? dt(dynamic v) =>
        v == null ? null : DateTime.tryParse('$v')?.toLocal();

    final created =
        dt(json['createdAt'] ?? json['created_at']) ?? DateTime.now();
    final updated = dt(json['updatedAt'] ?? json['updated_at']);
    final explicitEdited =
        json['isEdited'] == true || json['is_edited'] == true;

    return ChatMessageModel(
      id: s(json['id'] ?? json['messageId']),
      chatRoomId: s(json['chatRoomId'] ?? json['chat_room_id']),
      orderId: s(json['orderId'] ?? json['order_id']),
      senderId: s(json['senderId'] ?? json['sender_id']),
      senderType: s(json['senderType'] ?? json['sender_type']).isEmpty
          ? 'CUSTOMER'
          : s(json['senderType'] ?? json['sender_type']).toUpperCase(),
      messageText: s(
        json['messageText'] ??
            json['message_text'] ??
            json['message'] ??
            json['text'] ??
            '',
      ),
      messageType: s(json['messageType'] ?? json['message_type']).isEmpty
          ? 'TEXT'
          : s(json['messageType'] ?? json['message_type']).toUpperCase(),
      clientMessageId: s(json['clientMessageId'] ?? json['client_message_id']),
      isRead: json['isRead'] == true || json['is_read'] == true,
      readAt: dt(json['readAt'] ?? json['read_at']),
      createdAt: created,
      updatedAt: updated,
      isPending: false,
      isEdited: explicitEdited,
    );
  }

  ChatMessageModel copyWith({
    String? id,
    String? chatRoomId,
    String? orderId,
    String? senderId,
    String? senderType,
    String? messageText,
    String? messageType,
    String? clientMessageId,
    bool? isRead,
    DateTime? readAt,
    DateTime? createdAt,
    DateTime? updatedAt,
    bool? isPending,
    bool? isEdited,
  }) {
    return ChatMessageModel(
      id: id ?? this.id,
      chatRoomId: chatRoomId ?? this.chatRoomId,
      orderId: orderId ?? this.orderId,
      senderId: senderId ?? this.senderId,
      senderType: senderType ?? this.senderType,
      messageText: messageText ?? this.messageText,
      messageType: messageType ?? this.messageType,
      clientMessageId: clientMessageId ?? this.clientMessageId,
      isRead: isRead ?? this.isRead,
      readAt: readAt ?? this.readAt,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      isPending: isPending ?? this.isPending,
      isEdited: isEdited ?? this.isEdited,
    );
  }

  @override
  List<Object?> get props => [
        id,
        chatRoomId,
        orderId,
        senderId,
        senderType,
        messageText,
        messageType,
        clientMessageId,
        isRead,
        readAt,
        createdAt,
        updatedAt,
        isPending,
        isEdited,
      ];
}
