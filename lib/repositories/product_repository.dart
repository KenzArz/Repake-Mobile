import 'dart:io';

import 'package:http/http.dart' as http;

import '../core/api_client.dart';
import '../core/paginated.dart';
import '../models/ActiveOrderInfo.dart';
import '../models/ProductModel.dart';
import '../models/ProductReview.dart';
import '../models/SellerStats.dart';

export '../models/ActiveOrderInfo.dart';
export '../models/SellerStats.dart';

/// Bendera yang memengaruhi UI untuk user yang melihat produk ini.
class ViewerState {
  const ViewerState({
    this.isOwner = false,
    this.canReview = false,
    this.hasOrder = false,
  });

  final bool isOwner;
  final bool canReview;
  final bool hasOrder;

  factory ViewerState.fromJson(Map<String, dynamic> json) => ViewerState(
        isOwner: json['is_owner'] == true,
        canReview: json['can_review'] == true,
        hasOrder: json['has_order'] == true,
      );
}

/// Payload `GET /api/v1/products/{uuid}`.
class ProductDetailData {
  const ProductDetailData({
    required this.product,
    required this.sellerStats,
    required this.viewer,
    required this.similar,
    required this.hasReviewData,
    required this.reviews,
    this.activeOrder,
  });

  final ProductModel product;
  final SellerStats sellerStats;
  final ViewerState viewer;
  final List<ProductModel> similar;

  /// Order aktif (menunggu COD) untuk produk ini, bila ada.
  final ActiveOrderInfo? activeOrder;

  /// `true` bila API mengembalikan kunci `reviews` (versi dengan ulasan).
  final bool hasReviewData;

  /// Ulasan pembeli untuk produk ini (maks. 20 dari API).
  final List<ProductReview> reviews;

  factory ProductDetailData.fromJson(Map<String, dynamic> json) {
    final sellerStats = json['seller_stats'] is Map<String, dynamic>
        ? SellerStats.fromJson(json['seller_stats'] as Map<String, dynamic>)
        : const SellerStats();
    final viewer = json['viewer'] is Map<String, dynamic>
        ? ViewerState.fromJson(json['viewer'] as Map<String, dynamic>)
        : const ViewerState();

    List<ProductModel> similar = const [];
    if (json['similar'] is List) {
      similar = (json['similar'] as List)
          .whereType<Map<String, dynamic>>()
          .map(ProductModel.fromJson)
          .toList();
    }

    List<ProductReview> reviews = const [];
    if (json['reviews'] is List) {
      reviews = (json['reviews'] as List)
          .whereType<Map<String, dynamic>>()
          .map(ProductReview.fromJson)
          .toList();
    }

    return ProductDetailData(
      product: ProductModel.fromJson(json),
      sellerStats: sellerStats,
      viewer: viewer,
      similar: similar,
      hasReviewData: json.containsKey('reviews'),
      reviews: reviews,
      activeOrder: json['active_order'] is Map<String, dynamic>
          ? ActiveOrderInfo.fromJson(
              json['active_order'] as Map<String, dynamic>,
            )
          : null,
    );
  }
}

/// Hasil `GET /api/v1/products` (listing + filter).
class ProductListing {
  const ProductListing({required this.items, required this.meta});
  final List<ProductModel> items;
  final Meta meta;
}

/// Filter pencarian produk.
class ProductFilter {
  const ProductFilter({
    this.query,
    this.categories,
    this.conditions,
    this.minPrice,
    this.maxPrice,
    this.sort,
    this.city,
    this.lat,
    this.lng,
    this.radiusKm,
    this.onlyNegotiable = false,
    this.page = 1,
    this.perPage = 20,
  });

  final String? query;
  final List<String>? categories;
  final List<String>? conditions;
  final int? minPrice;
  final int? maxPrice;

  /// `terbaru` | `termurah` | `termahal` | `terdekat`
  final String? sort;
  final String? city;

  /// Koordinat area COD terpilih. Bila diisi, server memfilter radius.
  final double? lat;
  final double? lng;

  /// Radius km (default server 15 km).
  final double? radiusKm;

  final bool onlyNegotiable;
  final int page;
  final int perPage;

  bool get hasLocation => (lat != null && lng != null) || (city?.isNotEmpty ?? false);

  Map<String, String> toQuery() {
    final q = <String, String>{};
    if (query != null && query!.isNotEmpty) q['q'] = query!;
    if (city != null && city!.isNotEmpty) q['kota'] = city!;
    if (lat != null) q['lat'] = '$lat';
    if (lng != null) q['lng'] = '$lng';
    if (radiusKm != null) q['radius'] = '$radiusKm';
    if (minPrice != null) q['min_price'] = '$minPrice';
    if (maxPrice != null) q['max_price'] = '$maxPrice';
    if (sort != null && sort!.isNotEmpty) q['sort'] = sort!;
    if (onlyNegotiable) q['nego'] = '1';
    final cats = categories ?? const [];
    for (var i = 0; i < cats.length; i++) {
      q['kategori[$i]'] = cats[i];
    }
    final conds = conditions ?? const [];
    for (var i = 0; i < conds.length; i++) {
      q['kondisi[$i]'] = conds[i];
    }
    q['page'] = '$page';
    q['per_page'] = '$perPage';
    return q;
  }
}

