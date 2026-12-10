import 'package:flutter_bloc/flutter_bloc.dart';
import '../../core/network/api_exception.dart';
import '../../data/repositories/delivery_personnel_repository.dart';
import 'driver_profile_event.dart';
import 'driver_profile_state.dart';

class DriverProfileBloc extends Bloc<DriverProfileEvent, DriverProfileState> {
  final DeliveryPersonnelRepository _repository;

  DriverProfileBloc({DeliveryPersonnelRepository? repository})
      : _repository = repository ?? DeliveryPersonnelRepository(),
        super(const DriverProfileState()) {
    on<LoadDriverProfileEvent>(_onLoadProfile);
    on<UpdateDriverProfileEvent>(_onUpdateProfile);
    on<UploadDriverProfileImageEvent>(_onUploadProfileImage);
    on<UploadDriverAddressProofEvent>(_onUploadAddressProof);
    on<DeleteDriverAddressProofEvent>(_onDeleteAddressProof);
    on<RemoveDriverProfileImageEvent>(_onRemoveProfileImage);
    on<LoadDriverAvailabilityEvent>(_onLoadAvailability);
    on<ToggleDriverAvailabilityEvent>(_onToggleAvailability);
    on<ResetDriverProfileEvent>(_onReset);
  }

  String _err(Object e) => e is ApiException
      ? e.message
      : 'Unable to update driver profile. Please try again.';

  /// 1. GET /api/v1/delivery-personnel/me (or /auth/profile)
  Future<void> _onLoadProfile(
    LoadDriverProfileEvent event,
    Emitter<DriverProfileState> emit,
  ) async {
    if (state.profile == null) {
      final cached = await _repository.cachedProfile();
      if (cached != null) {
        emit(state.copyWith(profile: cached));
      }
    }

    emit(state.copyWith(isLoading: true, clearMessages: true));
    try {
      final profile = await _repository.getProfile(event.driverId);
      emit(state.copyWith(
        profile: profile,
        isLoading: false,
        clearMessages: true,
      ));
    } catch (e) {
      emit(state.copyWith(
        isLoading: false,
        errorMessage: state.profile == null ? _err(e) : null,
      ));
    }
  }

  /// 2. PATCH /api/v1/delivery-personnel/me (or /auth/profile)
  Future<void> _onUpdateProfile(
    UpdateDriverProfileEvent event,
    Emitter<DriverProfileState> emit,
  ) async {
    final targetId = event.driverId.trim().isNotEmpty
        ? event.driverId.trim()
        : (state.profile?.id ?? '');

    emit(state.copyWith(isSaving: true, clearMessages: true));
    try {
      final updated = await _repository.updateProfile(
        id: targetId,
        firstName: event.firstName,
        lastName: event.lastName,
        email: event.email,
        phone: event.phone,
        vehicleNumber: event.vehicleNumber,
        vehicleType: event.vehicleType,
        profileImage: event.profileImage,
        addressProof: event.addressProof,
        isAvailable: event.isAvailable,
      );
      emit(state.copyWith(
        profile: updated,
        isSaving: false,
        successMessage: 'Driver profile updated successfully!',
      ));
    } catch (e) {
      emit(state.copyWith(
        isSaving: false,
        errorMessage: _err(e),
      ));
    }
  }

  /// 3. POST /api/v1/delivery-personnel/me/image (or /auth/profile/image)
  Future<void> _onUploadProfileImage(
    UploadDriverProfileImageEvent event,
    Emitter<DriverProfileState> emit,
  ) async {
    final targetId = event.driverId.trim().isNotEmpty
        ? event.driverId.trim()
        : (state.profile?.id ?? '');

    final previous = state.profile;
    final formattedBase64 = event.base64Data.startsWith('data:image/')
        ? event.base64Data
        : 'data:image/jpeg;base64,${event.base64Data}';

    if (previous != null) {
      emit(state.copyWith(
        profile: previous.copyWith(profileImage: formattedBase64),
        isUploadingImage: true,
        clearMessages: true,
      ));
    } else {
      emit(state.copyWith(isUploadingImage: true, clearMessages: true));
    }

    try {
      final updated = await _repository.uploadProfileImage(
        base64Data: formattedBase64,
        fileName: event.fileName,
        id: targetId,
      );
      emit(state.copyWith(
        profile: updated,
        isUploadingImage: false,
        successMessage: 'Profile photo updated successfully!',
      ));
    } catch (e) {
      emit(state.copyWith(
        profile: previous,
        isUploadingImage: false,
        errorMessage: _err(e),
      ));
    }
  }

