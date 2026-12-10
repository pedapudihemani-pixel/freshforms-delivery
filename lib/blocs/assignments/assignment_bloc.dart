import 'package:flutter_bloc/flutter_bloc.dart';
import '../../core/network/api_exception.dart';
import '../../core/services/order_alert_service.dart';
import '../../data/models/delivery_assignment_model.dart';
import '../../data/repositories/delivery_assignment_repository.dart';
import 'assignment_event.dart';
import 'assignment_state.dart';

class AssignmentBloc extends Bloc<AssignmentEvent, AssignmentState> {
  final DeliveryAssignmentRepository _repository;

  AssignmentBloc({DeliveryAssignmentRepository? repository})
      : _repository = repository ?? DeliveryAssignmentRepository(),
        super(const AssignmentState()) {
    on<LoadMyAssignmentsEvent>(_onLoadMyAssignments);
    on<LoadAssignmentByIdEvent>(_onLoadAssignmentById);
    on<UpdateAssignmentStatusEvent>(_onUpdateStatus);
    on<CancelAssignmentEvent>(_onCancelAssignment);
    on<UpdateDeliveryLocationEvent>(_onUpdateLocation);
    on<UploadDeliveryProofEvent>(_onUploadProof);
    on<UpdateDeliveryProofEvent>(_onUpdateProof);
    on<DeleteDeliveryProofEvent>(_onDeleteProof);
    on<VerifyDeliveryOtpEvent>(_onVerifyOtp);
    on<ResetAssignmentsEvent>(_onReset);
  }

  String _err(Object e) => e is ApiException
      ? e.message
      : 'Something went wrong with delivery assignment. Please try again.';

  DeliveryAssignmentModel _mergeWithPrev(
    DeliveryAssignmentModel updated,
    DeliveryAssignmentModel prev,
  ) {
    return updated.copyWith(
      orderNumber: updated.orderNumber.isNotEmpty
          ? updated.orderNumber
          : prev.orderNumber,
      customerName: updated.customerName.isNotEmpty
          ? updated.customerName
          : prev.customerName,
      customerPhone: updated.customerPhone.isNotEmpty
          ? updated.customerPhone
          : prev.customerPhone,
      customerEmail: updated.customerEmail.isNotEmpty
          ? updated.customerEmail
          : prev.customerEmail,
      customerProfileImage: updated.customerProfileImage.isNotEmpty
          ? updated.customerProfileImage
          : prev.customerProfileImage,
      deliveryAddress: updated.deliveryAddress.addressLine1.isNotEmpty
          ? updated.deliveryAddress
          : prev.deliveryAddress,
      proofs: updated.proofs.isNotEmpty ? updated.proofs : prev.proofs,
    );
  }

  List<DeliveryAssignmentModel> _upsertInList(
    List<DeliveryAssignmentModel> list,
    DeliveryAssignmentModel updated,
  ) {
    final idx = list.indexWhere((a) =>
        a.id == updated.id ||
        (a.orderId.isNotEmpty && a.orderId == updated.orderId));
    if (idx < 0) return [updated, ...list];
    final merged = _mergeWithPrev(updated, list[idx]);
    final copy = List<DeliveryAssignmentModel>.from(list);
    copy[idx] = merged;
    return copy;
  }

  Future<void> _onLoadMyAssignments(
    LoadMyAssignmentsEvent event,
    Emitter<AssignmentState> emit,
  ) async {
    if (!event.silent) {
      emit(state.copyWith(isLoading: true, clearMessages: true));
    }
    try {
      final res = await _repository.getMyAssignments(
        limit: 100,
        status: event.statusFilter,
      );
      final mergedItems = res.items.map((fresh) {
        final prev = state.byId(fresh.id) ??
            (fresh.orderId.isNotEmpty ? state.byId(fresh.orderId) : null);
        return prev == null ? fresh : _mergeWithPrev(fresh, prev);
      }).toList();
      emit(state.copyWith(
        assignments: mergedItems,
        hasLoaded: true,
        isLoading: false,
        clearMessages: true,
      ));
    } catch (e) {
      emit(state.copyWith(
        hasLoaded: true,
        isLoading: false,
        errorMessage: event.silent ? null : _err(e),
      ));
    }
  }

