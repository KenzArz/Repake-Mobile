import 'package:flutter/foundation.dart';

import '../core/api_exception.dart';
import '../models/NotificationModel.dart';
import '../repositories/notification_repository.dart';

/// Status pemuatan daftar notifikasi.
enum NotificationListStatus { loading, ready, error }

/// Controller notifikasi (singleton agar badge TopAppBar ikut ter-update).
class NotificationController extends ChangeNotifier {
  NotificationController._();

  static final NotificationController instance = NotificationController._();

  final NotificationRepository _repository = NotificationRepository();

  List<NotificationModel> _items = const [];
  NotificationListStatus _status = NotificationListStatus.loading;
  bool _loadingMore = false;
  String? _error;
  int _unreadCount = 0;
  int _page = 1;
  int _lastPage = 1;

  bool _unreadLoaded = false;
  bool _unreadLoading = false;

  int _requestId = 0;

  List<NotificationModel> get items => _items;
  NotificationListStatus get status => _status;
  bool get loadingMore => _loadingMore;
  String? get error => _error;
  int get unreadCount => _unreadCount;
  bool get hasMore => _page < _lastPage;

  // ---------------------------------------------------------------------------
  // LOADING
  // ---------------------------------------------------------------------------

  Future<void> load() async {
    _status = NotificationListStatus.loading;
    _loadingMore = false;
    _error = null;
    notifyListeners();
    await _fetchPage(1, append: false);
  }

  Future<void> loadMore() async {
    if (_loadingMore ||
        _status == NotificationListStatus.loading ||
        !hasMore) {
      return;
    }
    _loadingMore = true;
    notifyListeners();
    await _fetchPage(_page + 1, append: true);
  }

  Future<void> refresh() async {
    final requestId = ++_requestId;
    try {
      final listing = await _repository.fetchNotifications(page: 1);
      if (requestId != _requestId) return;
      _items = listing.items;
      _page = 1;
      _lastPage = listing.meta.lastPage;
      _unreadCount = listing.unreadCount;
      _unreadLoaded = true;
      _status = NotificationListStatus.ready;
      _error = null;
      _loadingMore = false;
    } catch (_) {
      if (requestId != _requestId) return;
      // Biarkan data lama tampil.
    }
    notifyListeners();
  }

  Future<void> _fetchPage(int page, {required bool append}) async {
    final requestId = append ? _requestId : ++_requestId;
    try {
      final listing = await _repository.fetchNotifications(page: page);
      if (requestId != _requestId) return;
      _items = append ? [..._items, ...listing.items] : listing.items;
      _page = page;
      _lastPage = listing.meta.lastPage;
      _unreadCount = listing.unreadCount;
      _unreadLoaded = true;
      _status = NotificationListStatus.ready;
      _error = null;
      _loadingMore = false;
    } on ApiException catch (e) {
      if (requestId != _requestId) return;
      _handleFetchError(e.displayMessage, append: append);
    } catch (e) {
      if (requestId != _requestId) return;
      _handleFetchError(e.toString(), append: append);
    }
    notifyListeners();
  }

  void _handleFetchError(String message, {required bool append}) {
    _loadingMore = false;
    if (append) {
      _error = message;
      return;
    }
    _status = NotificationListStatus.error;
    _error = message;
    _items = const [];
  }

  /// Muat jumlah belum dibaca untuk badge.
  ///
  /// Hanya berjalan sekali kecuali [force] = true. Kegagalan diabaikan
  /// diam-diam (badge 0) agar tidak mengganggu UI.
  Future<void> loadUnread({bool force = false}) async {
    if (_unreadLoading) return;
    if (_unreadLoaded && !force) return;

    _unreadLoading = true;
    try {
      _unreadCount = await _repository.fetchUnreadCount();
    } catch (_) {
      _unreadCount = 0;
    }
    _unreadLoaded = true;
    _unreadLoading = false;
    notifyListeners();
  }

  /// Tandai semua notifikasi sudah dibaca (server + state lokal).
  Future<bool> markAllRead() async {
    try {
      await _repository.markAllRead();
      _items = _items
          .map((item) => item.isUnread ? item.markRead() : item)
          .toList();
      _unreadCount = 0;
      notifyListeners();
      return true;
    } on ApiException catch (e) {
      _error = e.displayMessage;
      notifyListeners();
      return false;
    } catch (e) {
      _error = e.toString();
      notifyListeners();
      return false;
    }
  }

  /// Tandai satu notifikasi dibaca secara lokal (tanpa endpoint per-item).
  void markReadLocally(String id) {
    var changed = false;
    _items = _items.map((item) {
      if (item.id == id && item.isUnread) {
        changed = true;
        return item.markRead();
      }
      return item;
    }).toList();

    if (!changed) return;
    if (_unreadCount > 0) _unreadCount -= 1;
    notifyListeners();
  }

  /// Bersihkan error setelah ditampilkan.
  void clearError() {
    _error = null;
  }
}
