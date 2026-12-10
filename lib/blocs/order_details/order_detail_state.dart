import 'package:equatable/equatable.dart';
import '../../data/models/order_detail_model.dart';

class OrderDetailState extends Equatable {
  final Map<String, OrderDetailModel> ordersById;
  final String? activeOrderId;
  final bool isLoading;
  final bool isRefreshingTracking;
  final String? errorMessage;

  const OrderDetailState({
    this.ordersById = const {},
    this.activeOrderId,
    this.isLoading = false,
    this.isRefreshingTracking = false,
    this.errorMessage,
  });

  OrderDetailModel? get currentOrder =>
      activeOrderId != null ? ordersById[activeOrderId!] : null;

  OrderDetailModel? orderFor(String id) => ordersById[id];

  OrderDetailState copyWith({
    Map<String, OrderDetailModel>? ordersById,
    String? activeOrderId,
    bool? isLoading,
    bool? isRefreshingTracking,
    String? errorMessage,
    bool clearError = false,
  }) {
    return OrderDetailState(
      ordersById: ordersById ?? this.ordersById,
      activeOrderId: activeOrderId ?? this.activeOrderId,
      isLoading: isLoading ?? this.isLoading,
      isRefreshingTracking: isRefreshingTracking ?? this.isRefreshingTracking,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }

  @override
  List<Object?> get props => [
        ordersById,
        activeOrderId,
        isLoading,
        isRefreshingTracking,
        errorMessage,
      ];
}
