import 'package:equatable/equatable.dart';

class DeliveryPersonnelModel extends Equatable {
  final String id;
  final String userId;
  final String firstName;
  final String lastName;
  final String phone;
  final String email;
  final String profileImage;
  final String addressProof;
  final String vehicleNumber;
  final String vehicleType;
  final bool isAvailable;
  final double? currentLatitude;
  final double? currentLongitude;
  final int activeOrderCount;
  final int totalDeliveredOrders;
  final String status;

  const DeliveryPersonnelModel({
    required this.id,
    required this.userId,
    required this.firstName,
    required this.lastName,
    required this.phone,
    this.email = '',
    this.profileImage = '',
    this.addressProof = '',
    this.vehicleNumber = '',
    this.vehicleType = '',
    this.isAvailable = true,
    this.currentLatitude,
    this.currentLongitude,
    this.activeOrderCount = 0,
    this.totalDeliveredOrders = 0,
    this.status = 'ACTIVE',
  });

  String get fullName =>
      [firstName.trim(), lastName.trim()].where((s) => s.isNotEmpty).join(' ');

  String get vehicleSummary => [
        if (vehicleType.trim().isNotEmpty) vehicleType.trim(),
        if (vehicleNumber.trim().isNotEmpty) vehicleNumber.trim(),
      ].join(' • ');

  factory DeliveryPersonnelModel.fromJson(Map<String, dynamic> json) {
    String s(dynamic v) => v == null ? '' : v.toString();
    int i(dynamic v) => v is num ? v.toInt() : int.tryParse('${v ?? ''}') ?? 0;
    double? d(dynamic v) =>
        v is num ? v.toDouble() : (v == null ? null : double.tryParse('$v'));

    return DeliveryPersonnelModel(
      id: s(json['id']),
      userId: s(json['userId']),
      firstName: s(json['firstName']),
      lastName: s(json['lastName']),
      phone: s(json['phone']),
      email: s(json['email']),
      profileImage: s(
        json['profileImage'] ??
            json['avatar'] ??
            json['profilePhoto'] ??
            json['image'],
      ),
      addressProof: s(
        json['addressProof'] ??
            json['addressProofUrl'] ??
            json['kycDocument'] ??
            json['aadhaarUrl'],
      ),
      vehicleNumber: s(json['vehicleNumber']),
      vehicleType: s(json['vehicleType']),
      isAvailable:
          json['isAvailable'] is bool ? json['isAvailable'] as bool : true,
      currentLatitude: d(json['currentLatitude']),
      currentLongitude: d(json['currentLongitude']),
      activeOrderCount: i(json['activeOrderCount']),
      totalDeliveredOrders: i(json['totalDeliveredOrders']),
      status: s(json['status']).isEmpty ? 'ACTIVE' : s(json['status']),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'userId': userId,
        'firstName': firstName,
        'lastName': lastName,
        'phone': phone,
        'email': email,
        'profileImage': profileImage,
        'addressProof': addressProof,
        'vehicleNumber': vehicleNumber,
        'vehicleType': vehicleType,
        'isAvailable': isAvailable,
        'currentLatitude': currentLatitude,
        'currentLongitude': currentLongitude,
        'activeOrderCount': activeOrderCount,
        'totalDeliveredOrders': totalDeliveredOrders,
        'status': status,
      };

  DeliveryPersonnelModel copyWith({
    String? firstName,
    String? lastName,
    String? phone,
    String? email,
    String? profileImage,
    String? addressProof,
    String? vehicleNumber,
    String? vehicleType,
    bool? isAvailable,
    int? activeOrderCount,
    String? status,
  }) =>
      DeliveryPersonnelModel(
        id: id,
        userId: userId,
        firstName: firstName ?? this.firstName,
        lastName: lastName ?? this.lastName,
        phone: phone ?? this.phone,
        email: email ?? this.email,
        profileImage: profileImage ?? this.profileImage,
        addressProof: addressProof ?? this.addressProof,
        vehicleNumber: vehicleNumber ?? this.vehicleNumber,
        vehicleType: vehicleType ?? this.vehicleType,
        isAvailable: isAvailable ?? this.isAvailable,
        currentLatitude: currentLatitude,
        currentLongitude: currentLongitude,
        activeOrderCount: activeOrderCount ?? this.activeOrderCount,
        totalDeliveredOrders: totalDeliveredOrders,
        status: status ?? this.status,
      );

  @override
  List<Object?> get props => [
        id,
        userId,
        firstName,
        lastName,
        phone,
        email,
        profileImage,
        addressProof,
        vehicleNumber,
        vehicleType,
        isAvailable,
        currentLatitude,
        currentLongitude,
        activeOrderCount,
        totalDeliveredOrders,
        status,
      ];
}
