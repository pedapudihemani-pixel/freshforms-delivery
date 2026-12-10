import 'package:flutter_bloc/flutter_bloc.dart';
import '../../core/network/api_exception.dart';
import '../../data/models/order_detail_model.dart';
import '../../data/repositories/order_repository.dart';
import 'order_detail_event.dart';
import 'order_detail_state.dart';

class OrderDetailBloc extends Bloc<OrderDetailEvent, OrderDetailState> {
  final OrderRepository _repository;

  OrderDetailBloc({OrderRepository? repository})
      : _repository = repository ?? OrderRepository(),
        super(const OrderDetailState()) {
    on<LoadOrderDetailsEvent>(_onLoadOrderDetails);
    on<RefreshOrderTrackingEvent>(_onRefreshTracking);
    on<ClearOrderDetailsEvent>(_onClear);
  }

  String _err(Object e) => e is ApiException
      ? e.message
      : 'Unable to load order details. Please try again.';

  /// Fetches `GET /orders/{id}`, `/items`, `/tracking`, and `/status-history`.
  Future<void> _onLoadOrderDetails(
    LoadOrderDetailsEvent event,
    Emitter<OrderDetailState> emit,
  ) async {
    if (event.orderId.trim().isEmpty) return;

    if (!event.silent) {
      emit(state.copyWith(
        activeOrderId: event.orderId,
        isLoading: true,
        clearError: true,
      ));
    }

    try {
      final detail = await _repository.getFullOrderDetails(event.orderId);
      final updatedMap = Map<String, OrderDetailModel>.from(state.ordersById)
        ..[event.orderId] = detail
        ..[detail.id] = detail;
      emit(state.copyWith(
        ordersById: updatedMap,
        activeOrderId: event.orderId,
        isLoading: false,
        clearError: true,
      ));
    } catch (e) {
      emit(state.copyWith(
        isLoading: false,
        errorMessage: event.silent ? null : _err(e),
      ));
    }
  }

  /// Refreshes `GET /orders/{id}/tracking` and `GET /orders/{id}/status-history`.
  Future<void> _onRefreshTracking(
    RefreshOrderTrackingEvent event,
    Emitter<OrderDetailState> emit,
  ) async {
    final existing = state.orderFor(event.orderId);
    if (existing == null) {
      add(LoadOrderDetailsEvent(event.orderId, silent: true));
      return;
    }

    emit(state.copyWith(isRefreshingTracking: true, clearError: true));
    try {
      final trackingFuture = _repository.getOrderTracking(event.orderId);
      final historyFuture = _repository.getOrderStatusHistory(event.orderId);
      final tracking = await trackingFuture;
      final history = await historyFuture;

      final updated = existing.copyWith(
        tracking: tracking,
        statusHistory: history.isNotEmpty ? history : existing.statusHistory,
        status: tracking.orderStatus.isNotEmpty
            ? tracking.orderStatus
            : existing.status,
      );
      final updatedMap = Map<String, OrderDetailModel>.from(state.ordersById)
        ..[event.orderId] = updated
        ..[updated.id] = updated;
      emit(state.copyWith(
        ordersById: updatedMap,
        isRefreshingTracking: false,
      ));
    } catch (_) {
      emit(state.copyWith(isRefreshingTracking: false));
    }
  }

  void _onClear(ClearOrderDetailsEvent event, Emitter<OrderDetailState> emit) {
    emit(const OrderDetailState());
  }
}