  /// 4. POST /api/v1/delivery-personnel/me/address-proof
  Future<void> _onUploadAddressProof(
    UploadDriverAddressProofEvent event,
    Emitter<DriverProfileState> emit,
  ) async {
    final targetId = event.driverId.trim().isNotEmpty
        ? event.driverId.trim()
        : (state.profile?.id ?? '');

    final previous = state.profile;
    final formattedBase64 = (event.base64Data.startsWith('data:image/') ||
            event.base64Data.startsWith('http://') ||
            event.base64Data.startsWith('https://'))
        ? event.base64Data
        : 'data:image/jpeg;base64,${event.base64Data}';

    if (previous != null) {
      emit(state.copyWith(
        profile: previous.copyWith(addressProof: formattedBase64),
        isUploadingAddressProof: true,
        clearMessages: true,
      ));
    } else {
      emit(state.copyWith(isUploadingAddressProof: true, clearMessages: true));
    }

    try {
      final updated = await _repository.uploadAddressProof(
        base64Data: formattedBase64,
        fileName: event.fileName,
        isEdit: event.isEdit,
        id: targetId,
      );
      emit(state.copyWith(
        profile: updated,
        isUploadingAddressProof: false,
        successMessage: event.isEdit
            ? 'Address proof (KYC) updated successfully!'
            : 'Address proof (KYC) uploaded successfully!',
      ));
    } catch (e) {
      emit(state.copyWith(
        profile: previous,
        isUploadingAddressProof: false,
        errorMessage: _err(e),
      ));
    }
  }

  /// 5. DELETE /api/v1/delivery-personnel/me/address-proof
  Future<void> _onDeleteAddressProof(
    DeleteDriverAddressProofEvent event,
    Emitter<DriverProfileState> emit,
  ) async {
    final targetId = event.driverId.trim().isNotEmpty
        ? event.driverId.trim()
        : (state.profile?.id ?? '');
    final previous = state.profile;

    emit(state.copyWith(isUploadingAddressProof: true, clearMessages: true));
    try {
      final updated = await _repository.deleteAddressProof(id: targetId);
      emit(state.copyWith(
        profile: updated.copyWith(addressProof: ''),
        isUploadingAddressProof: false,
        successMessage: 'Address proof deleted successfully!',
      ));
    } catch (e) {
      emit(state.copyWith(
        profile: previous,
        isUploadingAddressProof: false,
        errorMessage: _err(e),
      ));
    }
  }

  Future<void> _onRemoveProfileImage(
    RemoveDriverProfileImageEvent event,
    Emitter<DriverProfileState> emit,
  ) async {
    final targetId = event.driverId.trim().isNotEmpty
        ? event.driverId.trim()
        : (state.profile?.id ?? '');
    final previous = state.profile;

    if (previous != null) {
      emit(state.copyWith(
        profile: previous.copyWith(profileImage: ''),
        isUploadingImage: true,
        clearMessages: true,
      ));
    }

    try {
      final updated = await _repository.removeProfileImage(id: targetId);
      emit(state.copyWith(
        profile: previous?.copyWith(profileImage: '') ?? updated,
        isUploadingImage: false,
        successMessage: 'Profile photo reset to default!',
      ));
    } catch (_) {
      emit(state.copyWith(
        profile: previous?.copyWith(profileImage: ''),
        isUploadingImage: false,
      ));
    }
  }

  /// GET /api/v1/delivery-personnel/me/availability
  Future<void> _onLoadAvailability(
    LoadDriverAvailabilityEvent event,
    Emitter<DriverProfileState> emit,
  ) async {
    final targetId = event.driverId.trim().isNotEmpty
        ? event.driverId.trim()
        : (state.profile?.id ?? '');
    try {
      final updated = await _repository.getAvailability(targetId);
      final current = state.profile;
      final merged = current != null
          ? current.copyWith(
              isAvailable: updated.isAvailable,
              activeOrderCount: updated.activeOrderCount,
            )
          : updated;
      emit(state.copyWith(profile: merged));
    } catch (_) {}
  }

  /// PATCH /api/v1/delivery-personnel/me/availability
  Future<void> _onToggleAvailability(
    ToggleDriverAvailabilityEvent event,
    Emitter<DriverProfileState> emit,
  ) async {
    final targetId = event.driverId.trim().isNotEmpty
        ? event.driverId.trim()
        : (state.profile?.id ?? '');

    final previous = state.profile;
    if (previous != null) {
      emit(state.copyWith(
        profile: previous.copyWith(isAvailable: event.isAvailable),
        isTogglingAvailability: true,
        clearMessages: true,
      ));
    } else {
      emit(state.copyWith(isTogglingAvailability: true, clearMessages: true));
    }

    try {
      final updated = await _repository.updateAvailability(
        id: targetId,
        isAvailable: event.isAvailable,
      );
      final merged = previous != null
          ? previous.copyWith(
              isAvailable: updated.isAvailable,
              status: updated.status.isNotEmpty ? updated.status : previous.status,
            )
          : updated;
      emit(state.copyWith(
        profile: merged,
        isTogglingAvailability: false,
        successMessage: merged.isAvailable
            ? 'You are now ON DUTY and ready for deliveries'
            : 'You are now OFF DUTY',
      ));
    } catch (e) {
      emit(state.copyWith(
        profile: previous,
        isTogglingAvailability: false,
        errorMessage: _err(e),
      ));
    }
  }

  void _onReset(
    ResetDriverProfileEvent event,
    Emitter<DriverProfileState> emit,
  ) {
    emit(const DriverProfileState());
  }
}
