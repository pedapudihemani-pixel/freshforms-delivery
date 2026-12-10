import 'package:equatable/equatable.dart';

abstract class NotificationEvent extends Equatable {
  const NotificationEvent();
  @override
  List<Object?> get props => [];
}

class LoadNotificationsEvent extends NotificationEvent {}

class LoadMoreNotificationsEvent extends NotificationEvent {}

class RefreshUnreadCountEvent extends NotificationEvent {}

class MarkNotificationReadEvent extends NotificationEvent {
  final String id;
  const MarkNotificationReadEvent(this.id);
  @override
  List<Object?> get props => [id];
}

class MarkAllNotificationsReadEvent extends NotificationEvent {}

class DeleteNotificationEvent extends NotificationEvent {
  final String id;
  const DeleteNotificationEvent(this.id);
  @override
  List<Object?> get props => [id];
}

class StartNotificationsEvent extends NotificationEvent {}

class ResetNotificationsEvent extends NotificationEvent {}
