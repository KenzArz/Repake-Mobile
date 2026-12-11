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
  });

  final List<BannerModel> banners;
  final List<CategoryModel> categories;
  final List<String> conditions;
  final List<ProductModel> nearby;
  final List<ProductModel> latest;

  factory HomePayload.fromJson(Map<String, dynamic> json) {
    final data = json['data'] is Map<String, dynamic>
        ? json['data'] as Map<String, dynamic>
        : <String, dynamic>{};

    List<BannerModel> banners = const [];
    List<CategoryModel> categories = const [];
    List<String> conditions = const [];
    List<ProductModel> nearby = const [];
    List<ProductModel> latest = const [];

    if (data['banners'] is List) {
      banners = (data['banners'] as List)
          .whereType<Map<String, dynamic>>()
          .map(BannerModel.fromJson)
          .toList();
    }
    if (data['categories'] is List) {
      categories = (data['categories'] as List)
          .whereType<Map<String, dynamic>>()
          .map(CategoryModel.fromJson)
          .toList();
    }
    if (data['conditions'] is List) {
      conditions = (data['conditions'] as List).map((e) => '$e').toList();
    }
    if (data['nearby'] is List) {
      nearby = (data['nearby'] as List)
          .whereType<Map<String, dynamic>>()
          .map(ProductModel.fromJson)
          .toList();
    }
    if (data['latest'] is List) {
      latest = (data['latest'] as List)
          .whereType<Map<String, dynamic>>()
          .map(ProductModel.fromJson)
          .toList();
    }

    return HomePayload(
      banners: banners,
      categories: categories,
      conditions: conditions,
      nearby: nearby,
      latest: latest,
    );
  }
}

/// Repository data beranda (consumer `GET /api/v1/home`).
class HomeRepository {
  HomeRepository({ApiClient? client}) : _client = client ?? ApiClient();

  final ApiClient _client;

  Future<HomePayload> fetchHome() async {
    final json = await _client.getData('/api/v1/home');
    if (json is Map<String, dynamic>) {
      return HomePayload.fromJson(json);
    }
    // Bentuk defensif bila `data` kosong (server masih APP_DEBUG / beda versi).
    return const HomePayload(
      banners: [],
      categories: [],
      conditions: [],
      nearby: [],
      latest: [],
    );
  }
}