import 'package:flutter_bloc/flutter_bloc.dart';
import '../../core/network/api_client.dart';
import '../../core/network/api_exception.dart';
import '../../data/models/user_model.dart';
import '../../data/repositories/auth_repository.dart';
import 'auth_event.dart';
import 'auth_state.dart';

class AuthBloc extends Bloc<AuthEvent, AuthState> {
  UserModel? _currentUser;
  final AuthRepository _repository;

  AuthBloc({AuthRepository? repository})
      : _repository = repository ?? AuthRepository(),
        super(AuthInitial()) {
    on<CheckAuthStatusEvent>(_onCheckAuthStatus);
    on<LoginWithCredentialsEvent>(_onLoginWithCredentials);
    on<RegisterDriverEvent>(_onRegisterDriver);
    on<RefreshAuthTokensEvent>(_onRefreshTokens);
    on<LogoutEvent>(_onLogout);
    on<ForgotPasswordEvent>(_onForgotPassword);
    on<ResetPasswordEvent>(_onResetPassword);
    on<ChangePasswordEvent>(_onChangePassword);
    on<LoadProfileEvent>(_onLoadProfile);
    on<SyncUserFromDriverProfileEvent>(_onSyncUser);
    on<SessionExpiredEvent>(_onSessionExpired);

    ApiClient.instance.onSessionExpired = () {
      if (!isClosed) add(SessionExpiredEvent());
    };
  }

  String _errorMessage(Object e) => e is ApiException
      ? e.message
      : 'Something went wrong. Please try again.';

  Future<void> _onCheckAuthStatus(
      CheckAuthStatusEvent event, Emitter<AuthState> emit) async {
    if (_currentUser != null) {
      emit(AuthenticatedState(_currentUser!));
      return;
    }

    if (!await _repository.hasSession()) {
      emit(UnauthenticatedState());
      return;
    }

    final cached = await _repository.cachedUser();
    if (cached != null) {
      _currentUser = cached;
      emit(AuthenticatedState(cached));
    } else {
      emit(AuthLoading());
    }

    try {
      _currentUser = await _repository.getProfile();
      emit(AuthenticatedState(_currentUser!));
    } on ApiException catch (e) {
      if (e.isUnauthorized) {
        _currentUser = null;
        await _repository.clearSession();
        emit(UnauthenticatedState());
      } else if (_currentUser == null) {
        emit(UnauthenticatedState());
      }
    }
  }

  /// POST /api/v1/auth/login
  Future<void> _onLoginWithCredentials(
      LoginWithCredentialsEvent event, Emitter<AuthState> emit) async {
    emit(AuthLoading());
    try {
      final session = await _repository.login(
        identifier: event.identifier,
        password: event.password,
      );
      _currentUser = session.user;
      emit(AuthenticatedState(_currentUser!));
    } catch (e) {
      emit(AuthErrorState(_errorMessage(e)));
    }
  }

  /// POST /api/v1/auth/register
  Future<void> _onRegisterDriver(
      RegisterDriverEvent event, Emitter<AuthState> emit) async {
    emit(AuthLoading());
    try {
      final session = await _repository.register(
        firstName: event.firstName,
        lastName: event.lastName,
        email: event.email,
        phone: event.phone,
        password: event.password,
      );
      if (session.isLoggedIn) {
        _currentUser = session.user;
        emit(AuthenticatedState(_currentUser!));
      } else {
        emit(RegistrationSuccessState(session.message.isNotEmpty
            ? session.message
            : 'Driver account created successfully. Please sign in.'));
      }
    } catch (e) {
      emit(AuthErrorState(_errorMessage(e)));
    }
  }

  /// POST /api/v1/auth/refresh-token & POST /api/v1/auth/refresh
  Future<void> _onRefreshTokens(
      RefreshAuthTokensEvent event, Emitter<AuthState> emit) async {
    try {
      await _repository.refreshAccessToken(
          useShortEndpoint: event.useShortEndpoint);
      if (_currentUser != null) {
        _currentUser = await _repository.getProfile();
        emit(AuthenticatedState(_currentUser!));
      }
    } catch (_) {}
  }

