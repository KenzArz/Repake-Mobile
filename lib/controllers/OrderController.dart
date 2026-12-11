import 'package:flutter/foundation.dart';

import '../core/api_exception.dart';
import '../core/paginated.dart';
import '../models/OrderModel.dart';
import '../repositories/order_repository.dart';
import '../repositories/review_repository.dart';

/// Status pemuatan daftar pesanan.
enum OrderListStatus { loading, ready, error }

/// Controller daftar pesanan (role pembelian/penjualan + filter view/status).
///
/// Tidak memanggil API di konstruktor; pemanggil wajib memanggil [load].
class OrderController extends ChangeNotifier {
  OrderController({
    OrderRepository? repository,
    ReviewRepository? reviewRepository,
  })  : _repository = repository ?? OrderRepository(),
        _reviewRepository = reviewRepository ?? ReviewRepository();

  final OrderRepository _repository;
  final ReviewRepository _reviewRepository;

  /// Instance bersama untuk badge navbar (jumlah pesanan aktif).
  static final OrderController instance = OrderController();

  static const String roleBuying = 'pembelian';
  static const String roleSelling = 'penjualan';
  static const String viewActive = 'aktif';
  static const String viewHistory = 'riwayat';
  static const String statusAll = 'semua';
  static const String statusDone = 'selesai';
  static const String statusCancelled = 'batal';

  String _role = roleBuying;
  String _view = viewActive;
  String _statusFilter = statusAll;

  List<OrderModel> _items = const [];
  Meta? _meta;
  int _page = 1;
  int _lastPage = 1;

  OrderListStatus _status = OrderListStatus.loading;
  bool _loadingMore = false;
  bool _isActing = false;
  bool _isSubmittingReview = false;
  String? _error;
  String? _message;

  int _activeBuyingCount = 0;
  int _activeSellingCount = 0;

  /// Penanda request terakhir; respons lama (mis. setelah ganti tab) diabaikan.
  int _requestId = 0;
  bool _disposed = false;

  String get role => _role;
  String get view => _view;
  String get statusFilter => _statusFilter;
  List<OrderModel> get items => _items;
  Meta? get meta => _meta;
  OrderListStatus get status => _status;
  bool get loadingMore => _loadingMore;
  bool get isActing => _isActing;

  /// `true` saat ulasan sedang dikirim (tidak memblok seluruh daftar).
  bool get isSubmittingReview => _isSubmittingReview;
  String? get error => _error;
  String? get message => _message;
  bool get hasMore => _page < _lastPage;

  int get activeBuyingCount => _activeBuyingCount;
  int get activeSellingCount => _activeSellingCount;

  /// Jumlah pesanan aktif sesuai tab yang sedang dibuka.
  int get activeCount =>
      _role == roleBuying ? _activeBuyingCount : _activeSellingCount;

  // ---------------------------------------------------------------------------
  // LOADING
  // ---------------------------------------------------------------------------

  Future<void> load() async {
    _status = OrderListStatus.loading;
    _loadingMore = false;
    _error = null;
    _notify();
    await _fetchPage(1, append: false);
  }

  Future<void> loadMore() async {
    if (_loadingMore || _status == OrderListStatus.loading || !hasMore) {
      return;
    }
    _loadingMore = true;
    _notify();
    await _fetchPage(_page + 1, append: true);
  }

  /// Muat ulang halaman pertama tanpa menampilkan spinner penuh
  /// (data lama tetap tampil).
  Future<void> refresh() async {
    final requestId = ++_requestId;
    try {
      final listing = await _repository.fetchOrders(
        role: _role,
        view: _view,
        status: _statusFilter,
        page: 1,
      );
      if (requestId != _requestId) return;
      _applyListing(listing, page: 1, append: false);
      _status = OrderListStatus.ready;
      _error = null;
      _loadingMore = false;
    } catch (_) {
      if (requestId != _requestId) return;
      // Biarkan data lama tampil; error ditangani pada load berikutnya.
    }
    _notify();
  }

  Future<void> _fetchPage(int page, {required bool append}) async {
    final requestId = append ? _requestId : ++_requestId;
    try {
      final listing = await _repository.fetchOrders(
        role: _role,
        view: _view,
        status: _statusFilter,
        page: page,
      );
      if (requestId != _requestId) return;
      _applyListing(listing, page: page, append: append);
      _status = OrderListStatus.ready;
      _error = null;
      _loadingMore = false;
    } on ApiException catch (e) {
      if (requestId != _requestId) return;
      _handleFetchError(e.displayMessage, append: append);
    } catch (e) {
      if (requestId != _requestId) return;
      _handleFetchError(e.toString(), append: append);
    }
    _notify();
  }

  void _applyListing(
    OrderListing listing, {
    required int page,
    required bool append,
  }) {
    _page = page;
    _lastPage = listing.meta.lastPage;
    _meta = listing.meta;
    _items = append ? [..._items, ...listing.items] : listing.items;
    _activeBuyingCount = listing.activeBuyingCount;
    _activeSellingCount = listing.activeSellingCount;
  }

