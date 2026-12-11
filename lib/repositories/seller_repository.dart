import '../core/api_client.dart';
import '../core/paginated.dart';
import '../models/ProductModel.dart';
import '../models/SellerStats.dart';

/// Payload `GET /api/v1/sellers/{uuid|username}`.
class SellerProfileData {
  const SellerProfileData({
    required this.id,
    required this.name,
    required this.username,
    required this.avatarUrl,
    required this.kota,
    required this.bio,
    required this.isOnline,
    required this.stats,
    required this.products,
    required this.meta,
  });

  final String id;
  final String name;
  final String? username;
  final String? avatarUrl;
  final String? kota;
  final String? bio;
  final bool isOnline;
  final SellerStats stats;
  final List<ProductModel> products;
  final Meta meta;

  factory SellerProfileData.fromJson(Map<String, dynamic> json) {
    final user = json['user'] is Map<String, dynamic>
        ? json['user'] as Map<String, dynamic>
        : <String, dynamic>{};

    final products = json['products'] is List
        ? (json['products'] as List)
            .whereType<Map<String, dynamic>>()
            .map(ProductModel.fromJson)
            .toList()
        : <ProductModel>[];

    return SellerProfileData(
      id: user['id']?.toString() ?? '',
      name: (user['name'] as String?) ?? (user['username'] as String?) ?? '',
      username: user['username'] as String?,
      avatarUrl: user['avatar_url'] as String?,
      kota: user['kota'] as String?,
      bio: user['bio'] as String?,
      isOnline: user['is_online'] == true,
      stats: json['stats'] is Map<String, dynamic>
          ? SellerStats.fromJson(json['stats'] as Map<String, dynamic>)
          : const SellerStats(),
      products: products,
      meta: Meta.singlePage(products.length),
    );
  }
}

/// Repository `GET /api/v1/sellers/{uuid}` atau `/sellers/{username}`.
class SellerRepository {
  SellerRepository({ApiClient? client}) : _client = client ?? ApiClient.shared;

  final ApiClient _client;

  Future<SellerProfileData> fetchSeller(String key) async {
    final result = await _client.get('/api/v1/sellers/$key');
    return SellerProfileData.fromJson(result.dataMap);
  }
}
