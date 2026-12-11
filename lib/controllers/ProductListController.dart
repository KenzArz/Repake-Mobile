import 'package:flutter/foundation.dart';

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

  String? _query;
  List<String> _categories = const [];
  List<String> _conditions = const [];
  String _sort = 'terbaru';
  String? _city;

  ListStatus get status => _status;
  String? get error => _error;
  List<ProductModel> get items => _items;
  bool get hasMore => _page < _lastPage && _status != ListStatus.error;
  String get sort => _sort;
  String? get city => _city;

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
      final result = await _repository.fetchProducts(ProductFilter(
        query: _query,
        categories: _categories.isEmpty ? null : _categories,
        conditions: _conditions.isEmpty ? null : _conditions,
        sort: _sort,
        city: _city,
        page: page,
      ));
      _page = page;
      _lastPage = result.meta.lastPage;
      _items = append ? [..._items, ...result.items] : result.items;
      _status = ListStatus.ready;
    } catch (e) {
      _status = ListStatus.error;
      _error = e.toString();
    }
    notifyListeners();
  }

  Future<void> refresh() async {
    try {
      final result = await _repository.fetchProducts(ProductFilter(
        query: _query,
        categories: _categories.isEmpty ? null : _categories,
        conditions: _conditions.isEmpty ? null : _conditions,
        sort: _sort,
        city: _city,
        page: 1,
      ));
      _page = 1;
      _lastPage = result.meta.lastPage;
      _items = result.items;
      _status = ListStatus.ready;
      notifyListeners();
    } catch (_) {}
  }

  void setQuery(String q) {
    final normalized = q.trim();
    if (normalized == _query) return;
    _query = normalized.isEmpty ? null : normalized;
    load();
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

  void setSort(String sort) {
    if (sort == _sort) return;
    _sort = sort;
    load();
  }

  void clearFilters() {
    _query = null;
    _categories = const [];
    _conditions = const [];
    _sort = 'terbaru';
    load();
  }
}