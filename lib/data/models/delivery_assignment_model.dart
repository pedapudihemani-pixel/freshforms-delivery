import 'package:equatable/equatable.dart';

enum AssignmentStatus {
  assigned,
  accepted,
  rejected,
  pickedUp,
  outForDelivery,
  delivered,
  failed;

  static AssignmentStatus fromApi(String? raw) {
    switch ((raw ?? '').trim().toUpperCase()) {
      case 'ACCEPTED':
        return AssignmentStatus.accepted;
      case 'REJECTED':
        return AssignmentStatus.rejected;
      case 'PICKED_UP':
        return AssignmentStatus.pickedUp;
      case 'OUT_FOR_DELIVERY':
        return AssignmentStatus.outForDelivery;
      case 'DELIVERED':
        return AssignmentStatus.delivered;
      case 'FAILED':
        return AssignmentStatus.failed;
      default:
        return AssignmentStatus.assigned;
    }
  }

  String get toApi => switch (this) {
        AssignmentStatus.assigned => 'ASSIGNED',
        AssignmentStatus.accepted => 'ACCEPTED',
        AssignmentStatus.rejected => 'REJECTED',
        AssignmentStatus.pickedUp => 'PICKED_UP',
        AssignmentStatus.outForDelivery => 'OUT_FOR_DELIVERY',
        AssignmentStatus.delivered => 'DELIVERED',
        AssignmentStatus.failed => 'FAILED',
      };

  String get displayLabel => switch (this) {
        AssignmentStatus.assigned => 'Assigned',
        AssignmentStatus.accepted => 'Accepted',
        AssignmentStatus.rejected => 'Cancelled',
        AssignmentStatus.pickedUp => 'Picked Up',
        AssignmentStatus.outForDelivery => 'Out for Delivery',
        AssignmentStatus.delivered => 'Delivered',
        AssignmentStatus.failed => 'Failed',
      };

  bool get isActive =>
      this == AssignmentStatus.assigned ||
      this == AssignmentStatus.accepted ||
      this == AssignmentStatus.pickedUp ||
      this == AssignmentStatus.outForDelivery;

  /// Cancel/Reject is only allowed before the order is picked up.
  bool get canCancel =>
      this == AssignmentStatus.assigned || this == AssignmentStatus.accepted;

  bool get isCompleted => this == AssignmentStatus.delivered;

  bool get isClosed =>
      this == AssignmentStatus.delivered ||
      this == AssignmentStatus.failed ||
      this == AssignmentStatus.rejected;

  int get stepIndex => switch (this) {
        AssignmentStatus.assigned => 0,
        AssignmentStatus.accepted => 1,
        AssignmentStatus.pickedUp => 2,
        AssignmentStatus.outForDelivery => 3,
        AssignmentStatus.delivered => 4,
        _ => -1,
      };
}

class DeliveryAddressSnapshot extends Equatable {
  final String label;
  final String recipientName;
  final String recipientPhone;
  final String addressLine1;
  final String addressLine2;
  final String city;
  final String state;
  final String postalCode;
  final String landmark;
  final double? latitude;
  final double? longitude;

  const DeliveryAddressSnapshot({
    this.label = '',
    this.recipientName = '',
    this.recipientPhone = '',
    this.addressLine1 = '',
    this.addressLine2 = '',
    this.city = '',
    this.state = '',
    this.postalCode = '',
    this.landmark = '',
    this.latitude,
    this.longitude,
  });

  String get fullAddress => [
        if (addressLine1.trim().isNotEmpty) addressLine1.trim(),
        if (addressLine2.trim().isNotEmpty) addressLine2.trim(),
        if (landmark.trim().isNotEmpty) 'Near ${landmark.trim()}',
        if (city.trim().isNotEmpty) city.trim(),
        if (state.trim().isNotEmpty) state.trim(),
        if (postalCode.trim().isNotEmpty) postalCode.trim(),
      ].join(', ');

  String get shortAddress => [
        if (addressLine1.trim().isNotEmpty) addressLine1.trim(),
        if (addressLine2.trim().isNotEmpty) addressLine2.trim(),
        if (city.trim().isNotEmpty) city.trim(),
      ].join(', ');

  factory DeliveryAddressSnapshot.fromJson(Map<String, dynamic>? json) {
    if (json == null || json.isEmpty) return const DeliveryAddressSnapshot();
    String s(dynamic v) => v == null ? '' : v.toString();
    double? d(dynamic v) =>
        v is num ? v.toDouble() : (v == null ? null : double.tryParse('$v'));

    return DeliveryAddressSnapshot(
      label: s(json['label']),
      recipientName: s(json['recipientName'] ?? json['name']),
      recipientPhone: s(json['recipientPhone'] ?? json['phone']),
      addressLine1: s(json['addressLine1'] ??
          json['address_line_1'] ??
          json['addressLine'] ??
          json['houseNumber']),
      addressLine2: s(json['addressLine2'] ??
          json['address_line_2'] ??
          json['streetAddress']),
      city: s(json['city']),
      state: s(json['state']),
      postalCode: s(json['postalCode'] ?? json['postal_code'] ?? json['pincode']),
      landmark: s(json['landmark']),
      latitude: d(json['latitude'] ?? json['lat']),
      longitude: d(json['longitude'] ?? json['lng']),
    );
  }

