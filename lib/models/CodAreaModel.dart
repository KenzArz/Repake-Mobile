/// Satu preset area COD dari `GET /api/v1/cod-areas`.
class CodAreaModel {
  const CodAreaModel({
    required this.id,
    required this.name,
    required this.city,
    this.province,
    this.lat,
    this.lng,
  });

  final int id;
  final String name;
  final String city;
  final String? province;
  final double? lat;
  final double? lng;

  /// Label untuk dropdown, mis. "Kampus 1 UNSIKA Telukjambe, Karawang".
  String get label => city.isEmpty ? name : '$name, $city';

  bool get hasCoordinates => lat != null && lng != null;

  factory CodAreaModel.fromJson(Map<String, dynamic> json) {
    double? asDouble(dynamic value) {
      if (value is num) return value.toDouble();
      if (value is String) return double.tryParse(value);
      return null;
    }

    int asInt(dynamic value) {
      if (value is num) return value.toInt();
      if (value is String) return int.tryParse(value) ?? 0;
      return 0;
    }

    return CodAreaModel(
      id: asInt(json['id']),
      name: (json['name'] as String?) ?? '',
      city: (json['city'] as String?) ?? '',
      province: json['province'] as String?,
      lat: asDouble(json['lat']),
      lng: asDouble(json['lng']),
    );
  }
}
