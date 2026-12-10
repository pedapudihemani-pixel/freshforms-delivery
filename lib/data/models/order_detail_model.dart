import 'package:equatable/equatable.dart';
import 'delivery_assignment_model.dart';

class OrderItemModel extends Equatable {
  final String id;
  final String orderId;
  final String productId;
  final String productName;
  final String sku;
  final double unitPrice;
  final int quantity;
  final double totalPrice;
  final String imageUrl;

  const OrderItemModel({
    required this.id,
    required this.orderId,
    required this.productId,
    required this.productName,
    this.sku = '',
    required this.unitPrice,
    required this.quantity,
    required this.totalPrice,
    this.imageUrl = '',
  });

  factory OrderItemModel.fromJson(Map<String, dynamic> json) {
    String s(dynamic v) => v == null ? '' : v.toString();
    double d(dynamic v) =>
        v is num ? v.toDouble() : double.tryParse('${v ?? ''}') ?? 0;
    final unit = d(json['unitPrice'] ?? json['price']);
    final qty = (json['quantity'] is num
            ? (json['quantity'] as num).toInt()
            : int.tryParse('${json['quantity'] ?? ''}') ?? 1)
        .clamp(1, 9999);
    final total = d(json['totalPrice']);

    return OrderItemModel(
      id: s(json['id']),
      orderId: s(json['orderId']),
      productId: s(json['productId']),
      productName: s(json['productName'] ?? json['name']),
      sku: s(json['sku']),
      unitPrice: unit,
      quantity: qty,
      totalPrice: total > 0 ? total : unit * qty,
      imageUrl: s(json['imageUrl'] ?? json['productImage']),
    );
  }

  @override
  List<Object?> get props =>
      [id, orderId, productId, productName, sku, unitPrice, quantity, totalPrice, imageUrl];
}

class OrderStatusHistoryModel extends Equatable {
  final String id;
  final String orderId;
  final String status;
  final String note;
  final String changedById;
  final String changedByName;
  final DateTime createdAt;

  const OrderStatusHistoryModel({
    required this.id,
    required this.orderId,
    required this.status,
    this.note = '',
    this.changedById = '',
    this.changedByName = '',
    required this.createdAt,
  });

  factory OrderStatusHistoryModel.fromJson(Map<String, dynamic> json) {
    String s(dynamic v) => v == null ? '' : v.toString();
    var name = s(json['changedByName']);
    if (name.isEmpty && json['changedBy'] is Map) {
      final cb = json['changedBy'] as Map;
      name = [s(cb['firstName']), s(cb['lastName'])].where((x) => x.isNotEmpty).join(' ');
    }
    return OrderStatusHistoryModel(
      id: s(json['id']),
      orderId: s(json['orderId']),
      status: s(json['status'] ?? json['toStatus']),
      note: s(json['note'] ?? json['reason']),
      changedById: s(json['changedById']),
      changedByName: name,
      createdAt: DateTime.tryParse(s(json['createdAt']))?.toLocal() ?? DateTime.now(),
    );
  }

  @override
  List<Object?> get props => [id, orderId, status, note, changedById, changedByName, createdAt];
}

class OrderTrackingModel extends Equatable {
  final String orderId;
  final String orderNumber;
  final String orderStatus;
  final String deliveryStatus;
  final String driverName;
  final String driverPhone;
  final String driverVehicle;
  final double? storeLatitude;
  final double? storeLongitude;
  final String storeName;
  final String storeAddress;
  final double? driverLatitude;
  final double? driverLongitude;
  final double? customerLatitude;
  final double? customerLongitude;
  final String customerAddressLine;
  final String customerCity;
  final String customerLandmark;
  final String customerEmail;
  final String customerProfileImage;
  final String recipientName;
  final String recipientPhone;
  final List<Map<String, dynamic>> recentCoordinates;

