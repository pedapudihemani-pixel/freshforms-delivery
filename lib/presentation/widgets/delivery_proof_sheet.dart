import 'dart:convert';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:image_picker/image_picker.dart';
import '../../blocs/assignments/assignment_bloc.dart';
import '../../blocs/assignments/assignment_event.dart';
import '../../blocs/assignments/assignment_state.dart';
import '../../core/network/api_client.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/utils/app_ui.dart';
import '../../data/models/delivery_assignment_model.dart';
import 'driver_avatar_picker.dart';

Future<void> showDeliveryProofSheet(
  BuildContext context, {
  required String assignmentId,
  required String defaultRecipientName,
  DeliveryProofModel? existingProof,
}) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => DeliveryProofSheet(
        assignmentId: assignmentId,
        defaultRecipientName: defaultRecipientName,
        existingProof: existingProof,
      ),
    );

class DeliveryProofSheet extends StatefulWidget {
  final String assignmentId;
  final String defaultRecipientName;
  final DeliveryProofModel? existingProof;

  const DeliveryProofSheet({
    super.key,
    required this.assignmentId,
    required this.defaultRecipientName,
    this.existingProof,
  });

  @override
  State<DeliveryProofSheet> createState() => _DeliveryProofSheetState();
}

class _DeliveryProofSheetState extends State<DeliveryProofSheet> {
  late String _type;
  late final TextEditingController _recipientCtrl;
  late final TextEditingController _notesCtrl;
  final List<Offset?> _points = [];
  String? _pickedBase64;
  Uint8List? _pickedPreviewBytes;
  String? _existingImageUrl;
  bool _isPickingImage = false;

  bool get _isEditMode => widget.existingProof != null;

  @override
  void initState() {
    super.initState();
    final p = widget.existingProof;
    _type = (p != null && p.proofType.toUpperCase() == 'SIGNATURE')
        ? 'SIGNATURE'
        : 'PHOTO';
    _recipientCtrl = TextEditingController(
      text: (p != null && p.recipientName.trim().isNotEmpty)
          ? p.recipientName.trim()
          : widget.defaultRecipientName,
    );
    _notesCtrl = TextEditingController(
      text: (p != null && p.notes.trim().isNotEmpty)
          ? p.notes.trim()
          : 'Handed over package at main door',
    );
    if (p != null && p.imageUrl.trim().isNotEmpty) {
      _existingImageUrl = p.imageUrl.trim();
    }
  }

