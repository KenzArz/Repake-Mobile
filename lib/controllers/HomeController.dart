import 'package:flutter/foundation.dart';

import '../models/BannerModel.dart';
import '../models/CategoryModel.dart';
import '../models/ProductModel.dart';
import '../repositories/home_repository.dart';

enum HomeStatus { loading, ready, error }

/// Controller beranda berbasis API (MVC).
/// Mengambil dan mengelola banner, kategori, "dekat kamu", dan "terbaru".
class HomeController extends ChangeNotifier {
  HomeController._();
  static final HomeController instance = HomeController._();

  final HomeRepository _repository = HomeRepository();

  HomeStatus _status = HomeStatus.loading;
  String? _error;
  bool _loading = false;

  List<BannerModel> _banners = const [];
  List<CategoryModel> _categories = const [];
  List<String> _conditions = const [];
  List<ProductModel> _nearby = const [];
  List<ProductModel> _latest = const [];

  HomeStatus get status => _status;
  bool get isLoading => _loading;
  String? get error => _error;

  List<BannerModel> get banners => _banners;
  List<CategoryModel> get categories => _categories;
  List<String> get conditions => _conditions;
  List<ProductModel> get nearby => _nearby;
  List<ProductModel> get latest => _latest;

  bool get hasData => _banners.isNotEmpty || _latest.isNotEmpty;

  /// Muat (ulang) data beranda dari API.
  Future<void> load({bool silent = false}) async {
    if (_loading) return;
    _loading = true;
    if (!silent) _status = HomeStatus.loading;
    _error = null;
    notifyListeners();

    try {
      final payload = await _repository.fetchHome();
      _banners = payload.banners;
      _categories = payload.categories;
      _conditions = payload.conditions;
      _nearby = payload.nearby;
      _latest = payload.latest;
      _status = HomeStatus.ready;
    } catch (e) {
      _status = HomeStatus.error;
      _error = e.toString();
    } finally {
      _loading = false;
      notifyListeners();
    }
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
}