  /// POST /api/v1/auth/logout
  Future<void> _onLogout(LogoutEvent event, Emitter<AuthState> emit) async {
    _currentUser = null;
    emit(UnauthenticatedState());
    await _repository.logout();
  }

  /// POST /api/v1/auth/forgot-password
  Future<void> _onForgotPassword(
      ForgotPasswordEvent event, Emitter<AuthState> emit) async {
    emit(AuthLoading());
    try {
      final res =
          await _repository.forgotPassword(identifier: event.identifier);
      emit(PasswordResetRequestedState(res.message,
          resetToken: res.resetToken));
    } catch (e) {
      emit(AuthErrorState(_errorMessage(e)));
    }
  }

  /// POST /api/v1/auth/reset-password
  Future<void> _onResetPassword(
      ResetPasswordEvent event, Emitter<AuthState> emit) async {
    emit(AuthLoading());
    try {
      final msg = await _repository.resetPassword(
        token: event.token,
        newPassword: event.newPassword,
      );
      emit(PasswordResetSuccessState(msg));
    } catch (e) {
      emit(AuthErrorState(_errorMessage(e)));
    }
  }

  /// PATCH /api/v1/auth/change-password
  Future<void> _onChangePassword(
      ChangePasswordEvent event, Emitter<AuthState> emit) async {
    final user = _currentUser;
    if (user == null) {
      emit(const AuthErrorState('Please sign in to change your password.'));
      return;
    }
    emit(PasswordChangeState(user, status: PasswordChangeStatus.loading));
    try {
      final msg = await _repository.changePassword(
        currentPassword: event.currentPassword,
        newPassword: event.newPassword,
      );
      emit(PasswordChangeState(user,
          status: PasswordChangeStatus.success, message: msg));
    } catch (e) {
      if (_currentUser == null) return;
      emit(PasswordChangeState(user,
          status: PasswordChangeStatus.failure, message: _errorMessage(e)));
    }
  }

  /// GET /api/v1/auth/profile
  Future<void> _onLoadProfile(
      LoadProfileEvent event, Emitter<AuthState> emit) async {
    if (_currentUser == null && !await _repository.hasSession()) return;
    try {
      _currentUser = await _repository.getProfile();
      emit(AuthenticatedState(_currentUser!));
    } on ApiException catch (e) {
      if (_currentUser == null && e.isUnauthorized) {
        emit(UnauthenticatedState());
      }
    }
  }

  Future<void> _onSyncUser(
      SyncUserFromDriverProfileEvent event, Emitter<AuthState> emit) async {
    final prev = _currentUser;
    if (prev == null) return;
    final fullName = [event.firstName.trim(), event.lastName.trim()]
        .where((s) => s.isNotEmpty)
        .join(' ');
    _currentUser = prev.copyWith(
      name: fullName.isNotEmpty ? fullName : prev.name,
      firstName: event.firstName.isNotEmpty ? event.firstName : prev.firstName,
      lastName: event.lastName.isNotEmpty ? event.lastName : prev.lastName,
      email: event.email.isNotEmpty ? event.email : prev.email,
      phone: event.phone.isNotEmpty ? event.phone : prev.phone,
      deliveryPersonnelId: event.deliveryPersonnelId.isNotEmpty
          ? event.deliveryPersonnelId
          : prev.deliveryPersonnelId,
    );
    await _repository.saveLocalUser(_currentUser!);
    emit(AuthenticatedState(_currentUser!));
  }

  void _onSessionExpired(SessionExpiredEvent event, Emitter<AuthState> emit) {
    if (_currentUser == null) return;
    _currentUser = null;
    emit(SessionExpiredState());
  }
}