  Future<void> _onLoadAssignmentById(
    LoadAssignmentByIdEvent event,
    Emitter<AssignmentState> emit,
  ) async {
    try {
      final detail = await _repository.getAssignmentById(event.assignmentId);
      final updatedList = _upsertInList(state.assignments, detail);
      final merged = updatedList.firstWhere(
        (a) => a.id == detail.id,
        orElse: () => detail,
      );
      emit(state.copyWith(
        assignments: updatedList,
        selectedAssignment: merged,
      ));
    } catch (e) {
      emit(state.copyWith(errorMessage: _err(e)));
    }
  }

  Future<void> _onUpdateStatus(
    UpdateAssignmentStatusEvent event,
    Emitter<AssignmentState> emit,
  ) async {
    // Enforce business rule: do not allow cancellation/rejection after pickup
    final existing = state.byId(event.assignmentId);
    if (event.status == AssignmentStatus.rejected &&
        existing != null &&
        !existing.status.canCancel) {
      emit(state.copyWith(
        errorMessage: 'Order cannot be cancelled after pickup.',
      ));
      return;
    }

    emit(state.copyWith(
      isActionInProgress: true,
      activeAssignmentId: event.assignmentId,
      clearMessages: true,
    ));
    OrderAlertService.instance.stopRingAndDismiss();
    try {
      final updated = await _repository.updateStatus(
        id: event.assignmentId,
        status: event.status,
        reason: event.reason,
      );
      final updatedList = _upsertInList(state.assignments, updated);
      emit(state.copyWith(
        assignments: updatedList,
        selectedAssignment: updated,
        isActionInProgress: false,
        actionSuccessMessage:
            'Order status updated to ${event.status.displayLabel}',
      ));
    } catch (e) {
      emit(state.copyWith(
        isActionInProgress: false,
        errorMessage: _err(e),
      ));
    }
  }

  /// POST /api/v1/delivery-assignments/{id}/cancel-request
  Future<void> _onCancelAssignment(
    CancelAssignmentEvent event,
    Emitter<AssignmentState> emit,
  ) async {
    final existing = state.byId(event.assignmentId);
    if (existing != null && !existing.status.canCancel) {
      emit(state.copyWith(
        errorMessage: 'Order cannot be cancelled after pickup.',
      ));
      return;
    }

    emit(state.copyWith(
      isActionInProgress: true,
      activeAssignmentId: event.assignmentId,
      clearMessages: true,
    ));
    OrderAlertService.instance.stopRingAndDismiss();
    try {
      final updated = await _repository.cancelAssignment(
        id: event.assignmentId,
        reason: event.reason,
      );
      final updatedList = _upsertInList(state.assignments, updated);
      emit(state.copyWith(
        assignments: updatedList,
        selectedAssignment: updated,
        isActionInProgress: false,
        actionSuccessMessage: 'Order cancelled and reassigned to dispatch.',
      ));
    } catch (e) {
      emit(state.copyWith(
        isActionInProgress: false,
        errorMessage: _err(e),
      ));
    }
  }

  Future<void> _onUpdateLocation(
    UpdateDeliveryLocationEvent event,
    Emitter<AssignmentState> emit,
  ) async {
    try {
      await _repository.updateLocation(
        id: event.assignmentId,
        latitude: event.latitude,
        longitude: event.longitude,
        accuracy: event.accuracy,
        speed: event.speed,
      );
      if (!event.silent) {
        emit(state.copyWith(
          actionSuccessMessage: 'Live delivery location updated!',
        ));
      }
    } catch (e) {
      if (!event.silent) {
        emit(state.copyWith(errorMessage: _err(e)));
      }
    }
  }

