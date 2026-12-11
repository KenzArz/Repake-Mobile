import 'package:flutter/material.dart';

import '../models/DummyData.dart';
import '../models/ProductModel.dart';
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

  late ProductModel _product;
  late bool _isFavorite;
  DetailStatus _status = DetailStatus.loading;
  String? _error;
  int _selectedImageIndex = 0;
  late List<String> _images;
  List<ProductModel> _similarProducts = const [];
  SellerStats _sellerStats = const SellerStats();
  ViewerState _viewer = const ViewerState();

  late final TextEditingController offerController;

  // --- GETTERS ---
  ProductModel get product => _product;
  bool get isFavorite => _isFavorite;
  DetailStatus get status => _status;
  String? get error => _error;
  int get selectedImageIndex => _selectedImageIndex;
  List<String> get images => _images;
  List<ProductModel> get similarProducts => _similarProducts;
  String get activeImageUrl => _images.isEmpty ? '' : _images[_selectedImageIndex];
  SellerStats get sellerStats => _sellerStats;
  ViewerState get viewer => _viewer;
  bool get hasLoaded => _status == DetailStatus.ready;

  // --- INIT ---
  void _initImages() {
    final gallery = _product.galleryImages;
    _images = gallery.isNotEmpty ? List.from(gallery) : [];
  }

  void _initSimilarProducts(List<ProductModel> products) {
    _similarProducts = products.isNotEmpty
        ? products
        : DummyData.products.take(4).map((p) => p.copyWith(id: 'sim_${p.id}')).toList();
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
  void selectImage(int index) {
    if (index >= 0 && index < _images.length && index != _selectedImageIndex) {
      _selectedImageIndex = index;
      notifyListeners();
    }
  }

  void toggleFavorite() {
    _isFavorite = !_isFavorite;
    _product = _product.copyWith(isFavorite: _isFavorite);
    notifyListeners();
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