  void _handleFetchError(String message, {required bool append}) {
    _loadingMore = false;
    if (append) {
      // Pertahankan item yang sudah tampil; cukup catat pesan.
      _error = message;
      return;
    }
    _status = OrderListStatus.error;
    _error = message;
    _items = const [];
  }

  // ---------------------------------------------------------------------------
  // FILTER
  // ---------------------------------------------------------------------------

  void setRole(String role) {
    if (role != roleBuying && role != roleSelling) return;
    if (role == _role) return;
    _role = role;
    _statusFilter = statusAll;
    load();
  }

  void setView(String view) {
    if (view != viewActive && view != viewHistory) return;
    if (view == _view) return;
    _view = view;
    if (view == viewActive) _statusFilter = statusAll;
    load();
  }

  void setStatusFilter(String status) {
    if (status != statusAll &&
        status != statusDone &&
        status != statusCancelled) {
      return;
    }
    if (status == _statusFilter) return;
    _statusFilter = status;
    load();
  }

  /// Terapkan peran + tampilan sekaligus (mis. dari notifikasi pesanan lama)
  /// dan muat sekali saja. Mengembalikan `true` bila data sudah dimuat.
  bool configure({String? role, String? view}) {
    var changed = false;

    if (role != null &&
        (role == roleBuying || role == roleSelling) &&
        role != _role) {
      _role = role;
      _statusFilter = statusAll;
      changed = true;
    }

    if (view != null &&
        (view == viewActive || view == viewHistory) &&
        view != _view) {
      _view = view;
      if (view == viewActive) _statusFilter = statusAll;
      changed = true;
    }

    if (changed) load();
    return changed;
  }

  // ---------------------------------------------------------------------------
  // AKSI
  // ---------------------------------------------------------------------------

  /// Pembeli mengonfirmasi barang diterima → status `selesai`.
  Future<bool> confirmReceipt(OrderModel order) {
    return _updateStatus(
      order.id,
      status: statusDone,
      successMessage: 'Pesanan dikonfirmasi selesai.',
    );
  }

  /// Penjual menyelesaikan pesanan dengan [completionType]
  /// (`stock_out` | `stock_available`).
  Future<bool> completeAsSeller(OrderModel order, String completionType) {
    final label =
        completionType == 'stock_out' ? 'stok habis' : 'stok tersedia';
    return _updateStatus(
      order.id,
      status: statusDone,
      completionType: completionType,
      successMessage: 'Pesanan diselesaikan ($label).',
    );
  }

  /// Membatalkan pesanan (alasan opsional).
  Future<bool> cancel(OrderModel order, String? reason) {
    return _updateStatus(
      order.id,
      status: statusCancelled,
      cancelReason: reason,
      successMessage: 'Pesanan dibatalkan.',
    );
  }

  Future<bool> _updateStatus(
    String id, {
    required String status,
    String? completionType,
    String? cancelReason,
    required String successMessage,
  }) async {
    if (_isActing) return false;
    _isActing = true;
    _message = null;
    _error = null;
    _notify();

    var success = false;
    try {
      await _repository.updateStatus(
        id,
        status: status,
        completionType: completionType,
        cancelReason: cancelReason,
      );
      _message = successMessage;
      success = true;
    } on ApiException catch (e) {
      _error = e.displayMessage;
    } catch (e) {
      _error = e.toString();
    }

    _isActing = false;
    _notify();

    if (success) {
      // Segarkan daftar agar status terbaru langsung tampil.
      await refresh();
    }
    return success;
  }

  /// Kirim ulasan untuk [order] (hanya order `selesai`).
  ///
  /// Flag [isSubmittingReview] hanya memengaruhi aksi ulasan, bukan seluruh
  /// daftar. Sukses akan menyegarkan daftar agar [OrderModel.hasReviewed]
  /// terbarui.
  Future<bool> submitReview(
    OrderModel order, {
    required int rating,
    String? komentar,
  }) async {
    if (_isSubmittingReview) return false;
    if (rating < 1 || rating > 5) {
      _error = 'Pilih rating 1 sampai 5 bintang.';
      _notify();
      return false;
    }

    _isSubmittingReview = true;
    _message = null;
    _error = null;
    _notify();

    var success = false;
    try {
      await _reviewRepository.createReview(
        orderId: order.id,
        rating: rating,
        komentar: komentar,
      );
      _message = 'Ulasan berhasil dikirim.';
      success = true;
    } on ApiException catch (e) {
      _error = e.displayMessage;
    } catch (e) {
      _error = e.toString();
    } finally {
      _isSubmittingReview = false;
      _notify();
    }

    if (success) {
      // Segarkan daftar agar `has_reviewed` langsung terbarui.
      await refresh();
    }
    return success;
  }

  /// Bersihkan pesan/error setelah ditampilkan pada snackbar.
  void clearFeedback() {
    _message = null;
    _error = null;
  }

  /// Kosongkan state saat pengguna logout.
  void reset() {
    _items = const [];
    _meta = null;
    _page = 1;
    _lastPage = 1;
    _status = OrderListStatus.ready;
    _error = null;
    _message = null;
    _loadingMore = false;
    _activeBuyingCount = 0;
    _activeSellingCount = 0;
    _notify();
  }

  void _notify() {
    if (_disposed) return;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
