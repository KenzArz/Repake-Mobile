import 'dart:async';

import 'package:flutter/foundation.dart';

import '../core/api_exception.dart';
import '../models/ProductModel.dart';
import '../repositories/product_repository.dart';

enum ListStatus { loading, ready, error, loadingMore }

/// Controller daftar/pencarian produk (katalog & hasil filter).
class ProductListController extends ChangeNotifier {
  ProductListController({ProductRepository? repository})
      : _repository = repository ?? ProductRepository();

  final ProductRepository _repository;

  ListStatus _status = ListStatus.loading;
  String? _error;
  List<ProductModel> _items = const [];
  int _page = 1;
  int _lastPage = 1;
  int _total = 0;

  String? _query;
  List<String> _categories = const [];
  List<String> _conditions = const [];
  String _sort = 'terbaru';
  String? _city;
  double? _lat;
  double? _lng;
  double? _radiusKm;
  int? _minPrice;
  int? _maxPrice;
  bool _onlyNegotiable = false;

  Timer? _debounce;

  ListStatus get status => _status;
  String? get error => _error;
  List<ProductModel> get items => _items;
  int get total => _total;
  bool get hasMore => _page < _lastPage && _status != ListStatus.error;
  String get sort => _sort;
  String? get city => _city;
  String? get query => _query;
  List<String> get categories => _categories;
  List<String> get conditions => _conditions;
  int? get minPrice => _minPrice;
  int? get maxPrice => _maxPrice;
  double? get lat => _lat;
  double? get lng => _lng;
  bool get onlyNegotiable => _onlyNegotiable;

  Future<void> load() async {
    _status = ListStatus.loading;
    _error = null;
    notifyListeners();
    await _fetchPage(1, append: false);
  }

  Future<void> loadMore() async {
    if (_page >= _lastPage || _status == ListStatus.loadingMore) return;
    _status = ListStatus.loadingMore;
    notifyListeners();
    await _fetchPage(_page + 1, append: true);
  }

  Future<void> _fetchPage(int page, {required bool append}) async {
    try {
      final result = await _repository.fetchProducts(_filter(page));
      _page = page;
      _lastPage = result.meta.lastPage;
      _total = result.meta.total;
      _items = append ? [..._items, ...result.items] : result.items;
      _status = ListStatus.ready;
    } catch (e) {
      _status = ListStatus.error;
      _error = e is ApiException ? e.displayMessage : e.toString();
    }
    notifyListeners();
  }

  ProductFilter _filter(int page) => ProductFilter(
        query: _query,
        categories: _categories.isEmpty ? null : _categories,
        conditions: _conditions.isEmpty ? null : _conditions,
        minPrice: _minPrice,
        maxPrice: _maxPrice,
        sort: _sort,
        city: _city,
        lat: _lat,
        lng: _lng,
        radiusKm: _radiusKm,
        onlyNegotiable: _onlyNegotiable,
        page: page,
      );

  Future<void> refresh() async {
    try {
      final result = await _repository.fetchProducts(_filter(1));
      _page = 1;
      _lastPage = result.meta.lastPage;
      _total = result.meta.total;
      _items = result.items;
      _status = ListStatus.ready;
      notifyListeners();
    } catch (_) {
      // Biarkan data lama tampil; error ditangani pada load berikutnya.
    }
  }

  /// Debounce 350 ms agar tiap ketikan tidak memicu request.
  void setQuery(String q) {
    final normalized = q.trim();
    if (normalized == _query) return;
    _query = normalized.isEmpty ? null : normalized;
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), load);
  }

  void setCategory(String? slug) {
    final list = (slug == null || slug.isEmpty) ? const <String>[] : [slug];
    if (listEquals(_categories, list)) return;
    _categories = list;
    load();
  }

  void toggleCategory(String slug) {
    if (_categories.contains(slug)) {
      _categories = _categories.where((e) => e != slug).toList();
    } else {
      _categories = [..._categories, slug];
    }
    load();
  }

  void toggleCondition(String condition) {
    if (_conditions.contains(condition)) {
      _conditions = _conditions.where((e) => e != condition).toList();
    } else {
      _conditions = [..._conditions, condition];
    }
    load();
  }

  void setCity(String? city) {
    final normalized = (city == null || city.isEmpty) ? null : city;
    if (normalized == _city) return;
    _city = normalized;
    load();
  }

  /// Set area COD; kirim koordinat agar server memfilter radius.
  void setLocation({
    String? kota,
    double? lat,
    double? lng,
    double? radiusKm,
  }) {
    _city = (kota == null || kota.isEmpty) ? null : kota;
    _lat = lat;
    _lng = lng;
    _radiusKm = radiusKm;
    load();
  }

  void setPriceRange({int? min, int? max}) {
    if (_minPrice == min && _maxPrice == max) return;
    _minPrice = min;
    _maxPrice = max;
    load();
  }

  void setNegotiableOnly(bool value) {
    if (_onlyNegotiable == value) return;
    _onlyNegotiable = value;
    load();
  }

  void setSort(String sort) {
    if (sort == _sort) return;
    _sort = sort;
    load();
  }

  void toggleFavoriteLocal(ProductModel p) {
    _items = [
      for (final item in _items)
        if (item.id == p.id)
          item.copyWith(isFavorite: !item.isFavorite)
        else
          item,
    ];
    notifyListeners();
  }

  void clearFilters() {
    _query = null;
    _categories = const [];
    _conditions = const [];
    _sort = 'terbaru';
    _city = null;
    _lat = null;
    _lng = null;
    _radiusKm = null;
    _minPrice = null;
    _maxPrice = null;
    _onlyNegotiable = false;
    load();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }
}
