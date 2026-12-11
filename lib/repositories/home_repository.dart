import '../core/api_client.dart';
import '../models/BannerModel.dart';
import '../models/CategoryModel.dart';
import '../models/ProductModel.dart';

/// Hasil `GET /api/v1/home`.
class HomePayload {
  const HomePayload({
    required this.banners,
    required this.categories,
    required this.conditions,
    required this.nearby,
    required this.latest,
    this.kota,
    this.lat,
    this.lng,
  });

  final List<BannerModel> banners;
  final List<CategoryModel> categories;
  final List<String> conditions;
  final List<ProductModel> nearby;
  final List<ProductModel> latest;

  /// Lokasi yang dipakai server untuk menghitung "dekat kamu".
  final String? kota;
  final double? lat;
  final double? lng;

  factory HomePayload.fromJson(Map<String, dynamic> json) {
    List<T> listOf<T>(dynamic value, T Function(Map<String, dynamic>) map) {
      if (value is! List) return const [];
      return value.whereType<Map<String, dynamic>>().map(map).toList();
    }

    final location = json['location'] is Map<String, dynamic>
        ? json['location'] as Map<String, dynamic>
        : const <String, dynamic>{};

    double? asDouble(dynamic value) {
      if (value is num) return value.toDouble();
      if (value is String) return double.tryParse(value);
      return null;
    }

    return HomePayload(
      banners: listOf(json['banners'], BannerModel.fromJson),
      categories: listOf(json['categories'], CategoryModel.fromJson),
      conditions: json['conditions'] is List
          ? (json['conditions'] as List).map((e) => '$e').toList()
          : const [],
      nearby: listOf(json['nearby'], ProductModel.fromJson),
      latest: listOf(json['latest'], ProductModel.fromJson),
      kota: location['kota'] as String?,
      lat: asDouble(location['lat']),
      lng: asDouble(location['lng']),
    );
  }
}

/// Repository data beranda (consumer `GET /api/v1/home`).
class HomeRepository {
  HomeRepository({ApiClient? client}) : _client = client ?? ApiClient.shared;

  final ApiClient _client;

  Future<HomePayload> fetchHome({
    String? kota,
    double? lat,
    double? lng,
    List<String>? kategori,
  }) async {
    final query = <String, String>{};
    if (kota != null && kota.trim().isNotEmpty) query['kota'] = kota.trim();
    if (lat != null) query['lat'] = '$lat';
    if (lng != null) query['lng'] = '$lng';
    final categories = kategori ?? const <String>[];
    for (var i = 0; i < categories.length; i++) {
      query['kategori[$i]'] = categories[i];
    }

    final result = await _client.get(
      '/api/v1/home',
      query: query.isEmpty ? null : query,
    );
    return HomePayload.fromJson(result.dataMap);
  }
}
