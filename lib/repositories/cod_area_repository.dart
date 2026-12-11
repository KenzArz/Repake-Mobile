import '../core/api_client.dart';
import '../models/CodAreaModel.dart';

/// Repository preset area COD (`GET /api/v1/cod-areas`).
///
/// Daftar berubah sangat jarang, jadi disimpan di memori selama [ttl].
class CodAreaRepository {
  CodAreaRepository({ApiClient? client}) : _client = client ?? ApiClient.shared;

  static const Duration ttl = Duration(minutes: 10);

  final ApiClient _client;

  static List<CodAreaModel>? _cache;
  static DateTime? _cachedAt;

  Future<List<CodAreaModel>> fetchAll({
    String? city,
    bool forceRefresh = false,
  }) async {
    final normalizedCity = city?.trim() ?? '';

    if (normalizedCity.isEmpty &&
        !forceRefresh &&
        _cache != null &&
        _cachedAt != null &&
        DateTime.now().difference(_cachedAt!) < ttl) {
      return _cache!;
    }

    final result = await _client.get(
      '/api/v1/cod-areas',
      query: normalizedCity.isEmpty ? null : {'city': normalizedCity},
    );

    final areas = result.dataList
        .whereType<Map<String, dynamic>>()
        .map(CodAreaModel.fromJson)
        .where((area) => area.id != 0 && area.name.isNotEmpty)
        .toList();

    if (normalizedCity.isEmpty) {
      _cache = areas;
      _cachedAt = DateTime.now();
    }

    return areas;
  }

  /// Fallback kecil bila endpoint belum tersedia / offline.
  static const List<CodAreaModel> fallback = [
    CodAreaModel(id: 1, name: 'Kampus 1 UNSIKA', city: 'Karawang', lat: -6.3236, lng: 107.3065),
    CodAreaModel(id: 2, name: 'Kampus 2 UNSIKA', city: 'Karawang', lat: -6.3298, lng: 107.3112),
    CodAreaModel(id: 3, name: 'Galuh Mas', city: 'Karawang', lat: -6.3269, lng: 107.2896),
    CodAreaModel(id: 4, name: 'Telukjambe', city: 'Karawang', lat: -6.3250, lng: 107.3010),
    CodAreaModel(id: 5, name: 'Klari', city: 'Karawang', lat: -6.3489, lng: 107.3514),
  ];

  static void clearCache() {
    _cache = null;
    _cachedAt = null;
  }
}