  @override
  void dispose() {
    _recipientCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickDoorstepPhoto(ImageSource source) async {
    if (_isPickingImage) return;
    setState(() => _isPickingImage = true);
    try {
      final res = await DriverImagePickerHelper.pickFromSource(
        source,
        context: context,
      );
      if (res == null || res.base64Data.isEmpty || !mounted) return;
      final commaIdx = res.base64Data.indexOf(',');
      Uint8List? bytes;
      if (commaIdx >= 0 && commaIdx + 1 < res.base64Data.length) {
        try {
          bytes = base64Decode(res.base64Data.substring(commaIdx + 1));
        } catch (_) {}
      }
      setState(() {
        _pickedBase64 = res.base64Data;
        _pickedPreviewBytes = bytes;
      });
    } finally {
      if (mounted) setState(() => _isPickingImage = false);
    }
  }

  Future<String?> _exportSignature() async {
    if (_points.whereType<Offset>().isEmpty) return null;
    final rec = ui.PictureRecorder();
    const size = Size(400, 150);
    final canvas = Canvas(rec, Offset.zero & size)
      ..drawRect(Offset.zero & size, Paint()..color = Colors.white);
    final paint = Paint()
      ..color = const Color(0xFF111827)
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 3.0;
    for (int i = 0; i < _points.length - 1; i++) {
      if (_points[i] != null && _points[i + 1] != null) {
        canvas.drawLine(_points[i]!, _points[i + 1]!, paint);
      }
    }
    final img = await rec
        .endRecording()
        .toImage(size.width.toInt(), size.height.toInt());
    final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
    return bytes == null
        ? null
        : 'data:image/png;base64,${base64Encode(bytes.buffer.asUint8List())}';
  }

  Future<void> _submit() async {
    HapticFeedback.mediumImpact();
    String? base64Data;
    if (_type == 'PHOTO') {
      if (_pickedBase64 != null && _pickedBase64!.isNotEmpty) {
        base64Data = _pickedBase64;
      } else if (!_isEditMode ||
          _existingImageUrl == null ||
          _existingImageUrl!.isEmpty) {
        AppSnackBar.warning(
          context,
          'Please take a doorstep photo with the camera first.',
        );
        return;
      }
    } else if (_type == 'SIGNATURE') {
      final exported = await _exportSignature();
      if (exported != null) {
        base64Data = exported;
      } else if (!_isEditMode ||
          _existingImageUrl == null ||
          _existingImageUrl!.isEmpty) {
        if (mounted) AppSnackBar.error(context, 'Please draw signature first');
        return;
      }
    }

    if (!mounted) return;
    if (_isEditMode) {
      context.read<AssignmentBloc>().add(
            UpdateDeliveryProofEvent(
              assignmentId: widget.assignmentId,
              proofId: widget.existingProof!.id,
              proofType: _type,
              base64Data: base64Data,
              imageUrl: base64Data == null ? _existingImageUrl : null,
              recipientName: _recipientCtrl.text.trim(),
              notes: _notesCtrl.text.trim(),
            ),
          );
    } else {
      context.read<AssignmentBloc>().add(
            UploadDeliveryProofEvent(
              assignmentId: widget.assignmentId,
              proofType: _type,
              base64Data: base64Data,
              recipientName: _recipientCtrl.text.trim(),
              notes: _notesCtrl.text.trim(),
            ),
          );
    }
    Navigator.pop(context);
  }

  Widget _buildPhotoPreview() {
    if (_pickedPreviewBytes != null) {
      return Image.memory(
        _pickedPreviewBytes!,
        width: double.infinity,
        height: 165,
        fit: BoxFit.cover,
      );
    }
    final existing = (_existingImageUrl ?? '').trim();
    if (existing.isEmpty) return const SizedBox.shrink();
    if (existing.startsWith('data:image/')) {
      final commaIdx = existing.indexOf(',');
      if (commaIdx >= 0 && commaIdx + 1 < existing.length) {
        try {
          return Image.memory(
            base64Decode(existing.substring(commaIdx + 1)),
            width: double.infinity,
            height: 165,
            fit: BoxFit.cover,
          );
        } catch (_) {}
      }
    }
    return Image.network(
      ApiClient.instance.resolveMediaUrl(existing),
      width: double.infinity,
      height: 165,
      fit: BoxFit.cover,
      errorBuilder: (_, __, ___) => Container(
        height: 165,
        color: const Color(0xFFF1F5F9),
        alignment: Alignment.center,
        child: const Icon(Icons.image_outlined, color: Color(0xFF94A3B8)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final hasPhotoPreview = _pickedPreviewBytes != null ||
        (_existingImageUrl != null && _existingImageUrl!.isNotEmpty);

    return Container(
      padding: EdgeInsets.fromLTRB(
        20,
        12,
        20,
        MediaQuery.of(context).viewInsets.bottom + 22,
      ),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Top Drag Handle
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: const Color(0xFFCBD5E1),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 12),

            // Header Row with Title, Subtitle & Top-Right Cancel Icon
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _isEditMode
                            ? 'Edit Delivery Proof'
                            : 'Doorstep Delivery Proof',
                        style: AppTextStyles.heading2.copyWith(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        _isEditMode
                            ? 'Update doorstep photo, recipient name, or notes'
                            : 'Upload a doorstep package photo or customer signature',
                        style: AppTextStyles.bodySmall.copyWith(
                          fontSize: 12.5,
                          color: const Color(0xFF64748B),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                InkWell(
                  onTap: () => Navigator.pop(context),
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
              ],
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                _chip('PHOTO', Icons.photo_camera_outlined, 'Doorstep Photo'),
                const SizedBox(width: 10),
                _chip('SIGNATURE', Icons.draw_rounded, 'Customer Signature'),
              ],
            ),
            const SizedBox(height: 14),
            if (_type == 'PHOTO') ...[
              if (hasPhotoPreview) ...[
                Stack(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: _buildPhotoPreview(),
                    ),
                    if (_pickedPreviewBytes != null)
                      Positioned(
                        right: 8,
                        top: 8,
                        child: InkWell(
                          onTap: () => setState(() {
                            _pickedBase64 = null;
                            _pickedPreviewBytes = null;
                          }),
                          child: Container(
                            padding: const EdgeInsets.all(6),
                            decoration: const BoxDecoration(
                              color: Colors.black54,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.close_rounded,
                              color: Colors.white,
                              size: 16,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
              ],
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: _isPickingImage
                      ? null
                      : () => _pickDoorstepPhoto(ImageSource.camera),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    side: const BorderSide(color: AppColors.primary),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  icon: const Icon(Icons.camera_alt_rounded, size: 18),
                  label: Text(hasPhotoPreview ? 'Retake Photo' : 'Take Photo'),
                ),
              ),
            ] else if (_type == 'SIGNATURE')
              Container(
                height: 135,
                width: double.infinity,
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: Stack(
                  children: [
                    GestureDetector(
                      onPanUpdate: (d) =>
                          setState(() => _points.add(d.localPosition)),
                      onPanEnd: (_) => setState(() => _points.add(null)),
                      child: CustomPaint(
                        painter: _SigPainter(_points),
                        size: const Size(double.infinity, 135),
                      ),
                    ),
                    Positioned(
                      right: 6,
                      top: 4,
                      child: TextButton(
                        onPressed: () => setState(_points.clear),
                        child: const Text(
                          'Clear',
                          style: TextStyle(fontSize: 12),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 12),
            TextField(
              controller: _recipientCtrl,
              decoration: const InputDecoration(
                labelText: 'Recipient Name',
                prefixIcon: Icon(
                  Icons.person_outline_rounded,
                  color: AppColors.primary,
                ),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _notesCtrl,
              decoration: const InputDecoration(
                labelText: 'Delivery Notes',
                prefixIcon: Icon(Icons.notes_rounded, color: AppColors.primary),
              ),
            ),
            const SizedBox(height: 18),
            BlocBuilder<AssignmentBloc, AssignmentState>(
              builder: (context, state) => SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton.icon(
                  onPressed: state.isActionInProgress ? null : _submit,
                  icon: Icon(
                    _isEditMode
                        ? Icons.save_rounded
                        : Icons.cloud_upload_rounded,
                    size: 18,
                  ),
                  label: Text(
                    _isEditMode
                        ? 'Update Delivery Proof'
                        : 'Upload Delivery Proof',
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _chip(String type, IconData icon, String label) {
    final sel = _type == type;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _type = type),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 11),
          decoration: BoxDecoration(
            color: sel ? AppColors.primary : const Color(0xFFF8FAFC),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: sel ? AppColors.primary : const Color(0xFFE2E8F0),
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 16,
                color: sel ? Colors.white : const Color(0xFF475569),
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: AppTextStyles.bodySmall.copyWith(
                  color: sel ? Colors.white : const Color(0xFF1E293B),
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SigPainter extends CustomPainter {
  final List<Offset?> pts;
  const _SigPainter(this.pts);

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFF111827)
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 2.8;
    for (int i = 0; i < pts.length - 1; i++) {
      if (pts[i] != null && pts[i + 1] != null) {
        canvas.drawLine(pts[i]!, pts[i + 1]!, paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _SigPainter oldDelegate) => true;
}
