import '../core/api_config.dart';

class CategoryModel {
  const CategoryModel({
    required this.id,
    required this.name,
    this.iconUrl,
    this.slug,
  });

  final String id;
  final String name;

  /// URL ikon kategori (dari API berupa `.svg` → perlu `flutter_svg`).
  final String? iconUrl;

  /// Slug untuk filtering (mis. `elektronik`).
  final String? slug;

  /// `fromJson` dari kategori Repake v1.
  factory CategoryModel.fromJson(Map<String, dynamic> json) {
    return CategoryModel(
      id: json['id']?.toString() ?? '',
      name: (json['name'] as String?) ?? '',
      slug: json['slug'] as String?,
      iconUrl: json['icon'] != null
          ? ApiConfig.resolveUrl(json['icon'] as String)
          : null,
    );
  }
}