  Future<void> _onUploadProof(
    UploadDeliveryProofEvent event,
    Emitter<AssignmentState> emit,
  ) async {
    emit(state.copyWith(
      isActionInProgress: true,
      activeAssignmentId: event.assignmentId,
      clearMessages: true,
    ));
    OrderAlertService.instance.stopRingAndDismiss();
    try {
      final raw = await _repository.uploadProof(
        id: event.assignmentId,
        proofType: event.proofType,
        base64Data: event.base64Data,
        imageUrl: event.imageUrl,
        recipientName: event.recipientName,
        notes: event.notes,
      );
      // Fill any fields missing from the API response with what the driver submitted
      final proof = DeliveryProofModel(
        id: raw.id.isNotEmpty
            ? raw.id
            : DateTime.now().millisecondsSinceEpoch.toString(),
        assignmentId:
            raw.assignmentId.isNotEmpty ? raw.assignmentId : event.assignmentId,
        proofType: raw.proofType.isNotEmpty ? raw.proofType : event.proofType,
        imageUrl: raw.imageUrl.isNotEmpty
            ? raw.imageUrl
            : (event.base64Data ?? event.imageUrl ?? ''),
        recipientName: raw.recipientName.isNotEmpty
            ? raw.recipientName
            : (event.recipientName ?? ''),
        notes: raw.notes.isNotEmpty ? raw.notes : (event.notes ?? ''),
        createdAt: raw.createdAt ?? DateTime.now(),
      );
      final current = state.byId(event.assignmentId);
      List<DeliveryAssignmentModel> updatedList = state.assignments;
      DeliveryAssignmentModel? selected = state.selectedAssignment;
      if (current != null) {
        final withProof = current.copyWith(proofs: [...current.proofs, proof]);
        updatedList = _upsertInList(state.assignments, withProof);
        selected = withProof;
      }
      emit(state.copyWith(
        assignments: updatedList,
        selectedAssignment: selected,
        isActionInProgress: false,
        actionSuccessMessage:
            'Delivery proof (${event.proofType}) uploaded successfully!',
      ));
      add(LoadAssignmentByIdEvent(event.assignmentId));
    } catch (e) {
      emit(state.copyWith(
        isActionInProgress: false,
        errorMessage: _err(e),
      ));
    }
  }

  /// PATCH /api/v1/delivery-assignments/{id}/proof/{proofId}
  Future<void> _onUpdateProof(
    UpdateDeliveryProofEvent event,
    Emitter<AssignmentState> emit,
  ) async {
    emit(state.copyWith(
      isActionInProgress: true,
      activeAssignmentId: event.assignmentId,
      clearMessages: true,
    ));
    try {
      final raw = await _repository.updateProof(
        id: event.assignmentId,
        proofId: event.proofId,
        proofType: event.proofType,
        base64Data: event.base64Data,
        imageUrl: event.imageUrl,
        recipientName: event.recipientName,
        notes: event.notes,
      );

      final current = state.byId(event.assignmentId);
      final existingProof = current?.proofs
          .where((p) => p.id == event.proofId)
          .firstOrNull;

      final updatedProof = DeliveryProofModel(
        id: raw.id.isNotEmpty
            ? raw.id
            : (event.proofId ??
                DateTime.now().millisecondsSinceEpoch.toString()),
        assignmentId:
            raw.assignmentId.isNotEmpty ? raw.assignmentId : event.assignmentId,
        proofType: raw.proofType.isNotEmpty ? raw.proofType : event.proofType,
        imageUrl: raw.imageUrl.isNotEmpty
            ? raw.imageUrl
            : (event.base64Data ??
                event.imageUrl ??
                existingProof?.imageUrl ??
                ''),
        recipientName: raw.recipientName.isNotEmpty
            ? raw.recipientName
            : (event.recipientName ?? existingProof?.recipientName ?? ''),
        notes: raw.notes.isNotEmpty
            ? raw.notes
            : (event.notes ?? existingProof?.notes ?? ''),
        createdAt: raw.createdAt ?? existingProof?.createdAt ?? DateTime.now(),
      );

      List<DeliveryAssignmentModel> updatedList = state.assignments;
      DeliveryAssignmentModel? selected = state.selectedAssignment;
      if (current != null) {
        final nextProofs = List<DeliveryProofModel>.from(current.proofs);
        final idx = nextProofs.indexWhere((p) => p.id == updatedProof.id);
        if (idx >= 0) {
          nextProofs[idx] = updatedProof;
        } else {
          nextProofs.add(updatedProof);
        }
        final withProof = current.copyWith(proofs: nextProofs);
        final listIdx = updatedList.indexWhere((a) => a.id == current.id);
        if (listIdx >= 0) {
          final copy = List<DeliveryAssignmentModel>.from(updatedList);
          copy[listIdx] = withProof;
          updatedList = copy;
        }
        selected = withProof;
      }

      emit(state.copyWith(
        assignments: updatedList,
        selectedAssignment: selected,
        isActionInProgress: false,
        actionSuccessMessage: 'Delivery proof updated successfully!',
      ));
      add(LoadAssignmentByIdEvent(event.assignmentId));
    } catch (e) {
      emit(state.copyWith(
        isActionInProgress: false,
        errorMessage: _err(e),
      ));
    }
  }

