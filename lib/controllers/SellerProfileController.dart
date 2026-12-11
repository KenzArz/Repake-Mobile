import 'package:flutter/foundation.dart';

import '../models/ProductModel.dart';
import '../repositories/seller_repository.dart';

enum SellerStatus { loading, ready, error }

/// Controller Halaman Profil Penjual (MVC).
/// Memuat data dari `GET /api/v1/sellers/{id}`.
class SellerProfileController extends ChangeNotifier {
  SellerProfileController();

  final SellerRepository _repository = SellerRepository();

  SellerStatus _status = SellerStatus.loading;
  String? _error;
  String _name = '';
  String? _username;
  String? _avatarUrl;
  String? _kota;
  bool _isOnline = false;
  List<ProductModel> _products = const [];

  SellerStatus get status => _status;
  String? get error => _error;
  String get name => _name;
  String? get username => _username;
  String? get avatarUrl => _avatarUrl;
  String? get kota => _kota;
  bool get isOnline => _isOnline;
  List<ProductModel> get products => _products;

  /// Muat data penjual dari API. [sellerId] bisa UUID atau username.
  Future<void> load(String sellerId) async {
    _status = SellerStatus.loading;
    _error = null;
    notifyListeners();
    try {
      final data = await _repository.fetchSeller(sellerId);
      _name = data.name;
      _username = data.username;
      _avatarUrl = data.avatarUrl;
      _kota = data.kota;
      _isOnline = data.isOnline;
      _products = data.products;
      _status = SellerStatus.ready;
    } catch (e) {
      _status = SellerStatus.error;
      _error = e.toString();
    }
    notifyListeners();
  }

  void toggleFavoriteLocal(String id) {
    _products = [
      for (final p in _products)
        if (p.id == id) p.copyWith(isFavorite: !p.isFavorite) else p,
    ];
    notifyListeners();
  }

  @override
  void dispose() {
    super.dispose();
  }
}