import 'package:flutter/foundation.dart';

import '../core/api_exception.dart';
import '../models/CategoryModel.dart';
import '../models/CodAreaModel.dart';
import '../repositories/category_repository.dart';
import '../repositories/cod_area_repository.dart';
import '../repositories/product_repository.dart';

/// Status pemuatan daftar kategori pada form "Jual Produk".
enum CategoryLoadStatus { loading, ready, error }

/// Controller form "Jual Produk".
///
/// Menangani pemuatan kategori & area COD dari API, serta meneruskan payload
/// produk ke [ProductRepository]. State form (teks, gambar) tetap di layar.
class AddProductController extends ChangeNotifier {
  AddProductController({
    CategoryRepository? categoryRepository,
    CodAreaRepository? codAreaRepository,
    ProductRepository? productRepository,
  })  : _categoryRepository = categoryRepository ?? CategoryRepository(),
        _codAreaRepository = codAreaRepository ?? CodAreaRepository(),
        _productRepository = productRepository ?? ProductRepository();

  final CategoryRepository _categoryRepository;
  final CodAreaRepository _codAreaRepository;
  final ProductRepository _productRepository;

  bool _disposed = false;

  CategoryLoadStatus _categoryStatus = CategoryLoadStatus.loading;
  String? _categoryError;
  List<CategoryModel> _categories = const [];

  bool _isLoadingAreas = true;
  List<CodAreaModel> _codAreas = CodAreaRepository.fallback;

  CategoryLoadStatus get categoryStatus => _categoryStatus;
  String? get categoryError => _categoryError;
  List<CategoryModel> get categories => _categories;

  bool get isLoadingAreas => _isLoadingAreas;
  List<CodAreaModel> get codAreas => _codAreas;

  /// Muat kategori dan area COD sekaligus.
  Future<void> load() async {
    await Future.wait([
      loadCategories(),
      loadCodAreas(),
    ]);
  }

  /// `GET /api/v1/categories`. Gagal → status error + pesan untuk retry.
  Future<void> loadCategories({bool forceRefresh = false}) async {
    _categoryStatus = CategoryLoadStatus.loading;
    _categoryError = null;
    _notify();

    try {
      final categories =
          await _categoryRepository.fetchAll(forceRefresh: forceRefresh);
      _categories = categories;
      if (categories.isEmpty) {
        _categoryStatus = CategoryLoadStatus.error;
        _categoryError = 'Belum ada kategori yang tersedia.';
      } else {
        _categoryStatus = CategoryLoadStatus.ready;
      }
    } on ApiException catch (e) {
      _categoryStatus = CategoryLoadStatus.error;
      _categoryError = e.displayMessage;
    } catch (_) {
      _categoryStatus = CategoryLoadStatus.error;
      _categoryError = 'Gagal memuat kategori. Coba lagi.';
    }

    _notify();
  }

  /// `GET /api/v1/cod-areas`; fallback ke preset lokal bila gagal.
  Future<void> loadCodAreas() async {
    _isLoadingAreas = true;
    _notify();

    try {
      final areas = await _codAreaRepository.fetchAll();
      _codAreas = areas.isEmpty ? CodAreaRepository.fallback : areas;
    } catch (_) {
      _codAreas = CodAreaRepository.fallback;
    }

    _isLoadingAreas = false;
    _notify();
  }

  /// `POST /api/v1/products` (multipart). Melempar [ApiException] ke layar.
  Future<ProductDetailData> createProduct({
    required String judul,
    required int categoryId,
    required String kondisi,
    required int harga,
    required String deskripsi,
    required String kota,
    String? patokanLokasi,
    String? codPlaceName,
    String? province,
    double? codLat,
    double? codLng,
    List<String> imagePaths = const [],
  }) {
    return _productRepository.createProduct(
      judul: judul,
      categoryId: categoryId,
      kondisi: kondisi,
      harga: harga,
      deskripsi: deskripsi,
      kota: kota,
      patokanLokasi: patokanLokasi,
      codPlaceName: codPlaceName,
      province: province,
      codLat: codLat,
      codLng: codLng,
      imagePaths: imagePaths,
    );
  }

  /// `PUT /api/v1/products/{id}` (multipart). Melempar [ApiException] ke layar.
  ///
  /// Mode edit hanya menambah gambar baru; gambar lama tetap di server
  /// (tidak ada `delete_images` dari layar ini).
  Future<ProductDetailData> updateProduct({
    required String productId,
    required String judul,
    required int categoryId,
    required String kondisi,
    required int harga,
    required String deskripsi,
    required String kota,
    String? patokanLokasi,
    String? codPlaceName,
    String? province,
    double? codLat,
    double? codLng,
    List<String> newImagePaths = const [],
  }) {
    return _productRepository.updateProduct(
      id: productId,
      judul: judul,
      categoryId: categoryId,
      kondisi: kondisi,
      harga: harga,
      deskripsi: deskripsi,
      kota: kota,
      patokanLokasi: patokanLokasi,
      codPlaceName: codPlaceName,
      province: province,
      codLat: codLat,
      codLng: codLng,
      newImagePaths: newImagePaths,
    );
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
