import 'package:equatable/equatable.dart';

abstract class OrderDetailEvent extends Equatable {
  const OrderDetailEvent();
  @override
  List<Object?> get props => [];
}

/// Calls:
/// - `GET /api/v1/orders/{id}`
/// - `GET /api/v1/orders/{id}/items`
/// - `GET /api/v1/orders/{id}/tracking`
/// - `GET /api/v1/orders/{id}/status-history`
class LoadOrderDetailsEvent extends OrderDetailEvent {
  final String orderId;
  final bool silent;

  const LoadOrderDetailsEvent(this.orderId, {this.silent = false});

  @override
  List<Object?> get props => [orderId, silent];
}

/// Refreshes tracking and status history for an order
class RefreshOrderTrackingEvent extends OrderDetailEvent {
  final String orderId;
  const RefreshOrderTrackingEvent(this.orderId);

  @override
  List<Object?> get props => [orderId];
}

class ClearOrderDetailsEvent extends OrderDetailEvent {}
