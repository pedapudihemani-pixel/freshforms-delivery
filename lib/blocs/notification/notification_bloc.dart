import 'dart:async';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../core/network/api_exception.dart';
import '../../core/network/token_storage.dart';
import '../../data/repositories/notification_repository.dart';
import 'notification_event.dart';
import 'notification_state.dart';

class NotificationBloc extends Bloc<NotificationEvent, NotificationState> {
  NotificationBloc({NotificationRepository? repository})
      : _repository = repository ?? NotificationRepository(),
        super(const NotificationState()) {
    on<StartNotificationsEvent>(_onStart);
    on<LoadNotificationsEvent>(_onLoad);
    on<LoadMoreNotificationsEvent>(_onLoadMore);
    on<RefreshUnreadCountEvent>(_onRefreshUnread);
    on<MarkNotificationReadEvent>(_onMarkRead);
    on<MarkAllNotificationsReadEvent>(_onMarkAllRead);
    on<DeleteNotificationEvent>(_onDelete);
    on<ResetNotificationsEvent>(_onReset);
  }

  final NotificationRepository _repository;
  Timer? _poll;

  static const _pageSize = 20;
  static const _pollInterval = Duration(seconds: 6);

  String _err(Object e) => e is ApiException
      ? e.message
      : 'Unable to load notifications. Please try again.';

  Future<bool> _loggedIn() async {
    final t = await TokenStorage.instance.readTokens();
    return t != null && t.isValid;
  }

  void _onStart(
      StartNotificationsEvent event, Emitter<NotificationState> emit) {
    _poll?.cancel();
    add(LoadNotificationsEvent());
    _poll = Timer.periodic(_pollInterval, (_) {
      if (!isClosed) add(RefreshUnreadCountEvent());
    });
  }

  /// GET /api/v1/notifications
  Future<void> _onLoad(
      LoadNotificationsEvent event, Emitter<NotificationState> emit) async {
    if (!await _loggedIn()) {
      emit(const NotificationState(hasLoaded: true));
      return;
    }
    emit(state.copyWith(isLoading: true, clearError: true));
    try {
      final pageFuture =
          _repository.getNotifications(page: 1, limit: _pageSize);
      final countFuture = _repository.getUnreadCount();
      final pageResult = await pageFuture;
      final unread = await countFuture;
      emit(state.copyWith(
        notifications: List.of(pageResult.items),
        unreadCount: unread,
        page: 1,
        hasMore: pageResult.hasMore,
        hasLoaded: true,
        isLoading: false,
      ));
    } catch (e) {
      emit(state.copyWith(
          isLoading: false, hasLoaded: true, errorMessage: _err(e)));
    }
  }

  Future<void> _onLoadMore(
      LoadMoreNotificationsEvent event, Emitter<NotificationState> emit) async {
    if (!state.hasMore || state.isLoadingMore || state.isLoading) return;
    emit(state.copyWith(isLoadingMore: true, clearError: true));
    try {
      final next = state.page + 1;
      final result =
          await _repository.getNotifications(page: next, limit: _pageSize);
      final existing = {for (final n in state.notifications) n.id};
      emit(state.copyWith(
        notifications: [
          ...state.notifications,
          ...result.items.where((n) => !existing.contains(n.id)),
        ],
        page: next,
        hasMore: result.hasMore,
        isLoadingMore: false,
      ));
    } catch (e) {
      emit(state.copyWith(isLoadingMore: false, errorMessage: _err(e)));
    }
  }

  Future<void> _onRefreshUnread(
      RefreshUnreadCountEvent event, Emitter<NotificationState> emit) async {
    if (!await _loggedIn()) return;
    try {
      final count = await _repository.getUnreadCount();
      if (count != state.unreadCount) {
        final increased = count > state.unreadCount;
        emit(state.copyWith(unreadCount: count));
        if (increased || state.hasLoaded) add(LoadNotificationsEvent());
      }
    } catch (_) {}
  }

  /// PATCH /api/v1/notifications/{id}/read
  Future<void> _onMarkRead(
      MarkNotificationReadEvent event, Emitter<NotificationState> emit) async {
    final index = state.notifications.indexWhere((n) => n.id == event.id);
    if (index < 0 || state.notifications[index].isRead) return;

    final before = state;
    final updated = List.of(state.notifications)
      ..[index] = state.notifications[index].copyWith(isRead: true);
    emit(state.copyWith(
      notifications: updated,
      unreadCount: (state.unreadCount - 1).clamp(0, 1 << 30),
      clearError: true,
    ));

    try {
      await _repository.markAsRead(event.id);
    } catch (e) {
      emit(before.copyWith(errorMessage: _err(e)));
    }
  }

  /// PATCH /api/v1/notifications/read-all
  Future<void> _onMarkAllRead(MarkAllNotificationsReadEvent event,
      Emitter<NotificationState> emit) async {
    if (state.unreadCount == 0 &&
        state.notifications.every((n) => n.isRead)) {
      return;
    }
    final before = state;
    emit(state.copyWith(
      notifications:
          state.notifications.map((n) => n.copyWith(isRead: true)).toList(),
      unreadCount: 0,
      clearError: true,
    ));
    try {
      await _repository.markAllAsRead();
    } catch (e) {
      emit(before.copyWith(errorMessage: _err(e)));
    }
  }

  /// DELETE /api/v1/notifications/{id}
  Future<void> _onDelete(
      DeleteNotificationEvent event, Emitter<NotificationState> emit) async {
    final index = state.notifications.indexWhere((n) => n.id == event.id);
    if (index < 0) return;

    final before = state;
    final removed = state.notifications[index];
    final updated = List.of(state.notifications)..removeAt(index);
    emit(state.copyWith(
      notifications: updated,
      unreadCount: removed.isRead
          ? state.unreadCount
          : (state.unreadCount - 1).clamp(0, 1 << 30),
      clearError: true,
    ));

    try {
      await _repository.deleteNotification(event.id);
    } catch (e) {
      emit(before.copyWith(errorMessage: _err(e)));
    }
  }

  void _onReset(
      ResetNotificationsEvent event, Emitter<NotificationState> emit) {
    _poll?.cancel();
    _poll = null;
    emit(const NotificationState());
  }

  @override
  Future<void> close() {
    _poll?.cancel();
    return super.close();
  }
}
