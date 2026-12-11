import 'package:flutter/foundation.dart';

import '../core/api_exception.dart';
import '../models/ProductModel.dart';
import '../repositories/favorite_repository.dart';

enum FavoriteStatus { loading, ready, error }

/// Controller halaman Favorit berbasis API (MVC).
///
/// Daftar hanya berisi produk yang masih difavoritkan. [toggle] menghapus item
/// dari daftar lokal saat berhasil di-unfavorite dan menambahkannya kembali
/// (undo) bila server menyatakan produk masih favorit.
class FavoriteController extends ChangeNotifier {
  FavoriteController({FavoriteRepository? repository})
      : _repository = repository ?? FavoriteRepository();

  final FavoriteRepository _repository;

  List<ProductModel> _items = const [];
  FavoriteStatus _status = FavoriteStatus.loading;
  String? _error;
  bool _isLoading = false;
  bool _disposed = false;

  /// Posisi terakhir tiap item yang dihapus, agar undo mengembalikan urutan.
  final Map<String, int> _removedAt = {};

  List<ProductModel> get items => _items;
  FavoriteStatus get status => _status;
  String? get error => _error;
  bool get isLoading => _isLoading;
  bool get isEmpty => _items.isEmpty;

  /// Muat daftar favorit dari `GET /favorites`.
  ///
  /// [silent] dipakai pull-to-refresh: data lama tetap tampil tanpa spinner
  /// layar penuh.
  Future<void> load({bool silent = false}) async {
    if (_isLoading) return;

    _isLoading = true;
    _error = null;
    if (!silent) _status = FavoriteStatus.loading;
    _notify();

    try {
      final raw = await _repository.fetchAll();
      _items = [
        for (final entry in raw)
          if (entry is Map<String, dynamic>)
            ProductModel.fromJson(entry).copyWith(isFavorite: true),
      ];
      _removedAt.clear();
      _status = FavoriteStatus.ready;
    } catch (e) {
      _error = e is ApiException ? e.displayMessage : e.toString();
      _status = _items.isEmpty ? FavoriteStatus.error : FavoriteStatus.ready;
    } finally {
      _isLoading = false;
      _notify();
    }
  }

  /// Toggle favorit produk lewat `POST /favorites/{id}/toggle`.
  ///
  /// Mengembalikan state favorit terbaru. Nilai `false` juga dikembalikan saat
  /// gagal; periksa [error] untuk membedakan kegagalan dari unfavorite sukses.
  Future<bool> toggle(ProductModel p) async {
    _error = null;
    try {
      final result = await _repository.toggle(p.id);
      if (result.isFavorite) {
        _insertBack(p);
      } else {
        _removeLocal(p.id);
      }
      _status = FavoriteStatus.ready;
      _notify();
      return result.isFavorite;
    } catch (e) {
      _error = e is ApiException ? e.displayMessage : e.toString();
      _notify();
      return false;
    }
  }

  /// Kembalikan item ke daftar pada posisi semula (undo lokal).
  void restore(ProductModel p) {
    _insertBack(p);
    _notify();
  }

  /// Kosongkan state (mis. saat pengguna logout).
  void reset() {
    _items = const [];
    _removedAt.clear();
    _error = null;
    _status = FavoriteStatus.ready;
    _notify();
  }

  /// Notify yang aman dipanggil setelah controller di-dispose.
  void _notify() {
    if (_disposed) return;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  void _removeLocal(String id) {
    final index = _items.indexWhere((x) => x.id == id);
    if (index < 0) return;
    _removedAt[id] = index;
    _items = [..._items]..removeAt(index);
  }

  void _insertBack(ProductModel p) {
    if (_items.any((x) => x.id == p.id)) return;

    final stored = _removedAt.remove(p.id);
    final next = [..._items];
    final index = stored == null
        ? next.length
        : (stored < 0
            ? 0
            : (stored > next.length ? next.length : stored));
    next.insert(index, p.copyWith(isFavorite: true));
    _items = next;
  }
}
