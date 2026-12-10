import 'package:equatable/equatable.dart';
import '../../data/models/user_model.dart';

abstract class AuthState extends Equatable {
  const AuthState();
  @override
  List<Object?> get props => [];
}

class AuthInitial extends AuthState {}

class AuthLoading extends AuthState {}

class AuthenticatedState extends AuthState {
  final UserModel user;
  const AuthenticatedState(this.user);
  @override
  List<Object?> get props => [user];
}

class UnauthenticatedState extends AuthState {}

class AuthErrorState extends AuthState {
  final String message;
  const AuthErrorState(this.message);
  @override
  List<Object?> get props => [message];
}

class RegistrationSuccessState extends UnauthenticatedState {
  final String message;
  RegistrationSuccessState(this.message);
  @override
  List<Object?> get props => [message];
}

class PasswordResetRequestedState extends UnauthenticatedState {
  final String message;
  final String? resetToken;
  PasswordResetRequestedState(this.message, {this.resetToken});
  @override
  List<Object?> get props => [message, resetToken];
}

class PasswordResetSuccessState extends UnauthenticatedState {
  final String message;
  PasswordResetSuccessState(this.message);
  @override
  List<Object?> get props => [message];
}

class SessionExpiredState extends UnauthenticatedState {
  final String message;
  SessionExpiredState(
      [this.message = 'Your session has expired. Please sign in again.']);
  @override
  List<Object?> get props => [message];
}

enum PasswordChangeStatus { loading, success, failure }

class PasswordChangeState extends AuthenticatedState {
  final PasswordChangeStatus status;
  final String message;

  const PasswordChangeState(
    super.user, {
    required this.status,
    this.message = '',
  });

  bool get isLoading => status == PasswordChangeStatus.loading;

  @override
  List<Object?> get props => [user, status, message];
}
