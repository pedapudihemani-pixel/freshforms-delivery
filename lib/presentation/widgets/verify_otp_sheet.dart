import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../blocs/assignments/assignment_bloc.dart';
import '../../blocs/assignments/assignment_event.dart';
import '../../blocs/assignments/assignment_state.dart';
import '../../blocs/order_details/order_detail_bloc.dart';
import '../../blocs/order_details/order_detail_event.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';

/// Bottom sheet to verify customer's 4-digit delivery OTP via
/// `POST /api/v1/delivery-assignments/{id}/verify-otp`.
Future<bool?> showVerifyOtpSheet(
  BuildContext context, {
  required String assignmentId,
  required String orderNumber,
  required String customerName,
  String? orderId,
}) =>
    showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => VerifyOtpSheet(
        assignmentId: assignmentId,
        orderId: orderId,
        orderNumber: orderNumber,
        customerName: customerName,
      ),
    );

class VerifyOtpSheet extends StatefulWidget {
  final String assignmentId;
  final String? orderId;
  final String orderNumber;
  final String customerName;

  const VerifyOtpSheet({
    super.key,
    required this.assignmentId,
    this.orderId,
    required this.orderNumber,
    required this.customerName,
  });

  @override
  State<VerifyOtpSheet> createState() => _VerifyOtpSheetState();
}

class _VerifyOtpSheetState extends State<VerifyOtpSheet> {
  static const int _otpLength = 4;

  final _ctrls = List.generate(_otpLength, (_) => TextEditingController());
  final _nodes = List.generate(_otpLength, (_) => FocusNode());
  final _player = AudioPlayer();
  String? _localError;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _nodes.first.requestFocus();
    });
  }

  @override
  void dispose() {
    for (final c in _ctrls) {
      c.dispose();
    }
    for (final f in _nodes) {
      f.dispose();
    }
    _player.dispose();
    super.dispose();
  }

  String get _otp => _ctrls.map((c) => c.text.trim()).join();

  void _onDigit(int i, String val) {
    if (_localError != null) {
      setState(() => _localError = null);
    }
    if (val.length > 1) {
      final digits = val.replaceAll(RegExp(r'\D'), '');
      for (var k = 0; k < _otpLength && k < digits.length; k++) {
        _ctrls[k].text = digits[k];
      }
      if (digits.length >= _otpLength) FocusScope.of(context).unfocus();
      setState(() {});
      return;
    }
    if (val.isNotEmpty && i < _otpLength - 1) {
      _nodes[i + 1].requestFocus();
    } else if (val.isEmpty && i > 0) {
      _nodes[i - 1].requestFocus();
    }
    setState(() {});
  }

  void _submit() {
    if (_otp.length != _otpLength) {
      setState(() {
        _localError = 'Please enter the 4-digit delivery OTP from the customer.';
      });
      return;
    }
    HapticFeedback.mediumImpact();
    setState(() => _localError = null);
    context.read<AssignmentBloc>().add(
          VerifyDeliveryOtpEvent(
            assignmentId: widget.assignmentId,
            orderId: widget.orderId,
            otp: _otp,
          ),
        );
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<AssignmentBloc, AssignmentState>(
      listenWhen: (p, c) =>
          c.otpVerifiedJustNow != p.otpVerifiedJustNow ||
          (c.errorMessage != null && c.errorMessage != p.errorMessage),
      listener: (context, state) async {
        if (state.otpVerifiedJustNow) {
          if (widget.orderId != null && widget.orderId!.isNotEmpty) {
            context
                .read<OrderDetailBloc>()
                .add(LoadOrderDetailsEvent(widget.orderId!));
          }
          try {
            await _player.play(AssetSource('audio/denielcz-done-463074.mp3'));
          } catch (_) {}
          if (context.mounted) Navigator.pop(context, true);
        } else if (state.errorMessage != null) {
          setState(() => _localError = state.errorMessage);
        }
      },
      child: Container(
        padding: EdgeInsets.fromLTRB(
          22,
          14,
          22,
          MediaQuery.of(context).viewInsets.bottom + 24,
        ),
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: double.infinity,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Container(
                    width: 42,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.grey.shade300,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                  Align(
                    alignment: Alignment.centerRight,
                    child: InkWell(
                      onTap: () => Navigator.pop(context, false),
                      borderRadius: BorderRadius.circular(18),
                      child: Container(
                        width: 34,
                        height: 34,
                        decoration: const BoxDecoration(
                          color: Color(0xFFF1F5F9),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.close_rounded,
                          size: 19,
                          color: Color(0xFF475569),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Container(
              width: 60,
              height: 60,
              decoration: const BoxDecoration(
                color: AppColors.primaryLight,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.verified_user_rounded,
                color: AppColors.primary,
                size: 28,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'Verify Delivery OTP',
              style: AppTextStyles.heading2.copyWith(fontSize: 19),
            ),
            const SizedBox(height: 4),
            Text(
              widget.customerName.isNotEmpty
                  ? 'Ask ${widget.customerName} for the 4-digit OTP (${widget.orderNumber})'
                  : 'Enter the 4-digit delivery OTP for ${widget.orderNumber}',
              textAlign: TextAlign.center,
              style: AppTextStyles.bodySmall.copyWith(
                fontSize: 12.5,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 20),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: List.generate(_otpLength, (i) {
                final filled = _ctrls[i].text.isNotEmpty;
                return SizedBox(
                  width: 58,
                  height: 60,
                  child: TextField(
                    controller: _ctrls[i],
                    focusNode: _nodes[i],
                    keyboardType: TextInputType.number,
                    textAlign: TextAlign.center,
                    maxLength: _otpLength,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    style: AppTextStyles.heading1.copyWith(
                      fontSize: 22,
                      color: AppColors.primaryDark,
                    ),
                    decoration: InputDecoration(
                      counterText: '',
                      filled: true,
                      fillColor: filled
                          ? AppColors.primaryLight.withOpacity(0.5)
                          : const Color(0xFFF9FAFB),
                      contentPadding: EdgeInsets.zero,
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(4),
                        borderSide: BorderSide(
                          color: _localError != null
                              ? AppColors.error
                              : (filled ? AppColors.primary : AppColors.border),
                          width: filled ? 1.6 : 1,
                        ),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(4),
                        borderSide: const BorderSide(
                          color: AppColors.primary,
                          width: 2,
                        ),
                      ),
                    ),
                    onChanged: (v) => _onDigit(i, v),
                  ),
                );
              }),
            ),
            if (_localError != null) ...[
              const SizedBox(height: 14),
              Container(
                width: double.infinity,
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: const Color(0xFFFEF2F2),
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(color: const Color(0xFFFECACA)),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.error_outline_rounded,
                      color: AppColors.error,
                      size: 18,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _localError!,
                        style: AppTextStyles.bodySmall.copyWith(
                          color: AppColors.error,
                          fontWeight: FontWeight.w700,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 22),
            BlocBuilder<AssignmentBloc, AssignmentState>(
              builder: (context, state) => SizedBox(
                width: double.infinity,
                height: 52,
                child: ElevatedButton.icon(
                  onPressed: state.isActionInProgress ? null : _submit,
                  icon: state.isActionInProgress
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.check_circle_rounded, size: 19),
                  label: Text(
                    state.isActionInProgress
                        ? 'Verifying OTP...'
                        : 'Verify OTP & Complete Delivery',
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
