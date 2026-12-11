import '../core/api_client.dart';
import '../models/CategoryModel.dart';

/// Repository kategori (`GET /api/v1/categories`).
class CategoryRepository {
  CategoryRepository({ApiClient? client}) : _client = client ?? ApiClient.shared;

  final ApiClient _client;

  static List<CategoryModel>? _cache;

  Future<List<CategoryModel>> fetchAll({bool forceRefresh = false}) async {
    if (!forceRefresh && _cache != null) return _cache!;

    final result = await _client.get('/api/v1/categories');
    final categories = result.dataList
        .whereType<Map<String, dynamic>>()
        .map(CategoryModel.fromJson)
        .where((c) => c.id.isNotEmpty && c.name.isNotEmpty)
        .toList();

    _cache = categories;
    return categories;
  }

  static void clearCache() => _cache = null;
}
