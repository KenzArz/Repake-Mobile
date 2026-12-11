import '../core/api_client.dart';
import '../core/api_config.dart';
import '../core/paginated.dart';
import '../models/ProductModel.dart';

/// Payload `GET /api/v1/sellers/{uuid}`.
class SellerProfileData {
  const SellerProfileData({
    required this.id,
    required this.name,
    required this.username,
    required this.avatarUrl,
    required this.kota,
    required this.isOnline,
    required this.products,
    required this.meta,
  });

  final String id;
  final String name;
  final String? username;
  final String? avatarUrl;
  final String? kota;
  final bool isOnline;
  final List<ProductModel> products;
  final Meta meta;

  factory SellerProfileData.fromJson(Map<String, dynamic> json) {
    final data = json['data'] is Map<String, dynamic>
        ? json['data'] as Map<String, dynamic>
        : <String, dynamic>{};

    final user = data['user'] is Map<String, dynamic>
        ? data['user'] as Map<String, dynamic>
        : <String, dynamic>{};

    List<ProductModel> products = const [];
    if (data['products'] is List) {
      products = (data['products'] as List)
          .whereType<Map<String, dynamic>>()
          .map(ProductModel.fromJson)
          .toList();
    }

    final meta = data['meta'] is Map<String, dynamic>
        ? Meta.fromJson(data['meta'] as Map<String, dynamic>)
        : const Meta(currentPage: 1, perPage: 20, total: 0, lastPage: 1);

    return SellerProfileData(
      id: user['id']?.toString() ?? '',
      name: (user['name'] as String?) ?? (user['username'] as String?) ?? '',
      username: user['username'] as String?,
      avatarUrl: user['avatar_url'] != null
          ? ApiConfig.resolveUrl(user['avatar_url'] as String)
          : null,
      kota: user['kota'] as String?,
      isOnline: user['is_online'] == true,
      products: products,
      meta: meta,
    );
  }
}

/// Repository `GET /api/v1/sellers/{uuid}` atau `/sellers/{username}`.
class SellerRepository {
  SellerRepository({ApiClient? client}) : _client = client ?? ApiClient();

  final ApiClient _client;

  Future<SellerProfileData> fetchSeller(String key) async {
    final json = await _client.getData('/api/v1/sellers/$key');
    return SellerProfileData.fromJson(json is Map<String, dynamic>
        ? json
        : <String, dynamic>{});
  }
}