  /// DELETE /api/v1/delivery-assignments/{id}/proof/{proofId}
  Future<void> _onDeleteProof(
    DeleteDeliveryProofEvent event,
    Emitter<AssignmentState> emit,
  ) async {
    emit(state.copyWith(
      isActionInProgress: true,
      activeAssignmentId: event.assignmentId,
      clearMessages: true,
    ));
    try {
      await _repository.deleteProof(
        id: event.assignmentId,
        proofId: event.proofId,
      );
      final current = state.byId(event.assignmentId);
      List<DeliveryAssignmentModel> updatedList = state.assignments;
      DeliveryAssignmentModel? selected = state.selectedAssignment;
      if (current != null) {
        final remaining =
            current.proofs.where((p) => p.id != event.proofId).toList();
        final withoutProof = current.copyWith(proofs: remaining);
        final listIdx = updatedList.indexWhere((a) => a.id == current.id);
        if (listIdx >= 0) {
          final copy = List<DeliveryAssignmentModel>.from(updatedList);
          copy[listIdx] = withoutProof;
          updatedList = copy;
        }
        selected = withoutProof;
      }
      emit(state.copyWith(
        assignments: updatedList,
        selectedAssignment: selected,
        isActionInProgress: false,
        actionSuccessMessage: 'Delivery proof deleted successfully!',
      ));
    } catch (e) {
      emit(state.copyWith(
        isActionInProgress: false,
        errorMessage: _err(e),
      ));
    }
  }

  /// POST /api/v1/delivery-assignments/{id}/verify-otp
  Future<void> _onVerifyOtp(
    VerifyDeliveryOtpEvent event,
    Emitter<AssignmentState> emit,
  ) async {
    final current = state.byId(event.assignmentId);
    if (current != null && current.status == AssignmentStatus.delivered) {
      emit(state.copyWith(
        actionSuccessMessage: 'This order is already marked as Delivered.',
      ));
      return;
    }

    emit(state.copyWith(
      isActionInProgress: true,
      activeAssignmentId: event.assignmentId,
      clearMessages: true,
    ));
    OrderAlertService.instance.stopRingAndDismiss();
    try {
      final res = await _repository.verifyOtp(
        id: event.assignmentId,
        otp: event.otp,
        orderId: event.orderId ?? current?.orderId,
      );
      List<DeliveryAssignmentModel> updatedList = state.assignments;
      DeliveryAssignmentModel? selected = state.selectedAssignment;
      if (current != null) {
        final delivered = current.copyWith(
          status: AssignmentStatus.delivered,
          statusRaw: 'DELIVERED',
          orderStatus: 'DELIVERED',
          deliveredAt: DateTime.now(),
        );
        updatedList = _upsertInList(state.assignments, delivered);
        selected = delivered;
      }
      final msg = (res['message'] ?? '').toString().trim();
      emit(state.copyWith(
        assignments: updatedList,
        selectedAssignment: selected,
        isActionInProgress: false,
        otpVerifiedJustNow: true,
        actionSuccessMessage: msg.isNotEmpty
            ? msg
            : 'Customer OTP verified! Order marked as Delivered.',
      ));
    } catch (e) {
      emit(state.copyWith(
        isActionInProgress: false,
        errorMessage: _err(e),
      ));
    }
  }

  void _onReset(ResetAssignmentsEvent event, Emitter<AssignmentState> emit) {
    emit(const AssignmentState());
  }
}
