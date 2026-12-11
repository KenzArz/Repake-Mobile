import '../core/api_config.dart';

/// Banner yang tampil di slider beranda.
class BannerModel {
  const BannerModel({
    required this.id,
    required this.title,
    this.imagePath,
    this.altText,
    this.isActive = true,
  });

  final String id;

  /// Judul hanya untuk admin (penanda), tidak tampil ke pengguna.
  final String title;

  /// Lokasi gambar: bisa path file lokal (hasil pilih galeri) atau URL
  /// (https://...). null = belum ada gambar.
  final String? imagePath;

  /// Teks alternatif gambar.
  final String? altText;

  /// true = tampil di beranda, false = disembunyikan.
  final bool isActive;

  /// `fromJson` dari banner Repake v1 (`image_url` relatif → di-resolve).
  factory BannerModel.fromJson(Map<String, dynamic> json) {
    return BannerModel(
      id: json['id']?.toString() ?? '',
      title: (json['title'] as String?) ?? '',
      imagePath: json['image_url'] != null
          ? ApiConfig.resolveUrl(json['image_url'] as String)
          : null,
      altText: json['alt_text'] as String?,
    );
  }

  BannerModel copyWith({String? title, String? imagePath, bool? isActive}) {
    return BannerModel(
      id: id,
      title: title ?? this.title,
      imagePath: imagePath ?? this.imagePath,
      isActive: isActive ?? this.isActive,
    );
  }
}