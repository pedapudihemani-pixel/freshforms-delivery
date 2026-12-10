import 'package:equatable/equatable.dart';
import '../../data/models/delivery_assignment_model.dart';

class AssignmentState extends Equatable {
  final List<DeliveryAssignmentModel> assignments;
  final DeliveryAssignmentModel? selectedAssignment;
  final bool hasLoaded;
  final bool isLoading;
  final bool isActionInProgress;
  final String? activeAssignmentId;
  final String? errorMessage;
  final String? actionSuccessMessage;
  final bool otpVerifiedJustNow;

  const AssignmentState({
    this.assignments = const [],
    this.selectedAssignment,
    this.hasLoaded = false,
    this.isLoading = false,
    this.isActionInProgress = false,
    this.activeAssignmentId,
    this.errorMessage,
    this.actionSuccessMessage,
    this.otpVerifiedJustNow = false,
  });

  List<DeliveryAssignmentModel> get activeAssignments =>
      assignments.where((a) => a.status.isActive).toList();

  List<DeliveryAssignmentModel> get newAssignments =>
      assignments.where((a) => a.status == AssignmentStatus.assigned).toList();

  List<DeliveryAssignmentModel> get inProgressAssignments => assignments
      .where((a) =>
          a.status == AssignmentStatus.accepted ||
          a.status == AssignmentStatus.pickedUp ||
          a.status == AssignmentStatus.outForDelivery)
      .toList();

  List<DeliveryAssignmentModel> get completedAssignments =>
      assignments.where((a) => a.status == AssignmentStatus.delivered).toList();

  List<DeliveryAssignmentModel> get failedOrRejectedAssignments => assignments
      .where((a) =>
          a.status == AssignmentStatus.failed ||
          a.status == AssignmentStatus.rejected)
      .toList();

  DeliveryAssignmentModel? byId(String id) {
    final matches =
        assignments.where((a) => a.id == id || a.orderId == id).toList();
    if (matches.isNotEmpty) return matches.first;
    if (selectedAssignment != null &&
        (selectedAssignment!.id == id || selectedAssignment!.orderId == id)) {
      return selectedAssignment;
    }
    return null;
  }

  AssignmentState copyWith({
    List<DeliveryAssignmentModel>? assignments,
    DeliveryAssignmentModel? selectedAssignment,
    bool? hasLoaded,
    bool? isLoading,
    bool? isActionInProgress,
    String? activeAssignmentId,
    String? errorMessage,
    String? actionSuccessMessage,
    bool? otpVerifiedJustNow,
    bool clearMessages = false,
  }) {
    return AssignmentState(
      assignments: assignments ?? this.assignments,
      selectedAssignment: selectedAssignment ?? this.selectedAssignment,
      hasLoaded: hasLoaded ?? this.hasLoaded,
      isLoading: isLoading ?? this.isLoading,
      isActionInProgress: isActionInProgress ?? this.isActionInProgress,
      activeAssignmentId: activeAssignmentId ?? this.activeAssignmentId,
      errorMessage: clearMessages ? null : (errorMessage ?? this.errorMessage),
      actionSuccessMessage: clearMessages
          ? null
          : (actionSuccessMessage ?? this.actionSuccessMessage),
      otpVerifiedJustNow:
          clearMessages ? false : (otpVerifiedJustNow ?? this.otpVerifiedJustNow),
    );
  }

  @override
  List<Object?> get props => [
        assignments,
        selectedAssignment,
        hasLoaded,
        isLoading,
        isActionInProgress,
        activeAssignmentId,
        errorMessage,
        actionSuccessMessage,
        otpVerifiedJustNow,
      ];
}
