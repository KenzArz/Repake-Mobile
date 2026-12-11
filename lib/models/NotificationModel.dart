/// Satu notifikasi (`NotificationResource`) dari
/// `GET /api/v1/notifications`.
class NotificationModel {
  const NotificationModel({
    required this.id,
    required this.type,
    required this.kind,
    required this.title,
    required this.body,
    required this.createdAt,
    this.conversationId,
    this.readAt,
  });

  final String id;

  /// Jenis notifikasi dari server (mis. `order`, `chat`, `offer`).
  final String type;

  /// Varian tampilan/ikon (mis. `order_completed`).
  final String kind;
  final String title;
  final String body;
  final String? conversationId;

  /// `null` selama notifikasi belum dibaca.
  final DateTime? readAt;
  final DateTime createdAt;

  bool get isUnread => readAt == null;

  /// Salinan dengan status sudah dibaca (untuk update lokal).
  NotificationModel markRead() {
    return NotificationModel(
      id: id,
      type: type,
      kind: kind,
      title: title,
      body: body,
      conversationId: conversationId,
      readAt: readAt ?? DateTime.now(),
      createdAt: createdAt,
    );
  }

  /// "Baru saja", "5 menit lalu", "3 hari lalu", lalu tanggal.
  String get timeAgo {
    final diff = DateTime.now().difference(createdAt);
    if (diff.inSeconds < 60) return 'Baru saja';
    if (diff.inMinutes < 60) return '${diff.inMinutes} menit lalu';
    if (diff.inHours < 24) return '${diff.inHours} jam lalu';
    if (diff.inDays < 7) return '${diff.inDays} hari lalu';
    return _dateLabel(createdAt);
  }

  factory NotificationModel.fromJson(Map<String, dynamic> json) {
    return NotificationModel(
      id: json['id']?.toString() ?? '',
      type: (json['type'] as String?) ?? '',
      kind: (json['kind'] as String?) ?? '',
      title: (json['title'] as String?) ?? '',
      body: (json['body'] as String?) ?? '',
      conversationId: json['conversation_id']?.toString(),
      readAt: _toDate(json['read_at']),
      createdAt: _toDate(json['created_at']) ?? DateTime.now(),
    );
  }

  static DateTime? _toDate(dynamic value) {
    if (value is String && value.isNotEmpty) {
      return DateTime.tryParse(value);
    }
    return null;
  }

  static String _dateLabel(DateTime date) {
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'Mei',
      'Jun',
      'Jul',
      'Agu',
      'Sep',
      'Okt',
      'Nov',
      'Des',
    ];
    final monthIndex = date.month >= 1 && date.month <= 12
        ? date.month - 1
        : 0;
    final month = months[monthIndex];
    return '${date.day} $month ${date.year}';
  }
}
