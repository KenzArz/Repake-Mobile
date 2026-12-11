import '../core/api_client.dart';
import '../core/paginated.dart';
import '../models/NotificationModel.dart';

/// Hasil `GET /api/v1/notifications` (daftar + unread + meta).
class NotificationListing {
  const NotificationListing({
    required this.items,
    required this.unreadCount,
    required this.meta,
  });

  final List<NotificationModel> items;
  final int unreadCount;
  final Meta meta;
}

/// Repository notifikasi (`/api/v1/notifications`).
class NotificationRepository {
  NotificationRepository({ApiClient? client})
      : _client = client ?? ApiClient.shared;

  final ApiClient _client;

  /// `GET /api/v1/notifications?page=...`.
  Future<NotificationListing> fetchNotifications({int page = 1}) async {
    final result = await _client.get(
      '/api/v1/notifications',
      query: {'page': '$page'},
    );

    final items = result.dataList
        .whereType<Map<String, dynamic>>()
        .map(NotificationModel.fromJson)
        .toList();

    final rawMeta = result.meta;
    final unreadCount = _toInt(rawMeta?['unread_count']);
    final meta = rawMeta != null && rawMeta.containsKey('current_page')
        ? Meta.fromJson(rawMeta)
        : Meta.singlePage(items.length);

    return NotificationListing(
      items: items,
      unreadCount: unreadCount,
      meta: meta,
    );
  }

  /// `GET /api/v1/notifications/unread-count` → jumlah belum dibaca.
  Future<int> fetchUnreadCount() async {
    final result = await _client.get('/api/v1/notifications/unread-count');
    final data = result.data;
    if (data is num) return data.toInt();
    if (data is Map<String, dynamic>) {
      if (data['unread_count'] != null) return _toInt(data['unread_count']);
      if (data['count'] != null) return _toInt(data['count']);
    }
    return _toInt(result.meta?['unread_count']);
  }

  /// `POST /api/v1/notifications/read-all`.
  Future<void> markAllRead() async {
    await _client.post('/api/v1/notifications/read-all');
  }

  static int _toInt(dynamic value) {
    if (value is num) return value.toInt();
    if (value is String) return int.tryParse(value) ?? 0;
    return 0;
  }
}
