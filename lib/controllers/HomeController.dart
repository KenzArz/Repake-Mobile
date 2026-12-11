import 'package:flutter/foundation.dart';

import '../core/api_exception.dart';
import '../models/BannerModel.dart';
import '../models/CategoryModel.dart';
import '../models/ProductModel.dart';
import '../repositories/home_repository.dart';
import 'AuthController.dart';
import 'ProfileController.dart';

enum HomeStatus { loading, ready, error }

/// Controller beranda berbasis API (MVC).
/// Mengambil dan mengelola banner, kategori, "dekat kamu", dan "terbaru".
class HomeController extends ChangeNotifier {
  HomeController._();
  static final HomeController instance = HomeController._();

  static const Duration _cacheTtl = Duration(seconds: 60);

  final HomeRepository _repository = HomeRepository();

  HomeStatus _status = HomeStatus.loading;
  String? _error;
  bool _loading = false;
  DateTime? _loadedAt;

  String? _kota;
  double? _lat;
  double? _lng;

  List<BannerModel> _banners = const [];
  List<CategoryModel> _categories = const [];
  List<String> _conditions = const [];
  List<ProductModel> _nearby = const [];
  List<ProductModel> _latest = const [];

  HomeStatus get status => _status;
  bool get isLoading => _loading;
  String? get error => _error;

  String? get kota => _kota;
  double? get lat => _lat;
  double? get lng => _lng;

  List<BannerModel> get banners => _banners;
  List<CategoryModel> get categories => _categories;
  List<String> get conditions => _conditions;
  List<ProductModel> get nearby => _nearby;
  List<ProductModel> get latest => _latest;

  bool get hasData => _banners.isNotEmpty || _latest.isNotEmpty;

  /// Muat (ulang) data beranda dari API.
  ///
  /// Hasil di-cache singkat agar berpindah tab tidak memicu request berulang
  /// (kuota tamu hanya 60/menit).
  Future<void> load({
    bool silent = false,
    bool force = false,
    String? kota,
    double? lat,
    double? lng,
  }) async {
    if (kota != null || lat != null || lng != null) {
      _kota = kota;
      _lat = lat;
      _lng = lng;
    }

    // Seperti website: bila pengguna belum memilih lokasi, pakai kota profil
    // sebagai fallback (`profileFallback: true` di HomeController Laravel).
    if (_kota == null && _lat == null && _lng == null) {
      final profileCity = ProfileController.instance.currentUser.location.trim();
      if (!AuthController.instance.isGuest && profileCity.isNotEmpty) {
        _kota = profileCity;
      }
    }

    if (_loading) return;

    final cached = _loadedAt != null &&
        DateTime.now().difference(_loadedAt!) < _cacheTtl;
    if (cached && !force && hasData) {
      _status = HomeStatus.ready;
      return;
    }

    _loading = true;
    if (!silent) _status = HomeStatus.loading;
    _error = null;
    notifyListeners();

    try {
      final payload = await _repository.fetchHome(
        kota: _kota,
        lat: _lat,
        lng: _lng,
      );
      _banners = payload.banners;
      _categories = payload.categories;
      _conditions = payload.conditions;
      _nearby = payload.nearby;
      _latest = payload.latest;
      _status = HomeStatus.ready;
      _loadedAt = DateTime.now();
    } catch (e) {
      _status = HomeStatus.error;
      _error = e is ApiException ? e.displayMessage : e.toString();
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  /// Ganti area COD lalu muat ulang beranda.
  Future<void> setLocation({String? kota, double? lat, double? lng}) {
    return load(kota: kota, lat: lat, lng: lng, force: true);
  }

  void toggleFavoriteLocal(ProductModel p) {
    List<ProductModel> flip(List<ProductModel> list) => [
          for (final item in list)
            if (item.id == p.id)
              item.copyWith(isFavorite: !item.isFavorite)
            else
              item,
        ];
    _nearby = flip(_nearby);
    _latest = flip(_latest);
    notifyListeners();
  }

  void clearLocation() {
    _kota = null;
    _lat = null;
    _lng = null;
  }
}
