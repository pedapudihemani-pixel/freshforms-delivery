import '../../core/network/api_client.dart';
import '../../core/network/api_config.dart';
import '../../core/network/api_exception.dart';
import '../models/delivery_assignment_model.dart';
import '../models/paginated_result.dart';

class DeliveryAssignmentRepository {
  DeliveryAssignmentRepository({ApiClient? client})
      : _client = client ?? ApiClient.instance;

  final ApiClient _client;

  /// GET /api/v1/delivery-assignments/my-assignments
  Future<PaginatedResult<DeliveryAssignmentModel>> getMyAssignments({
    int page = 1,
    int limit = 50,
    String? status,
  }) async {
    final res = await _client.get(
      DeliveryAssignmentEndpoints.myAssignments,
      query: {
        'page': page,
        'limit': limit,
        if (status != null && status.isNotEmpty) 'status': status,
      },
    );
    return PaginatedResult.fromResponse(
      res.data,
      res.meta,
      DeliveryAssignmentModel.fromJson,
    );
  }

  /// GET /api/v1/delivery-assignments/{id}
  Future<DeliveryAssignmentModel> getAssignmentById(String id) async {
    final res = await _client.get(DeliveryAssignmentEndpoints.byId(id));
    final data = res.dataMap;
    final json = data['assignment'] is Map
        ? Map<String, dynamic>.from(data['assignment'] as Map)
        : data;
    return DeliveryAssignmentModel.fromJson(json);
  }

  /// PATCH /api/v1/delivery-assignments/{id}/status
  Future<DeliveryAssignmentModel> updateStatus({
    required String id,
    required AssignmentStatus status,
    String? reason,
    String? otp,
  }) async {
    final res = await _client.patch(
      DeliveryAssignmentEndpoints.status(id),
      data: {
        'status': status.toApi,
        if (reason != null && reason.trim().isNotEmpty) 'reason': reason.trim(),
        if (otp != null && otp.trim().isNotEmpty) 'otp': otp.trim(),
      },
    );
    final data = res.dataMap;
    final json = data['assignment'] is Map
        ? Map<String, dynamic>.from(data['assignment'] as Map)
        : data;
    return DeliveryAssignmentModel.fromJson(json);
  }

  /// POST /api/v1/delivery-assignments/{id}/cancel-request
  /// Marks assignment REJECTED, moves order back to READY_FOR_PICKUP, and alerts Admin.
  Future<DeliveryAssignmentModel> cancelAssignment({
    required String id,
    required String reason,
  }) async {
    try {
      final res = await _client.post(
        DeliveryAssignmentEndpoints.cancelRequest(id),
        data: {'reason': reason.trim()},
      );
      final data = res.dataMap;
      final json = data['assignment'] is Map
          ? Map<String, dynamic>.from(data['assignment'] as Map)
          : data;
      if (json['id'] != null) {
        return DeliveryAssignmentModel.fromJson(json);
      }
    } on ApiException catch (e) {
      if (e.statusCode != 404) rethrow;
    }
    return updateStatus(
      id: id,
      status: AssignmentStatus.rejected,
      reason: reason,
    );
  }

  /// POST /api/v1/delivery-assignments/{id}/location
  Future<Map<String, dynamic>> updateLocation({
    required String id,
    required double latitude,
    required double longitude,
    double? accuracy,
    double? speed,
  }) async {
    final res = await _client.post(
      DeliveryAssignmentEndpoints.location(id),
      data: {
        'latitude': latitude,
        'longitude': longitude,
        if (accuracy != null) 'accuracy': accuracy,
        if (speed != null) 'speed': speed,
      },
    );
    return res.dataMap;
  }

