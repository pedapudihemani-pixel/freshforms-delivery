import 'package:equatable/equatable.dart';

abstract class DriverProfileEvent extends Equatable {
  const DriverProfileEvent();
  @override
  List<Object?> get props => [];
}

/// 1. GET /api/v1/delivery-personnel/me (or /auth/profile)
class LoadDriverProfileEvent extends DriverProfileEvent {
  final String driverId;
  const LoadDriverProfileEvent([this.driverId = '']);

  @override
  List<Object?> get props => [driverId];
}

/// 2. PATCH /api/v1/delivery-personnel/me (or /auth/profile)
class UpdateDriverProfileEvent extends DriverProfileEvent {
  final String driverId;
  final String firstName;
  final String lastName;
  final String email;
  final String phone;
  final String vehicleNumber;
  final String vehicleType;
  final String? profileImage;
  final String? addressProof;
  final bool? isAvailable;

  const UpdateDriverProfileEvent({
    this.driverId = '',
    required this.firstName,
    required this.lastName,
    required this.email,
    required this.phone,
    required this.vehicleNumber,
    required this.vehicleType,
    this.profileImage,
    this.addressProof,
    this.isAvailable,
  });

  @override
  List<Object?> get props => [
        driverId,
        firstName,
        lastName,
        email,
        phone,
        vehicleNumber,
        vehicleType,
        profileImage,
        addressProof,
        isAvailable,
      ];
}

/// 3. POST /api/v1/delivery-personnel/me/image (or /auth/profile/image)
class UploadDriverProfileImageEvent extends DriverProfileEvent {
  final String base64Data;
  final String fileName;
  final String driverId;

  const UploadDriverProfileImageEvent({
    required this.base64Data,
    this.fileName = 'driver-photo.jpg',
    this.driverId = '',
  });

  @override
  List<Object?> get props => [base64Data, fileName, driverId];
}

/// 4. POST / PATCH / PUT /api/v1/delivery-personnel/me/address-proof
class UploadDriverAddressProofEvent extends DriverProfileEvent {
  final String base64Data;
  final String fileName;
  final bool isEdit;
  final String driverId;

  const UploadDriverAddressProofEvent({
    required this.base64Data,
    this.fileName = 'aadhaar-kyc.jpg',
    this.isEdit = false,
    this.driverId = '',
  });

  @override
  List<Object?> get props => [base64Data, fileName, isEdit, driverId];
}

/// 5. DELETE /api/v1/delivery-personnel/me/address-proof
class DeleteDriverAddressProofEvent extends DriverProfileEvent {
  final String driverId;
  const DeleteDriverAddressProofEvent([this.driverId = '']);

  @override
  List<Object?> get props => [driverId];
}

/// Reset / remove profile photo back to default
class RemoveDriverProfileImageEvent extends DriverProfileEvent {
  final String driverId;
  const RemoveDriverProfileImageEvent([this.driverId = '']);

  @override
  List<Object?> get props => [driverId];
}

/// GET /api/v1/delivery-personnel/me/availability
class LoadDriverAvailabilityEvent extends DriverProfileEvent {
  final String driverId;
  const LoadDriverAvailabilityEvent([this.driverId = '']);

  @override
  List<Object?> get props => [driverId];
}

/// PATCH /api/v1/delivery-personnel/me/availability
class ToggleDriverAvailabilityEvent extends DriverProfileEvent {
  final String driverId;
  final bool isAvailable;

  const ToggleDriverAvailabilityEvent({
    this.driverId = '',
    required this.isAvailable,
  });

  @override
  List<Object?> get props => [driverId, isAvailable];
}

class ResetDriverProfileEvent extends DriverProfileEvent {}