  @override
  List<Object?> get props => [
        label,
        recipientName,
        recipientPhone,
        addressLine1,
        addressLine2,
        city,
        state,
        postalCode,
        landmark,
        latitude,
        longitude,
      ];
}

class DeliveryProofModel extends Equatable {
  final String id;
  final String assignmentId;
  final String proofType;
  final String imageUrl;
  final String recipientName;
  final String notes;
  final DateTime? createdAt;

  const DeliveryProofModel({
    required this.id,
    required this.assignmentId,
    required this.proofType,
    this.imageUrl = '',
    this.recipientName = '',
    this.notes = '',
    this.createdAt,
  });

  factory DeliveryProofModel.fromJson(Map<String, dynamic> json) {
    String s(dynamic v) => v == null ? '' : v.toString();
    return DeliveryProofModel(
      id: s(json['id']),
      assignmentId: s(json['assignmentId'] ?? json['deliveryAssignmentId']),
      proofType: s(json['proofType'] ?? json['type']).isEmpty
          ? 'PHOTO'
          : s(json['proofType'] ?? json['type']),
      imageUrl: s(json['imageUrl'] ??
          json['photoUrl'] ??
          json['url'] ??
          json['image'] ??
          json['signatureUrl']),
      recipientName: s(json['recipientName']),
      notes: s(json['notes'] ?? json['note']),
      createdAt: DateTime.tryParse(
              s(json['createdAt'] ?? json['uploadedAt'] ?? json['timestamp']))
          ?.toLocal(),
    );
  }

  static List<DeliveryProofModel> listFrom(dynamic raw) => raw is List
      ? raw
          .whereType<Map>()
          .map((m) => DeliveryProofModel.fromJson(Map<String, dynamic>.from(m)))
          .toList()
      : const <DeliveryProofModel>[];

  @override
  List<Object?> get props =>
      [id, assignmentId, proofType, imageUrl, recipientName, notes, createdAt];
}

class DeliveryAssignmentModel extends Equatable {
  final String id;
  final String orderId;
  final String orderNumber;
  final String orderStatus;
  final String deliveryPersonnelId;
  final String driverName;
  final String driverPhone;
  final String driverVehicle;
  final String customerName;
  final String customerPhone;
  final String customerEmail;
  final String customerProfileImage;
  final DeliveryAddressSnapshot deliveryAddress;
  final AssignmentStatus status;
  final String statusRaw;
  final DateTime? assignedAt;
  final DateTime? acceptedAt;
  final DateTime? pickedUpAt;
  final DateTime? deliveredAt;
  final String failureReason;
  final List<DeliveryProofModel> proofs;

  const DeliveryAssignmentModel({
    required this.id,
    required this.orderId,
    this.orderNumber = '',
    this.orderStatus = '',
    this.deliveryPersonnelId = '',
    this.driverName = '',
    this.driverPhone = '',
    this.driverVehicle = '',
    this.customerName = '',
    this.customerPhone = '',
    this.customerEmail = '',
    this.customerProfileImage = '',
    this.deliveryAddress = const DeliveryAddressSnapshot(),
    this.status = AssignmentStatus.assigned,
    this.statusRaw = 'ASSIGNED',
    this.assignedAt,
    this.acceptedAt,
    this.pickedUpAt,
    this.deliveredAt,
    this.failureReason = '',
    this.proofs = const [],
  });

  String get displayOrderNumber => orderNumber.isNotEmpty ? orderNumber : orderId;

  String get effectiveCustomerName => customerName.trim().isNotEmpty
      ? customerName.trim()
      : deliveryAddress.recipientName.trim();

  String get effectiveCustomerPhone => customerPhone.trim().isNotEmpty
      ? customerPhone.trim()
      : deliveryAddress.recipientPhone.trim();