  const OrderTrackingModel({
    this.orderId = '',
    this.orderNumber = '',
    this.orderStatus = '',
    this.deliveryStatus = '',
    this.driverName = '',
    this.driverPhone = '',
    this.driverVehicle = '',
    this.storeLatitude,
    this.storeLongitude,
    this.storeName = '',
    this.storeAddress = '',
    this.driverLatitude,
    this.driverLongitude,
    this.customerLatitude,
    this.customerLongitude,
    this.customerAddressLine = '',
    this.customerCity = '',
    this.customerLandmark = '',
    this.customerEmail = '',
    this.customerProfileImage = '',
    this.recipientName = '',
    this.recipientPhone = '',
    this.recentCoordinates = const [],
  });

  factory OrderTrackingModel.fromJson(Map<String, dynamic> json) {
    String s(dynamic v) => v == null ? '' : v.toString();
    double? d(dynamic v) =>
        v is num ? v.toDouble() : (v == null ? null : double.tryParse('$v'));

    Map<String, dynamic>? mapOf(List<String> keys) {
      for (final k in keys) {
        if (json[k] is Map) return Map<String, dynamic>.from(json[k] as Map);
      }
      return null;
    }

    final storeLoc = mapOf(const ['storeLocation', 'origin', 'store', 'hub']);
    final driverLoc = mapOf(const [
      'driverLocation',
      'driverCurrentLocation',
      'currentLocation',
      'location',
      'deliveryPartner',
      'deliveryPersonnel',
      'driver',
    ]);
    final custLoc = mapOf(const ['customerLocation', 'destination', 'deliveryAddress']);
    final custObj = mapOf(const ['customer', 'user']);

    return OrderTrackingModel(
      orderId: s(json['orderId']),
      orderNumber: s(json['orderNumber']),
      orderStatus: s(json['orderStatus']),
      deliveryStatus: s(json['deliveryStatus']),
      driverName: s(json['driverName'] ?? driverLoc?['name']),
      driverPhone: s(json['driverPhone'] ?? driverLoc?['phone']),
      driverVehicle: s(json['driverVehicle'] ?? driverLoc?['vehicleNumber']),
      storeLatitude: d(storeLoc?['latitude'] ??
          storeLoc?['lat'] ??
          json['storeLatitude'] ??
          json['hubLatitude'] ??
          json['originLat']),
      storeLongitude: d(storeLoc?['longitude'] ??
          storeLoc?['lng'] ??
          json['storeLongitude'] ??
          json['hubLongitude'] ??
          json['originLng']),
      storeName: s(storeLoc?['storeName'] ?? storeLoc?['name'] ?? json['storeName']),
      storeAddress: s(storeLoc?['address'] ?? json['storeAddress']),
      driverLatitude: d(driverLoc?['currentLatitude'] ??
          driverLoc?['latitude'] ??
          driverLoc?['lat'] ??
          json['currentLatitude'] ??
          json['driverLatitude'] ??
          json['riderLatitude'] ??
          json['latitude']),
      driverLongitude: d(driverLoc?['currentLongitude'] ??
          driverLoc?['longitude'] ??
          driverLoc?['lng'] ??
          json['currentLongitude'] ??
          json['driverLongitude'] ??
          json['riderLongitude'] ??
          json['longitude']),
      customerLatitude: d(custLoc?['latitude'] ??
          custLoc?['lat'] ??
          json['customerLatitude'] ??
          json['deliveryLatitude'] ??
          json['destinationLat']),
      customerLongitude: d(custLoc?['longitude'] ??
          custLoc?['lng'] ??
          json['customerLongitude'] ??
          json['deliveryLongitude'] ??
          json['destinationLng']),
      customerAddressLine: s(custLoc?['addressLine'] ?? custLoc?['addressLine1']),
      customerCity: s(custLoc?['city']),
      customerLandmark: s(custLoc?['landmark']),
      customerEmail: s(json['customerEmail'] ?? custObj?['email']),
      customerProfileImage: s(
        json['customerProfileImage'] ??
            custObj?['profileImage'] ??
            custObj?['avatar'] ??
            custObj?['image'],
      ),
      recipientName: s(custLoc?['recipientName'] ?? json['customerName']),
      recipientPhone: s(custLoc?['recipientPhone'] ?? json['customerPhone']),
      recentCoordinates: json['recentCoordinates'] is List
          ? (json['recentCoordinates'] as List)
              .whereType<Map>()
              .map((e) => Map<String, dynamic>.from(e))
              .toList()
          : const [],
    );
  }

