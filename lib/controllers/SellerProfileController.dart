import 'package:flutter/foundation.dart';

import '../core/api_exception.dart';
import '../models/ProductModel.dart';
import '../models/SellerStats.dart';
import '../repositories/seller_repository.dart';

enum SellerStatus { loading, ready, error }

/// Controller Halaman Profil Penjual (MVC).
/// Memuat data dari `GET /api/v1/sellers/{id}`.
class SellerProfileController extends ChangeNotifier {
  SellerProfileController();

  final SellerRepository _repository = SellerRepository();

  SellerStatus _status = SellerStatus.loading;
  String? _error;
  String _id = '';
  String _name = '';
  String? _username;
  String? _avatarUrl;
  String? _kota;
  String? _bio;
  bool _isOnline = false;
  SellerStats _stats = const SellerStats();
  List<ProductModel> _products = const [];

  SellerStatus get status => _status;
  String? get error => _error;
  String get id => _id;
  String get name => _name;
  String? get username => _username;
  String? get avatarUrl => _avatarUrl;
  String? get kota => _kota;
  String? get bio => _bio;
  bool get isOnline => _isOnline;
  SellerStats get stats => _stats;
  List<ProductModel> get products => _products;

  /// Muat data penjual dari API. [sellerId] bisa UUID atau username.
  Future<void> load(String sellerId) async {
    _status = SellerStatus.loading;
    _error = null;
    notifyListeners();
    try {
      final data = await _repository.fetchSeller(sellerId);
      _id = data.id;
      _name = data.name;
      _username = data.username;
      _avatarUrl = data.avatarUrl;
      _kota = data.kota;
      _bio = data.bio;
      _isOnline = data.isOnline;
      _stats = data.stats;
      _products = data.products;
      _status = SellerStatus.ready;
    } catch (e) {
      _status = SellerStatus.error;
      _error = e is ApiException ? e.displayMessage : e.toString();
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

}