  /// POST /api/v1/delivery-assignments/{id}/proof
  Future<DeliveryProofModel> uploadProof({
    required String id,
    required String proofType,
    String? base64Data,
    String? imageUrl,
    String? recipientName,
    String? notes,
  }) async {
    final effectiveBase64 = (base64Data != null && base64Data.trim().isNotEmpty)
        ? base64Data.trim()
        : ((imageUrl != null && imageUrl.trim().startsWith('data:image/'))
            ? imageUrl.trim()
            : null);

    final res = await _client.post(
      DeliveryAssignmentEndpoints.proof(id),
      data: {
        'proofType': proofType,
        if (effectiveBase64 != null) 'base64Data': effectiveBase64,
        if (imageUrl != null &&
            imageUrl.trim().isNotEmpty &&
            !imageUrl.trim().startsWith('data:image/'))
          'imageUrl': imageUrl.trim(),
        if (recipientName != null && recipientName.trim().isNotEmpty)
          'recipientName': recipientName.trim(),
        if (notes != null && notes.trim().isNotEmpty) 'notes': notes.trim(),
      },
    );
    final data = res.dataMap;
    final json = data['proof'] is Map
        ? Map<String, dynamic>.from(data['proof'] as Map)
        : data;
    return DeliveryProofModel.fromJson(json);
  }

  /// PATCH /api/v1/delivery-assignments/{id}/proof/{proofId}
  /// (or PATCH /api/v1/delivery-assignments/{id}/proof if proofId is omitted)
  Future<DeliveryProofModel> updateProof({
    required String id,
    String? proofId,
    required String proofType,
    String? base64Data,
    String? imageUrl,
    String? recipientName,
    String? notes,
  }) async {
    final effectiveBase64 = (base64Data != null && base64Data.trim().isNotEmpty)
        ? base64Data.trim()
        : ((imageUrl != null && imageUrl.trim().startsWith('data:image/'))
            ? imageUrl.trim()
            : null);

    final path = (proofId != null && proofId.trim().isNotEmpty)
        ? DeliveryAssignmentEndpoints.proofById(id, proofId.trim())
        : DeliveryAssignmentEndpoints.proof(id);

    final payload = <String, dynamic>{
      'proofType': proofType,
      if (effectiveBase64 != null) 'base64Data': effectiveBase64,
      if (imageUrl != null &&
          imageUrl.trim().isNotEmpty &&
          !imageUrl.trim().startsWith('data:image/'))
        'imageUrl': imageUrl.trim(),
      if (recipientName != null && recipientName.trim().isNotEmpty)
        'recipientName': recipientName.trim(),
      if (notes != null && notes.trim().isNotEmpty) 'notes': notes.trim(),
    };

    ApiResponse res;
    try {
      res = await _client.patch(path, data: payload);
    } on ApiException catch (e) {
      if (e.statusCode == 404 || e.statusCode == 405) {
        res = await _client.put(path, data: payload);
      } else {
        rethrow;
      }
    }

    final data = res.dataMap;
    final json = data['proof'] is Map
        ? Map<String, dynamic>.from(data['proof'] as Map)
        : data;
    return DeliveryProofModel.fromJson(json);
  }

  /// DELETE /api/v1/delivery-assignments/{id}/proof/{proofId}
  Future<void> deleteProof({
    required String id,
    required String proofId,
  }) async {
    await _client.delete(
      DeliveryAssignmentEndpoints.proofById(id, proofId.trim()),
    );
  }

  /// POST /api/v1/delivery-assignments/{id}/verify-otp
  /// (with fallback to POST /api/v1/orders/{orderId}/verify-otp if assignmentId 404s)
  Future<Map<String, dynamic>> verifyOtp({
    required String id,
    required String otp,
    String? orderId,
  }) async {
    try {
      final res = await _client.post(
        DeliveryAssignmentEndpoints.verifyOtp(id),
        data: {'otp': otp.trim()},
      );
      return res.dataMap;
    } on ApiException catch (e) {
      if (e.statusCode == 404 && orderId != null && orderId.isNotEmpty) {
        final res = await _client.post(
          OrderEndpoints.verifyOtp(orderId),
          data: {'otp': otp.trim()},
        );
        return res.dataMap;
      }
      rethrow;
    }
  }
}