  @override
  List<Object?> get props => [
        orderId,
        orderNumber,
        orderStatus,
        deliveryStatus,
        storeLatitude,
        storeLongitude,
        driverLatitude,
        driverLongitude,
        customerLatitude,
        customerLongitude,
      ];
}

class OrderDetailModel extends Equatable {
  final String id;
  final String orderNumber;
  final String customerId;
  final String customerName;
  final String customerPhone;
  final String customerEmail;
  final String customerProfileImage;
  final String status;
  final String paymentMethod;
  final String paymentStatus;
  final double subtotal;
  final double discount;
  final double tax;
  final double deliveryCharge;
  final double totalAmount;
  final String couponCode;
  final String deliverySlotId;
  final String deliverySlotName;
  final DeliveryAddressSnapshot deliveryAddress;
  final List<OrderItemModel> items;
  final List<OrderStatusHistoryModel> statusHistory;
  final OrderTrackingModel tracking;
  final DeliveryAssignmentModel? deliveryAssignment;
  final String cancelReason;
  final String deliveryOtp;
  final DateTime createdAt;

  const OrderDetailModel({
    required this.id,
    required this.orderNumber,
    this.customerId = '',
    this.customerName = '',
    this.customerPhone = '',
    this.customerEmail = '',
    this.customerProfileImage = '',
    this.status = '',
    this.paymentMethod = '',
    this.paymentStatus = '',
    this.subtotal = 0,
    this.discount = 0,
    this.tax = 0,
    this.deliveryCharge = 0,
    this.totalAmount = 0,
    this.couponCode = '',
    this.deliverySlotId = '',
    this.deliverySlotName = '',
    this.deliveryAddress = const DeliveryAddressSnapshot(),
    this.items = const [],
    this.statusHistory = const [],
    this.tracking = const OrderTrackingModel(),
    this.deliveryAssignment,
    this.cancelReason = '',
    this.deliveryOtp = '',
    required this.createdAt,
  });

  bool get isCod => paymentMethod.toUpperCase() == 'COD';

  bool get isPaid =>
      paymentStatus.toUpperCase() == 'COMPLETED' ||
      paymentStatus.toUpperCase() == 'PAID';

  int get totalItemQuantity => items.fold<int>(0, (sum, i) => sum + i.quantity);

