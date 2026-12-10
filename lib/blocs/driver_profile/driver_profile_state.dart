import 'package:equatable/equatable.dart';
import '../../data/models/delivery_personnel_model.dart';

class DriverProfileState extends Equatable {
  final DeliveryPersonnelModel? profile;
  final bool isLoading;
  final bool isSaving;
  final bool isUploadingImage;
  final bool isUploadingAddressProof;
  final bool isTogglingAvailability;
  final String? errorMessage;
  final String? successMessage;

  const DriverProfileState({
    this.profile,
    this.isLoading = false,
    this.isSaving = false,
    this.isUploadingImage = false,
    this.isUploadingAddressProof = false,
    this.isTogglingAvailability = false,
    this.errorMessage,
    this.successMessage,
  });

  bool get isAvailable => profile?.isAvailable ?? true;

  DriverProfileState copyWith({
    DeliveryPersonnelModel? profile,
    bool? isLoading,
    bool? isSaving,
    bool? isUploadingImage,
    bool? isUploadingAddressProof,
    bool? isTogglingAvailability,
    String? errorMessage,
    String? successMessage,
    bool clearMessages = false,
  }) {
    return DriverProfileState(
      profile: profile ?? this.profile,
      isLoading: isLoading ?? this.isLoading,
      isSaving: isSaving ?? this.isSaving,
      isUploadingImage: isUploadingImage ?? this.isUploadingImage,
      isUploadingAddressProof:
          isUploadingAddressProof ?? this.isUploadingAddressProof,
      isTogglingAvailability:
          isTogglingAvailability ?? this.isTogglingAvailability,
      errorMessage: clearMessages ? null : (errorMessage ?? this.errorMessage),
      successMessage:
          clearMessages ? null : (successMessage ?? this.successMessage),
    );
  }

  @override
  List<Object?> get props => [
        profile,
        isLoading,
        isSaving,
        isUploadingImage,
        isUploadingAddressProof,
        isTogglingAvailability,
        errorMessage,
        successMessage,
      ];
}
