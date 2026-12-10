import 'package:equatable/equatable.dart';

class NotificationModel extends Equatable {
  final String id;
  final String title;
  final String body;
  final String type;
  final Map<String, dynamic> metadata;
  final bool isRead;
  final DateTime createdAt;

  const NotificationModel({
    required this.id,
    required this.title,
    required this.body,
    required this.type,
    required this.metadata,
    required this.isRead,
    required this.createdAt,
  });

  /// Strips any total amount / currency clause (e.g. "Total: ₹450", "(₹450.00)",
  /// "worth ₹450", "Total Amount: ₹450") from notification text.
  static String stripTotalAmount(String text) {
    if (text.trim().isEmpty) return '';
    var out = text;

    // 1. Parenthetical amount mentions: "(Total: ₹450.00)", "(₹450.00)"
    out = out.replaceAll(
      RegExp(
        r'\s*\((?:(?:order\s+)?(?:total(?:\s+amount)?|amount)\s*[:\-]?\s*)?(?:₹|rs\.?|inr)\s*[\d,]+(?:\.\d+)?\)',
        caseSensitive: false,
      ),
      '',
    );

    // 2. Inline phrases: "of ₹450.00", "worth ₹450", "for ₹450.00"
    out = out.replaceAll(
      RegExp(
        r'\s+\b(?:of|worth|for|valu(?:ed|e)\s+at)\s+(?:(?:total(?:\s+amount)?|amount)\s+)?(?:₹|rs\.?|inr)\s*[\d,]+(?:\.\d+)?',
        caseSensitive: false,
      ),
      '',
    );

    // 3. Clauses: "• Total Amount: ₹450.00", ". Total: ₹450", ", Amount: ₹450"
    out = out.replaceAll(
      RegExp(
        r'(?:\s*[•|\-,;.]\s*|\s+)\b(?:order\s+)?(?:total(?:\s+amount)?|amount|bill(?:\s+amount)?)\s*[:\-]?\s*(?:₹|rs\.?|inr)?\s*[\d,]+(?:\.\d+)?\.?',
        caseSensitive: false,
      ),
      '',
    );

    // 4. Bulleted raw currency segments: "• ₹450.00" or "- ₹450.00"
    out = out.replaceAll(
      RegExp(
        r'\s*[•|\-]\s*(?:₹|rs\.?|inr)\s*[\d,]+(?:\.\d+)?',
        caseSensitive: false,
      ),
      '',
    );

    out = out
        .replaceAll(RegExp(r'\s{2,}'), ' ')
        .replaceAll(RegExp(r'\s+([.,])'), r'$1')
        .replaceAll(RegExp(r'^[•|\-,;:\s]+|[•|\-,;:\s]+$'), '')
        .trim();

    return out;
  }

  factory NotificationModel.fromJson(Map<String, dynamic> json) {
    String s(dynamic v) => v == null ? '' : v.toString();
    final rawMeta = json['metadata'] is Map
        ? Map<String, dynamic>.from(json['metadata'] as Map)
        : <String, dynamic>{};
    rawMeta.remove('totalAmount');
    rawMeta.remove('total');
    rawMeta.remove('amount');

    return NotificationModel(
      id: s(json['id']),
      title: stripTotalAmount(s(json['title'])),
      body: stripTotalAmount(s(json['body'] ?? json['message'])),
      type: s(json['type']).toUpperCase(),
      metadata: rawMeta,
      isRead: json['isRead'] == true || json['isRead'] == 1,
      createdAt:
          DateTime.tryParse(s(json['createdAt']))?.toLocal() ?? DateTime.now(),
    );
  }

  String? get orderId {
    final v = metadata['orderId'] ?? metadata['orderNumber'];
    return v == null || v.toString().isEmpty ? null : v.toString();
  }

  String? get assignmentId {
    final v = metadata['assignmentId'] ?? metadata['deliveryAssignmentId'];
    return v == null || v.toString().isEmpty ? null : v.toString();
  }

  NotificationModel copyWith({bool? isRead}) => NotificationModel(
        id: id,
        title: title,
        body: body,
        type: type,
        metadata: metadata,
        isRead: isRead ?? this.isRead,
        createdAt: createdAt,
      );

  @override
  List<Object?> get props =>
      [id, title, body, type, metadata, isRead, createdAt];
}
