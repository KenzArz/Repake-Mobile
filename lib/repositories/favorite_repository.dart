import '../core/api_client.dart';

/// Hasil `POST /api/v1/favorites/{id}/toggle`.
class FavoriteToggleResult {
  const FavoriteToggleResult({
    required this.isFavorite,
    required this.productId,
    required this.count,
  });

  final bool isFavorite;
  final String productId;

  /// Jumlah produk favorit milik pengguna setelah toggle.
  final int count;

  factory FavoriteToggleResult.fromJson(Map<String, dynamic> json) {
    return FavoriteToggleResult(
      isFavorite: json['is_favorite'] == true,
      productId: json['product_id']?.toString() ?? '',
      count: (json['count'] as num?)?.toInt() ?? 0,
    );
  }
}

/// Repository favorit (`GET /favorites`, `POST /favorites/{id}/toggle`).
class FavoriteRepository {
  FavoriteRepository({ApiClient? client})
      : _client = client ?? ApiClient.shared;

  final ApiClient _client;

  /// `GET /favorites` → `data.products[]`.
  Future<List<dynamic>> fetchAll() async {
    final result = await _client.get('/api/v1/favorites');
    final products = result.dataMap['products'];
    return products is List ? products : const [];
  }

  Future<FavoriteToggleResult> toggle(String productId) async {
    final result = await _client.post('/api/v1/favorites/$productId/toggle');
    return FavoriteToggleResult.fromJson(result.dataMap);
  }
}
