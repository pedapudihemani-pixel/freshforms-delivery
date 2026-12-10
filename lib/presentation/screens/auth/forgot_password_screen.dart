import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../blocs/auth/auth_bloc.dart';
import '../../../blocs/auth/auth_event.dart';
import '../../../blocs/auth/auth_state.dart';
import '../../../core/constants/app_assets.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/utils/app_ui.dart';
import '../../../core/utils/page_transitions.dart';

/// Handles both:
/// - `POST /api/v1/auth/forgot-password`
/// - `POST /api/v1/auth/reset-password`
class ForgotPasswordScreen extends StatefulWidget {
  final String initialIdentifier;
  final String initialToken;

  const ForgotPasswordScreen({
    super.key,
    this.initialIdentifier = '',
    this.initialToken = '',
  });

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  late final TextEditingController _identifierCtrl;
  late final TextEditingController _tokenCtrl;
  final _newPasswordCtrl = TextEditingController();
  final _confirmPasswordCtrl = TextEditingController();

  bool _isResetStep = false;
  bool _obscureNew = true;
  bool _obscureConfirm = true;

  @override
  void initState() {
    super.initState();
    _identifierCtrl = TextEditingController(text: widget.initialIdentifier);
    _tokenCtrl = TextEditingController(text: widget.initialToken);
    if (widget.initialToken.isNotEmpty) {
      _isResetStep = true;
    }
  }

  @override
  void dispose() {
    _identifierCtrl.dispose();
    _tokenCtrl.dispose();
    _newPasswordCtrl.dispose();
    _confirmPasswordCtrl.dispose();
    super.dispose();
  }

  void _onRequestReset() {
    final identifier = _identifierCtrl.text.trim();
    if (identifier.isEmpty) {
      AppSnackBar.error(context, 'Please enter your email or phone number');
      return;
    }
    FocusScope.of(context).unfocus();
    context.read<AuthBloc>().add(ForgotPasswordEvent(identifier));
  }

