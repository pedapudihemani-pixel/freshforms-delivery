import 'package:equatable/equatable.dart';

abstract class AuthEvent extends Equatable {
  const AuthEvent();
  @override
  List<Object?> get props => [];
}

class CheckAuthStatusEvent extends AuthEvent {}

/// POST /api/v1/auth/login
class LoginWithCredentialsEvent extends AuthEvent {
  final String identifier;
  final String password;

  const LoginWithCredentialsEvent({
    required this.identifier,
    required this.password,
  });

  @override
  List<Object?> get props => [identifier, password];
}

/// POST /api/v1/auth/register
class RegisterDriverEvent extends AuthEvent {
  final String firstName;
  final String lastName;
  final String email;
  final String phone;
  final String password;

  const RegisterDriverEvent({
    required this.firstName,
    required this.lastName,
    required this.email,
    required this.phone,
    required this.password,
  });

  @override
  List<Object?> get props => [firstName, lastName, email, phone, password];
}

/// POST /api/v1/auth/refresh-token & POST /api/v1/auth/refresh
class RefreshAuthTokensEvent extends AuthEvent {
  final bool useShortEndpoint;
  const RefreshAuthTokensEvent({this.useShortEndpoint = false});

  @override
  List<Object?> get props => [useShortEndpoint];
}

/// POST /api/v1/auth/logout
class LogoutEvent extends AuthEvent {}

/// POST /api/v1/auth/forgot-password
class ForgotPasswordEvent extends AuthEvent {
  final String identifier;
  const ForgotPasswordEvent(this.identifier);
  @override
  List<Object?> get props => [identifier];
}

/// POST /api/v1/auth/reset-password
class ResetPasswordEvent extends AuthEvent {
  final String token;
  final String newPassword;

  const ResetPasswordEvent({
    required this.token,
    required this.newPassword,
  });

  @override
  List<Object?> get props => [token, newPassword];
}

/// PATCH /api/v1/auth/change-password
class ChangePasswordEvent extends AuthEvent {
  final String currentPassword;
  final String newPassword;

  const ChangePasswordEvent({
    required this.currentPassword,
    required this.newPassword,
  });

  @override
  List<Object?> get props => [currentPassword, newPassword];
}

/// GET /api/v1/auth/profile
class LoadProfileEvent extends AuthEvent {}

/// Syncs updated driver info back to AuthBloc's UserModel
class SyncUserFromDriverProfileEvent extends AuthEvent {
  final String firstName;
  final String lastName;
  final String email;
  final String phone;
  final String deliveryPersonnelId;

  const SyncUserFromDriverProfileEvent({
    required this.firstName,
    required this.lastName,
    required this.email,
    required this.phone,
    this.deliveryPersonnelId = '',
  });

  @override
  List<Object?> get props =>
      [firstName, lastName, email, phone, deliveryPersonnelId];
}

class SessionExpiredEvent extends AuthEvent {}
