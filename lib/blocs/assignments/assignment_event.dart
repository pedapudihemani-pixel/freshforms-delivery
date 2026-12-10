import 'package:equatable/equatable.dart';
import '../../data/models/delivery_assignment_model.dart';

abstract class AssignmentEvent extends Equatable {
  const AssignmentEvent();
  @override
  List<Object?> get props => [];
}

class LoadMyAssignmentsEvent extends AssignmentEvent {
  final String? statusFilter;
  final bool silent;

  const LoadMyAssignmentsEvent({
    this.statusFilter,
    this.silent = false,
  });

  @override
  List<Object?> get props => [statusFilter, silent];
}

class LoadAssignmentByIdEvent extends AssignmentEvent {
  final String assignmentId;
  const LoadAssignmentByIdEvent(this.assignmentId);

  @override
  List<Object?> get props => [assignmentId];
}

class UpdateAssignmentStatusEvent extends AssignmentEvent {
  final String assignmentId;
  final AssignmentStatus status;
  final String? reason;

  const UpdateAssignmentStatusEvent({
    required this.assignmentId,
    required this.status,
    this.reason,
  });

  @override
  List<Object?> get props => [assignmentId, status, reason];
}

/// POST /api/v1/delivery-assignments/{id}/cancel-request
class CancelAssignmentEvent extends AssignmentEvent {
  final String assignmentId;
  final String reason;

  const CancelAssignmentEvent({
    required this.assignmentId,
    required this.reason,
  });

  @override
  List<Object?> get props => [assignmentId, reason];
}

class UpdateDeliveryLocationEvent extends AssignmentEvent {
  final String assignmentId;
  final double latitude;
  final double longitude;
  final double? accuracy;
  final double? speed;
  final bool silent;

  const UpdateDeliveryLocationEvent({
    required this.assignmentId,
    required this.latitude,
    required this.longitude,
    this.accuracy,
    this.speed,
    this.silent = false,
  });

  @override
  List<Object?> get props =>
      [assignmentId, latitude, longitude, accuracy, speed, silent];
}

class UploadDeliveryProofEvent extends AssignmentEvent {
  final String assignmentId;
  final String proofType;
  final String? base64Data;
  final String? imageUrl;
  final String? recipientName;
  final String? notes;

  const UploadDeliveryProofEvent({
    required this.assignmentId,
    required this.proofType,
    this.base64Data,
    this.imageUrl,
    this.recipientName,
    this.notes,
  });

  @override
  List<Object?> get props =>
      [assignmentId, proofType, base64Data, imageUrl, recipientName, notes];
}

/// PATCH /api/v1/delivery-assignments/{id}/proof/{proofId}
class UpdateDeliveryProofEvent extends AssignmentEvent {
  final String assignmentId;
  final String? proofId;
  final String proofType;
  final String? base64Data;
  final String? imageUrl;
  final String? recipientName;
  final String? notes;

  const UpdateDeliveryProofEvent({
    required this.assignmentId,
    this.proofId,
    required this.proofType,
    this.base64Data,
    this.imageUrl,
    this.recipientName,
    this.notes,
  });

  @override
  List<Object?> get props => [
        assignmentId,
        proofId,
        proofType,
        base64Data,
        imageUrl,
        recipientName,
        notes,
      ];
}

/// DELETE /api/v1/delivery-assignments/{id}/proof/{proofId}
class DeleteDeliveryProofEvent extends AssignmentEvent {
  final String assignmentId;
  final String proofId;

  const DeleteDeliveryProofEvent({
    required this.assignmentId,
    required this.proofId,
  });

  @override
  List<Object?> get props => [assignmentId, proofId];
}

class VerifyDeliveryOtpEvent extends AssignmentEvent {
  final String assignmentId;
  final String? orderId;
  final String otp;

  const VerifyDeliveryOtpEvent({
    required this.assignmentId,
    this.orderId,
    required this.otp,
  });

  @override
  List<Object?> get props => [assignmentId, orderId, otp];
}

class ResetAssignmentsEvent extends AssignmentEvent {}
