import 'package:equatable/equatable.dart';

class UserModel extends Equatable {
  final String id;
  final String name;
  final String firstName;
  final String lastName;
  final String phone;
  final String email;
  final String status;
  final String deliveryPersonnelId;
  final String customerId;
  final List<String> roles;
  final List<String> permissions;

  const UserModel({
    required this.id,
    required this.name,
    this.firstName = '',
    this.lastName = '',
    required this.phone,
    this.email = '',
    this.status = 'ACTIVE',
    this.deliveryPersonnelId = '',
    this.customerId = '',
    this.roles = const [],
    this.permissions = const [],
  });

  /// Effective ID to use when calling `/api/v1/delivery-personnel/{id}`.
  /// Backend supports both `driver.id` and `driver.userId`.
  String get effectiveDriverId =>
      deliveryPersonnelId.isNotEmpty ? deliveryPersonnelId : id;

  factory UserModel.fromJson(Map<String, dynamic> json) {
    String str(dynamic v) => v == null ? '' : v.toString();
    List<String> list(dynamic v) =>
        v is List ? v.map((e) => e.toString()).toList() : const <String>[];

    final first = str(json['firstName']);
    final last = str(json['lastName']);
    final fullName = [first, last].where((s) => s.trim().isNotEmpty).join(' ');

    return UserModel(
      id: str(json['id']),
      name: fullName.isNotEmpty ? fullName : str(json['name']),
      firstName: first,
      lastName: last,
      phone: str(json['phone']),
      email: str(json['email']),
      status: str(json['status']).isEmpty ? 'ACTIVE' : str(json['status']),
      deliveryPersonnelId: str(json['deliveryPersonnelId']),
      customerId: str(json['customerId']),
      roles: list(json['roles']),
      permissions: list(json['permissions']),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'firstName': firstName,
        'lastName': lastName,
        'phone': phone,
        'email': email,
        'status': status,
        'deliveryPersonnelId': deliveryPersonnelId,
        'customerId': customerId,
        'roles': roles,
        'permissions': permissions,
      };

  UserModel copyWith({
    String? id,
    String? name,
    String? firstName,
    String? lastName,
    String? phone,
    String? email,
    String? status,
    String? deliveryPersonnelId,
    String? customerId,
    List<String>? roles,
    List<String>? permissions,
  }) {
    return UserModel(
      id: id ?? this.id,
      name: name ?? this.name,
      firstName: firstName ?? this.firstName,
      lastName: lastName ?? this.lastName,
      phone: phone ?? this.phone,
      email: email ?? this.email,
      status: status ?? this.status,
      deliveryPersonnelId: deliveryPersonnelId ?? this.deliveryPersonnelId,
      customerId: customerId ?? this.customerId,
      roles: roles ?? this.roles,
      permissions: permissions ?? this.permissions,
    );
  }

  @override
  List<Object?> get props => [
        id,
        name,
        firstName,
        lastName,
        phone,
        email,
        status,
        deliveryPersonnelId,
        customerId,
        roles,
        permissions,
      ];
}