/// Repository katalog & detail produk (consumer `/api/v1/products`).
class ProductRepository {
  ProductRepository({ApiClient? client}) : _client = client ?? ApiClient.shared;

  final ApiClient _client;

  /// `GET /api/v1/products` (list + filter).
  Future<ProductListing> fetchProducts(ProductFilter filter) async {
    final result = await _client.get(
      '/api/v1/products',
      query: filter.toQuery(),
    );

    final items = result.dataList
        .whereType<Map<String, dynamic>>()
        .map(ProductModel.fromJson)
        .toList();

    final meta = result.meta != null
        ? Meta.fromJson(result.meta!)
        : Meta.singlePage(items.length);

    return ProductListing(items: items, meta: meta);
  }

  /// `GET /api/v1/products/{uuid}` — detail lengkap.
  Future<ProductDetailData> fetchProductDetail(String uuid) async {
    final result = await _client.get('/api/v1/products/$uuid');
    return ProductDetailData.fromJson(result.dataMap);
  }

  /// `GET /api/v1/products/suggestions?q=...`.
  Future<List<ProductModel>> fetchSuggestions(String query) async {
    final normalized = query.trim();
    if (normalized.length < 2) return const [];
    final result = await _client.get(
      '/api/v1/products/suggestions',
      query: {'q': normalized},
    );
    final products = result.dataMap['products'];
    if (products is! List) return const [];
    return products
        .whereType<Map<String, dynamic>>()
        .map(ProductModel.fromJson)
        .toList();
  }

  /// `POST /api/v1/products` — pasang produk baru (multipart).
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
  }) async {
    final result = await _client.multipart(
      '/api/v1/products',
      fields: {
        'judul': judul,
        'category_id': '$categoryId',
        'kondisi': kondisi,
        'harga': '$harga',
        'deskripsi': deskripsi,
        'kota': kota,
        if (patokanLokasi != null && patokanLokasi.isNotEmpty)
          'patokan_lokasi': patokanLokasi,
        if (codPlaceName != null && codPlaceName.isNotEmpty)
          'cod_place_name': codPlaceName,
        if (province != null && province.isNotEmpty) 'province': province,
        if (codLat != null) 'cod_lat': '$codLat',
        if (codLng != null) 'cod_lng': '$codLng',
      },
      files: {
        'images[]': [
          for (final path in imagePaths)
            await http.MultipartFile.fromPath('images[]', path),
        ],
      },
    );

    return ProductDetailData.fromJson(result.dataMap);
  }

  /// `PUT /api/v1/products/{id}` — ubah produk milik sendiri (multipart).
  Future<ProductDetailData> updateProduct({
    required String id,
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
    bool? isNegotiable,
    List<String> newImagePaths = const [],
    List<int> deleteImageIds = const [],
    int? coverImageId,
  }) async {
    final result = await _client.multipart(
      '/api/v1/products/$id',
      method: 'PUT',
      fields: {
        'judul': judul,
        'category_id': '$categoryId',
        'kondisi': kondisi,
        'harga': '$harga',
        'deskripsi': deskripsi,
        'kota': kota,
        if (patokanLokasi != null && patokanLokasi.isNotEmpty)
          'patokan_lokasi': patokanLokasi,
        if (codPlaceName != null && codPlaceName.isNotEmpty)
          'cod_place_name': codPlaceName,
        if (province != null && province.isNotEmpty) 'province': province,
        if (codLat != null) 'cod_lat': '$codLat',
        if (codLng != null) 'cod_lng': '$codLng',
        if (isNegotiable != null) 'is_negotiable': isNegotiable ? '1' : '0',
        if (coverImageId != null) 'cover_image_id': '$coverImageId',
      },
      arrayFields: {
        if (deleteImageIds.isNotEmpty)
          'delete_images': [for (final id in deleteImageIds) '$id'],
      },
      files: {
        'images[]': [
          for (final path in newImagePaths)
            await http.MultipartFile.fromPath('images[]', path),
        ],
      },
    );

    return ProductDetailData.fromJson(result.dataMap);
  }

  /// `DELETE /api/v1/products/{id}` — hapus (soft delete) produk sendiri.
  Future<void> deleteProduct(String id) async {
    await _client.delete('/api/v1/products/$id');
  }

  /// `POST /api/v1/products/{id}/report` — laporkan produk.
  Future<void> reportProduct({
    required String id,
    required String alasan,
    String? keterangan,
    File? bukti,
  }) async {
    await _client.multipart(
      '/api/v1/products/$id/report',
      fields: {
        'alasan': alasan,
        if (keterangan != null && keterangan.isNotEmpty)
          'keterangan': keterangan,
      },
      files: {
        if (bukti != null)
          'bukti': [await http.MultipartFile.fromPath('bukti', bukti.path)],
      },
    );
  }
}
