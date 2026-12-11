import 'package:flutter/material.dart';

import '../core/api_exception.dart';
import '../models/DummyData.dart';
import '../models/ProductModel.dart';
import '../models/ProductReview.dart';
import '../repositories/favorite_repository.dart';
import '../repositories/product_repository.dart';

enum DetailStatus { loading, ready, error }

/// Controller Halaman Detail Produk (MVC).
/// Memuat detail lengkap dari `GET /api/v1/products/{id}` secara async.
class ProductDetailController extends ChangeNotifier {
  ProductDetailController({ProductModel? initialProduct}) {
    _product = initialProduct ?? DummyData.defaultProduct();
    _isFavorite = _product.isFavorite;
    _initImages();
    _initSimilarProducts(const []);
    offerController = TextEditingController(
      text: formatRupiahDigits(_product.price),
    );
  }

  final ProductRepository _repository = ProductRepository();
  final FavoriteRepository _favoriteRepository = FavoriteRepository();

  late ProductModel _product;
  late bool _isFavorite;
  bool _favoriteBusy = false;
  String? _favoriteError;
  DetailStatus _status = DetailStatus.loading;
  String? _error;
  int _selectedImageIndex = 0;
  late List<String> _images;
  List<ProductModel> _similarProducts = const [];
  SellerStats _sellerStats = const SellerStats();
  ViewerState _viewer = const ViewerState();
  ActiveOrderInfo? _activeOrder;
  List<ProductReview> _reviews = const [];

  late final TextEditingController offerController;

  // --- GETTERS ---
  ProductModel get product => _product;
  bool get isFavorite => _isFavorite;
  String? get favoriteError => _favoriteError;
  bool get favoriteBusy => _favoriteBusy;
  DetailStatus get status => _status;
  String? get error => _error;
  int get selectedImageIndex => _selectedImageIndex;
  List<String> get images => _images;
  List<ProductModel> get similarProducts => _similarProducts;
  String get activeImageUrl => _images.isEmpty ? '' : _images[_selectedImageIndex];
  SellerStats get sellerStats => _sellerStats;
  ViewerState get viewer => _viewer;
  ActiveOrderInfo? get activeOrder => _activeOrder;
  List<ProductReview> get reviews => _reviews;
  bool get hasLoaded => _status == DetailStatus.ready;

  // --- INIT ---
  void _initImages() {
    final gallery = _product.galleryImages;
    _images = gallery.isNotEmpty ? List.from(gallery) : [];
  }

  void _initSimilarProducts(List<ProductModel> products) {
    // Jangan tampilkan produk dummy: rekomendasi kosong lebih jujur daripada
    // produk palsu yang tidak bisa dibuka.
    _similarProducts = products;
  }

  /// Muat detail penuh produk dari API.
  Future<void> loadDetail() async {
    if (_product.id.isEmpty) {
      _status = DetailStatus.ready;
      notifyListeners();
      return;
    }
    _status = DetailStatus.loading;
    _error = null;
    notifyListeners();
    try {
      final data = await _repository.fetchProductDetail(_product.id);
      _product = data.product;
      _isFavorite = data.product.isFavorite;
      _sellerStats = data.sellerStats;
      _viewer = data.viewer;
      _activeOrder = data.activeOrder;
      _reviews = data.reviews;
      offerController.text = formatRupiahDigits(data.product.price);
      _initImages();
      _initSimilarProducts(data.similar);
      _selectedImageIndex = 0;
      _status = DetailStatus.ready;
    } catch (e) {
      _status = DetailStatus.error;
      _error = e.toString();
    }
    notifyListeners();
  }

  // --- ACTIONS ---
  /// Toggle favorit pada produk rekomendasi (optimistis + rollback).
  Future<void> toggleSimilarFavorite(ProductModel p) async {
    final index = _similarProducts.indexWhere((item) => item.id == p.id);
    if (index == -1) return;
    _favoriteError = null;
    final previous = _similarProducts[index].isFavorite;
    _similarProducts = [
      for (final item in _similarProducts)
        if (item.id == p.id) item.copyWith(isFavorite: !previous) else item,
    ];
    notifyListeners();

    try {
      final result = await _favoriteRepository.toggle(p.id);
      if (result.isFavorite == previous) {
        _similarProducts = [
          for (final item in _similarProducts)
            if (item.id == p.id) item.copyWith(isFavorite: previous) else item,
        ];
        notifyListeners();
      }
    } on ApiException catch (e) {
      _similarProducts = [
        for (final item in _similarProducts)
          if (item.id == p.id) item.copyWith(isFavorite: previous) else item,
      ];
      _favoriteError = e.displayMessage;
      notifyListeners();
    } catch (_) {
      _similarProducts = [
        for (final item in _similarProducts)
          if (item.id == p.id) item.copyWith(isFavorite: previous) else item,
      ];
      notifyListeners();
    }
  }

  void selectImage(int index) {
    if (index >= 0 && index < _images.length && index != _selectedImageIndex) {
      _selectedImageIndex = index;
      notifyListeners();
    }
  }

  /// Toggle favorit lewat API. Mengembalikan `true` bila berhasil.
  Future<bool> toggleFavorite() async {
    if (_favoriteBusy) return false;
    _favoriteBusy = true;
    _favoriteError = null;
    final previous = _isFavorite;
    _isFavorite = !previous;
    _product = _product.copyWith(isFavorite: _isFavorite);
    notifyListeners();

    try {
      final result = await _favoriteRepository.toggle(_product.id);
      _isFavorite = result.isFavorite;
      _product = _product.copyWith(isFavorite: _isFavorite);
      return true;
    } on ApiException catch (e) {
      _isFavorite = previous;
      _product = _product.copyWith(isFavorite: previous);
      _favoriteError = e.displayMessage;
      return false;
    } catch (_) {
      _isFavorite = previous;
      _product = _product.copyWith(isFavorite: previous);
      _favoriteError = 'Gagal menyimpan favorit. Coba lagi.';
      return false;
    } finally {
      _favoriteBusy = false;
      notifyListeners();
    }
  }

  void setOfferAmount(int amount) {
    offerController.text = formatRupiahDigits(amount);
    notifyListeners();
  }

  String? submitOffer() {
    final cleaned = offerController.text.trim().replaceAll('.', '');
    if (cleaned.isEmpty || int.tryParse(cleaned) == null) return null;
    return '🏷️ Penawaran Rp ${offerController.text.trim()} berhasil diajukan ke ${_product.sellerName}!';
  }

  static String formatRupiahDigits(int number) {
    return number.toString().replaceAllMapped(
          RegExp(r'\B(?=(\d{3})+(?!\d))'),
          (_) => '.',
        );
  }

  @override
  void dispose() {
    offerController.dispose();
    super.dispose();
  }
}