  factory DeliveryAssignmentModel.fromJson(Map<String, dynamic> json) {
    String s(dynamic v) => v == null ? '' : v.toString();
    DateTime? dt(dynamic v) =>
        v == null ? null : DateTime.tryParse('$v')?.toLocal();

    final orderMap = json['order'] is Map ? json['order'] as Map : null;
    final customerMap = json['customer'] is Map
        ? json['customer'] as Map
        : (orderMap != null && orderMap['customer'] is Map
            ? orderMap['customer'] as Map
            : (orderMap != null && orderMap['user'] is Map
                ? orderMap['user'] as Map
                : null));
    final customerUserMap =
        (customerMap != null && customerMap['user'] is Map)
            ? customerMap['user'] as Map
            : null;

    final addrMap = json['deliveryAddress'] is Map
        ? Map<String, dynamic>.from(json['deliveryAddress'] as Map)
        : (orderMap != null && orderMap['deliveryAddressSnapshot'] is Map
            ? Map<String, dynamic>.from(orderMap['deliveryAddressSnapshot'] as Map)
            : null);

    final proofCandidates = [
      DeliveryProofModel.listFrom(json['proofs']),
      DeliveryProofModel.listFrom(json['deliveryProofs']),
      DeliveryProofModel.listFrom(orderMap?['deliveryProofs']),
      DeliveryProofModel.listFrom(orderMap?['proofs']),
    ];
    final proofs = proofCandidates.firstWhere(
      (l) => l.isNotEmpty,
      orElse: () => const <DeliveryProofModel>[],
    );

    final rawStatus = s(json['status']);

    final parsedCustomerName = [
      s(customerMap?['firstName'] ?? customerUserMap?['firstName']),
      s(customerMap?['lastName'] ?? customerUserMap?['lastName']),
    ].where((p) => p.trim().isNotEmpty).join(' ');

    return DeliveryAssignmentModel(
      id: s(json['id']),
      orderId: s(json['orderId']),
      orderNumber: s(json['orderNumber'] ?? orderMap?['orderNumber']),
      orderStatus: s(json['orderStatus'] ?? orderMap?['status']),
      deliveryPersonnelId: s(json['deliveryPersonnelId']),
      driverName: s(json['driverName']),
      driverPhone: s(json['driverPhone']),
      driverVehicle: s(json['driverVehicle']),
      customerName: s(json['customerName']).isNotEmpty
          ? s(json['customerName'])
          : (parsedCustomerName.isNotEmpty
              ? parsedCustomerName
              : s(customerMap?['name'] ?? orderMap?['customerName'])),
      customerPhone: s(
        json['customerPhone'] ??
            orderMap?['customerPhone'] ??
            customerMap?['phone'] ??
            customerUserMap?['phone'],
      ),
      customerEmail: s(
        json['customerEmail'] ??
            orderMap?['customerEmail'] ??
            customerMap?['email'] ??
            customerUserMap?['email'],
      ),
      customerProfileImage: s(
        json['customerProfileImage'] ??
            json['customerAvatar'] ??
            orderMap?['customerProfileImage'] ??
            customerMap?['profileImage'] ??
            customerMap?['avatar'] ??
            customerMap?['image'] ??
            customerUserMap?['profileImage'] ??
            customerUserMap?['avatar'],
      ),
      deliveryAddress: DeliveryAddressSnapshot.fromJson(addrMap),
      status: AssignmentStatus.fromApi(rawStatus),
      statusRaw: rawStatus,
      assignedAt: dt(json['assignedAt']),
      acceptedAt: dt(json['acceptedAt']),
      pickedUpAt: dt(json['pickedUpAt']),
      deliveredAt: dt(json['deliveredAt']),
      failureReason: s(json['failureReason']),
      proofs: proofs,
    );
  }

  DeliveryAssignmentModel copyWith({
    String? orderNumber,
    String? orderStatus,
    String? customerName,
    String? customerPhone,
    String? customerEmail,
    String? customerProfileImage,
    DeliveryAddressSnapshot? deliveryAddress,
    AssignmentStatus? status,
    String? statusRaw,
    DateTime? acceptedAt,
    DateTime? pickedUpAt,
    DateTime? deliveredAt,
    String? failureReason,
    List<DeliveryProofModel>? proofs,
  }) =>
      DeliveryAssignmentModel(
        id: id,
        orderId: orderId,
        orderNumber: orderNumber ?? this.orderNumber,
        orderStatus: orderStatus ?? this.orderStatus,
        deliveryPersonnelId: deliveryPersonnelId,
        driverName: driverName,
        driverPhone: driverPhone,
        driverVehicle: driverVehicle,
        customerName: customerName ?? this.customerName,
        customerPhone: customerPhone ?? this.customerPhone,
        customerEmail: customerEmail ?? this.customerEmail,
        customerProfileImage: customerProfileImage ?? this.customerProfileImage,
        deliveryAddress: deliveryAddress ?? this.deliveryAddress,
        status: status ?? this.status,
        statusRaw: statusRaw ?? this.statusRaw,
        assignedAt: assignedAt,
        acceptedAt: acceptedAt ?? this.acceptedAt,
        pickedUpAt: pickedUpAt ?? this.pickedUpAt,
        deliveredAt: deliveredAt ?? this.deliveredAt,
        failureReason: failureReason ?? this.failureReason,
        proofs: proofs ?? this.proofs,
      );

  @override
  List<Object?> get props => [
        id,
        orderId,
        orderNumber,
        orderStatus,
        deliveryPersonnelId,
        customerName,
        customerPhone,
        customerEmail,
        customerProfileImage,
        deliveryAddress,
        status,
        statusRaw,
        assignedAt,
        acceptedAt,
        pickedUpAt,
        deliveredAt,
        failureReason,
        proofs,
      ];
}