  void _onResetPassword() {
    final token = _tokenCtrl.text.trim();
    final newPassword = _newPasswordCtrl.text;
    final confirmPassword = _confirmPasswordCtrl.text;

    if (token.isEmpty) {
      AppSnackBar.error(context, 'Please enter the password reset token');
      return;
    }
    if (newPassword.length < 8) {
      AppSnackBar.error(
          context, 'New password must be at least 8 characters long');
      return;
    }
    if (newPassword != confirmPassword) {
      AppSnackBar.error(context, 'Passwords do not match');
      return;
    }

    FocusScope.of(context).unfocus();
    context.read<AuthBloc>().add(
          ResetPasswordEvent(
            token: token,
            newPassword: newPassword,
          ),
        );
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<AuthBloc, AuthState>(
      listener: (context, state) {
        if (state is PasswordResetRequestedState) {
          if (state.resetToken != null && state.resetToken!.isNotEmpty) {
            _tokenCtrl.text = state.resetToken!;
          }
          setState(() => _isResetStep = true);
        } else if (state is PasswordResetSuccessState) {
          AppNavigator.safePop(context);
        }
      },
      // ignore: deprecated_member_use
      child: WillPopScope(
        onWillPop: () async {
          if (_isResetStep) {
            setState(() => _isResetStep = false);
            return false;
          }
          return true;
        },
        child: Scaffold(
          backgroundColor: Colors.white,
          appBar: AppBar(
            backgroundColor: Colors.white,
            elevation: 0,
            leading: IconButton(
              icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
              onPressed: () {
                if (_isResetStep) {
                  setState(() => _isResetStep = false);
                } else {
                  AppNavigator.safePop(context);
                }
              },
            ),
            title: Text(
              _isResetStep ? 'Reset Password' : 'Forgot Password',
              style: AppTextStyles.heading2.copyWith(fontSize: 18),
            ),
          ),
          body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Image.asset(
                    AppAssets.logo,
                    width: 110,
                    height: 110,
                    fit: BoxFit.contain,
                  ),
                ),
                const SizedBox(height: 18),
                Center(
                  child: Text(
                    _isResetStep
                        ? 'Set a New Password'
                        : 'Forgot your password?',
                    style: AppTextStyles.heading1.copyWith(fontSize: 22),
                  ),
                ),
                const SizedBox(height: 6),
                Center(
                  child: Text(
                    _isResetStep
                        ? 'Verify your reset token and enter a new password.'
                        : 'Enter your registered email or phone number to receive a password reset token.',
                    textAlign: TextAlign.center,
                    style: AppTextStyles.bodySmall.copyWith(fontSize: 13),
                  ),
                ),
                const SizedBox(height: 26),
                if (!_isResetStep) ...[
                  Text(
                    'Email or Phone Number',
                    style: AppTextStyles.bodySmall.copyWith(
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 6),
                  TextField(
                    controller: _identifierCtrl,
                    decoration: const InputDecoration(
                      hintText: 'Enter your email or phone number',
                      prefixIcon: Icon(Icons.person_outline_rounded,
                          color: AppColors.primary),
                    ),
                    onSubmitted: (_) => _onRequestReset(),
                  ),
                  const SizedBox(height: 24),
                  BlocBuilder<AuthBloc, AuthState>(
                    builder: (context, state) {
                      final isLoading = state is AuthLoading;
                      return SizedBox(
                        width: double.infinity,
                        height: 52,
                        child: ElevatedButton(
                          onPressed: isLoading ? null : _onRequestReset,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.primary,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(4),
                            ),
                          ),
                          child: isLoading
                              ? const SizedBox(
                                  width: 22,
                                  height: 22,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2.2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Text(
                                  'Send Reset Token',
                                  style: TextStyle(
                                    fontSize: 15.5,
                                    fontWeight: FontWeight.w800,
                                    color: Colors.white,
                                  ),
                                ),
                        ),
                      );
                    },
                  ),
                ] else ...[
                  Text(
                    'Reset Token',
                    style: AppTextStyles.bodySmall.copyWith(
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 6),
                  TextField(
                    controller: _tokenCtrl,
                    decoration: const InputDecoration(
                      hintText: 'Paste reset token',
                      prefixIcon:
                          Icon(Icons.vpn_key_outlined, color: AppColors.primary),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'New Password',
                    style: AppTextStyles.bodySmall.copyWith(
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 6),
                  TextField(
                    controller: _newPasswordCtrl,
                    obscureText: _obscureNew,
                    decoration: InputDecoration(
                      hintText: 'Enter new password (min 8 chars)',
                      prefixIcon: const Icon(Icons.lock_outline_rounded,
                          color: AppColors.primary),
                      suffixIcon: IconButton(
                        icon: Icon(
                          _obscureNew
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                          size: 20,
                        ),
                        onPressed: () =>
                            setState(() => _obscureNew = !_obscureNew),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Confirm New Password',
                    style: AppTextStyles.bodySmall.copyWith(
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 6),
                  TextField(
                    controller: _confirmPasswordCtrl,
                    obscureText: _obscureConfirm,
                    decoration: InputDecoration(
                      hintText: 'Re-enter new password',
                      prefixIcon: const Icon(Icons.lock_reset_rounded,
                          color: AppColors.primary),
                      suffixIcon: IconButton(
                        icon: Icon(
                          _obscureConfirm
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                          size: 20,
                        ),
                        onPressed: () =>
                            setState(() => _obscureConfirm = !_obscureConfirm),
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                  BlocBuilder<AuthBloc, AuthState>(
                    builder: (context, state) {
                      final isLoading = state is AuthLoading;
                      return SizedBox(
                        width: double.infinity,
                        height: 52,
                        child: ElevatedButton(
                          onPressed: isLoading ? null : _onResetPassword,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.primary,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(4),
                            ),
                          ),
                          child: isLoading
                              ? const SizedBox(
                                  width: 22,
                                  height: 22,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2.2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Text(
                                  'Reset Password',
                                  style: TextStyle(
                                    fontSize: 15.5,
                                    fontWeight: FontWeight.w800,
                                    color: Colors.white,
                                  ),
                                ),
                        ),
                      );
                    },
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    ),
  );
  }
}
