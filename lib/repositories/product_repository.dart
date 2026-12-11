import '../core/api_client.dart';
import '../core/paginated.dart';
import '../models/ProductModel.dart';

/// Statistik singkat seorang penjual (payload detail produk).
class SellerStats {
  const SellerStats({
    this.rating = 0,
    this.reviewsCount = 0,
    this.soldCount = 0,
  });

  final double rating;
  final int reviewsCount;
  final int soldCount;

  factory SellerStats.fromJson(Map<String, dynamic> json) {
    double asDouble(dynamic v) {
      if (v is num) return v.toDouble();
      if (v is String) return double.tryParse(v) ?? 0;
      return 0;
    }

    return SellerStats(
      rating: asDouble(json['rating']),
      reviewsCount: (json['reviews_count'] as num?)?.toInt() ?? 0,
      soldCount: (json['sold_count'] as num?)?.toInt() ?? 0,
    );
  }
}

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
  });

  final ProductModel product;
  final SellerStats sellerStats;
  final ViewerState viewer;
  final List<ProductModel> similar;

  /// `true` bila API mengembalikan kunci `reviews` (versi dengan ulasan).
  final bool hasReviewData;

  factory ProductDetailData.fromJson(Map<String, dynamic> json) {
    final data = json['data'] is Map<String, dynamic>
        ? json['data'] as Map<String, dynamic>
        : <String, dynamic>{};

    final sellerStats = data['seller_stats'] is Map<String, dynamic>
        ? SellerStats.fromJson(data['seller_stats'] as Map<String, dynamic>)
        : const SellerStats();
    final viewer = data['viewer'] is Map<String, dynamic>
        ? ViewerState.fromJson(data['viewer'] as Map<String, dynamic>)
        : const ViewerState();

    List<ProductModel> similar = const [];
    if (data['similar'] is List) {
      similar = (data['similar'] as List)
          .whereType<Map<String, dynamic>>()
          .map(ProductModel.fromJson)
          .toList();
    }

    return ProductDetailData(
      product: ProductModel.fromJson(data),
      sellerStats: sellerStats,
      viewer: viewer,
      similar: similar,
      hasReviewData: data.containsKey('reviews'),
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
  final bool onlyNegotiable;
  final int page;
  final int perPage;

  Map<String, String> toQuery() {
    final q = <String, String>{};
    if (query != null && query!.isNotEmpty) q['q'] = query!;
    if (city != null && city!.isNotEmpty) q['kota'] = city!;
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
  ProductRepository({ApiClient? client}) : _client = client ?? ApiClient();

  final ApiClient _client;

  /// `GET /api/v1/products` (list + filter).
  Future<ProductListing> fetchProducts(ProductFilter filter) async {
    final json = await _client.getData(
      '/api/v1/products',
      query: filter.toQuery(),
    );
    final map = json is Map<String, dynamic> ? json : <String, dynamic>{};
    final items = (map['products'] is List)
        ? (map['products'] as List)
            .whereType<Map<String, dynamic>>()
            .map(ProductModel.fromJson)
            .toList()
        : <ProductModel>[];
    final meta = map['meta'] is Map<String, dynamic>
        ? Meta.fromJson(map['meta'] as Map<String, dynamic>)
        : const Meta(currentPage: 1, perPage: 20, total: 0, lastPage: 1);
    return ProductListing(items: items, meta: meta);
  }

  /// `GET /api/v1/products/{uuid}` — detail lengkap.
  Future<ProductDetailData> fetchProductDetail(String uuid) async {
    final json = await _client.getData('/api/v1/products/$uuid');
    return ProductDetailData.fromJson(json is Map<String, dynamic>
        ? json
        : <String, dynamic>{});
  }

  /// `GET /api/v1/products/suggestions?q=...`.
  Future<List<ProductModel>> fetchSuggestions(String query) async {
    if (query.trim().isEmpty) return const [];
    final json = await _client.getData(
      '/api/v1/products/suggestions',
      query: {'q': query.trim()},
    );
    final data = json is Map<String, dynamic>
        ? (json['data'] is Map<String, dynamic>
            ? json['data'] as Map<String, dynamic>
            : <String, dynamic>{})
        : <String, dynamic>{};
    final list = (data['products'] is List)
        ? (data['products'] as List).whereType<Map<String, dynamic>>()
        : <Map<String, dynamic>>[];
    // Payload suggestions memakai `harga` string terformat & tanpa cover → pakai
    // fallback mapping partial.
    return list.map(ProductModel.fromJson).toList();
  }
}