  factory OrderDetailModel.fromJson(Map<String, dynamic> json) {
    String s(dynamic v) => v == null ? '' : v.toString();
    double d(dynamic v) =>
        v is num ? v.toDouble() : double.tryParse('${v ?? ''}') ?? 0;

    final addrMap = json['deliveryAddress'] is Map
        ? Map<String, dynamic>.from(json['deliveryAddress'] as Map)
        : (json['deliveryAddressSnapshot'] is Map
            ? Map<String, dynamic>.from(json['deliveryAddressSnapshot'] as Map)
            : null);

    final custMap = json['customer'] is Map
        ? json['customer'] as Map
        : (json['user'] is Map ? json['user'] as Map : null);
    final custUserMap =
        (custMap != null && custMap['user'] is Map) ? custMap['user'] as Map : null;
    final parsedCustName = [
      s(custMap?['firstName'] ?? custUserMap?['firstName']),
      s(custMap?['lastName'] ?? custUserMap?['lastName']),
    ].where((p) => p.trim().isNotEmpty).join(' ');

    return OrderDetailModel(
      id: s(json['id']),
      orderNumber: s(json['orderNumber']).isNotEmpty ? s(json['orderNumber']) : s(json['id']),
      customerId: s(json['customerId'] ?? custMap?['id']),
      customerName: s(json['customerName']).isNotEmpty
          ? s(json['customerName'])
          : (parsedCustName.isNotEmpty ? parsedCustName : s(custMap?['name'])),
      customerPhone: s(json['customerPhone'] ?? custMap?['phone'] ?? custUserMap?['phone']),
      customerEmail: s(json['customerEmail'] ?? custMap?['email'] ?? custUserMap?['email']),
      customerProfileImage: s(
        json['customerProfileImage'] ??
            json['customerAvatar'] ??
            custMap?['profileImage'] ??
            custMap?['avatar'] ??
            custMap?['image'] ??
            custUserMap?['profileImage'] ??
            custUserMap?['avatar'],
      ),
      status: s(json['status']),
      paymentMethod: s(json['paymentMethod']),
      paymentStatus: s(json['paymentStatus']),
      subtotal: d(json['subtotal']),
      discount: d(json['discount']),
      tax: d(json['tax']),
      deliveryCharge: d(json['deliveryCharge']),
      totalAmount: d(json['totalAmount'] ?? json['total']),
      couponCode: s(json['couponCode']),
      deliverySlotId: s(json['deliverySlotId']),
      deliverySlotName: s(json['deliverySlotName']),
      deliveryAddress: DeliveryAddressSnapshot.fromJson(addrMap),
      items: json['items'] is List
          ? (json['items'] as List)
              .whereType<Map>()
              .map((e) => OrderItemModel.fromJson(Map<String, dynamic>.from(e)))
              .toList()
          : const [],
      statusHistory: json['statusHistory'] is List
          ? (json['statusHistory'] as List)
              .whereType<Map>()
              .map((e) => OrderStatusHistoryModel.fromJson(Map<String, dynamic>.from(e)))
              .toList()
          : const [],
      deliveryAssignment: json['deliveryAssignment'] is Map
          ? DeliveryAssignmentModel.fromJson(
              Map<String, dynamic>.from(json['deliveryAssignment'] as Map))
          : null,
      cancelReason: s(json['cancelReason']),
      deliveryOtp: s(json['deliveryOtp']),
      createdAt: DateTime.tryParse(s(json['createdAt']))?.toLocal() ?? DateTime.now(),
    );
  }

  OrderDetailModel copyWith({
    List<OrderItemModel>? items,
    List<OrderStatusHistoryModel>? statusHistory,
    OrderTrackingModel? tracking,
    DeliveryAssignmentModel? deliveryAssignment,
    String? status,
    String? paymentStatus,
  }) =>
      OrderDetailModel(
        id: id,
        orderNumber: orderNumber,
        customerId: customerId,
        customerName: customerName,
        customerPhone: customerPhone,
        customerEmail: customerEmail,
        customerProfileImage: customerProfileImage,
        status: status ?? this.status,
        paymentMethod: paymentMethod,
        paymentStatus: paymentStatus ?? this.paymentStatus,
        subtotal: subtotal,
        discount: discount,
        tax: tax,
        deliveryCharge: deliveryCharge,
        totalAmount: totalAmount,
        couponCode: couponCode,
        deliverySlotId: deliverySlotId,
        deliverySlotName: deliverySlotName,
        deliveryAddress: deliveryAddress,
        items: items ?? this.items,
        statusHistory: statusHistory ?? this.statusHistory,
        tracking: tracking ?? this.tracking,
        deliveryAssignment: deliveryAssignment ?? this.deliveryAssignment,
        cancelReason: cancelReason,
        deliveryOtp: deliveryOtp,
        createdAt: createdAt,
      );

  @override
  List<Object?> get props => [
        id,
        orderNumber,
        status,
        paymentStatus,
        totalAmount,
        deliveryAddress,
        items,
        statusHistory,
        tracking,
      ];
}
