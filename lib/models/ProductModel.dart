import '../core/api_config.dart';

class ProductModel {
  const ProductModel({
    required this.id,
    required this.title,
    required this.price,
    required this.sellerName,
    required this.location,
    required this.createdAt,
    required this.condition,
    this.status = 'Dijual',
    this.imageUrl,
    this.images = const [],
    this.sellerAvatarUrl,
    this.isFavorite = false,
    this.sellerId,
    this.sellerIsOnline = false,
    this.description,
    this.categoryName,
    this.patokanLokasi,
    this.isNegotiable = true,
    this.favoritesCount = 0,
    this.slug,
  });

  final String id;
  final String title;
  final int price;
  final String sellerName;
  final String? sellerAvatarUrl;
  final String? sellerId;
  final bool sellerIsOnline;
  final String location;
  final DateTime createdAt;
  final String condition;
  final String status;

  final String? imageUrl;

  final List<String> images;

  final bool isFavorite;

  /// Deskripsi produk (hanya tersedia pada payload detail).
  final String? description;

  /// Nama kategori (mis. "Elektronik").
  final String? categoryName;

  /// Patokan lokasi (hanya tersedia pada payload detail).
  final String? patokanLokasi;

  /// Bisa ditawar.
  final bool isNegotiable;

  /// Jumlah pengguna yang memfavoritkan.
  final int favoritesCount;

  /// Slug produk untuk tautan publik (`/produk/{slug}?id={id}`).
  final String? slug;

  String? get primaryImage => images.isNotEmpty ? images.first : imageUrl;

  List<String> get galleryImages {
    if (images.isNotEmpty) return images;
    if (imageUrl != null && imageUrl!.isNotEmpty) return [imageUrl!];
    return [];
  }

  ProductModel copyWith({
    String? id,
    String? title,
    int? price,
    String? sellerName,
    String? sellerAvatarUrl,
    String? sellerId,
    bool? sellerIsOnline,
    String? location,
    DateTime? createdAt,
    String? condition,
    String? status,
    String? imageUrl,
    List<String>? images,
    bool? isFavorite,
    String? description,
    String? categoryName,
    String? patokanLokasi,
    bool? isNegotiable,
    int? favoritesCount,
    String? slug,
  }) {
    return ProductModel(
      id: id ?? this.id,
      title: title ?? this.title,
      price: price ?? this.price,
      sellerName: sellerName ?? this.sellerName,
      sellerAvatarUrl: sellerAvatarUrl ?? this.sellerAvatarUrl,
      sellerId: sellerId ?? this.sellerId,
      sellerIsOnline: sellerIsOnline ?? this.sellerIsOnline,
      location: location ?? this.location,
      createdAt: createdAt ?? this.createdAt,
      condition: condition ?? this.condition,
      status: status ?? this.status,
      imageUrl: imageUrl ?? this.imageUrl,
      images: images ?? this.images,
      isFavorite: isFavorite ?? this.isFavorite,
      description: description ?? this.description,
      categoryName: categoryName ?? this.categoryName,
      patokanLokasi: patokanLokasi ?? this.patokanLokasi,
      isNegotiable: isNegotiable ?? this.isNegotiable,
      favoritesCount: favoritesCount ?? this.favoritesCount,
      slug: slug ?? this.slug,
    );
  }

  /// 670000 -> "Rp 670.000"
  String get priceLabel {
    final digits = price.toString().replaceAllMapped(
          RegExp(r'\B(?=(\d{3})+(?!\d))'),
          (_) => '.',
        );
    return 'Rp $digits';
  }

  /// "2 jam lalu", "5 menit lalu", "3 hari lalu"
  String get postedAgo {
    final diff = DateTime.now().difference(createdAt);
    if (diff.inMinutes < 1) return 'Baru saja';
    if (diff.inMinutes < 60) return '${diff.inMinutes} menit lalu';
    if (diff.inHours < 24) return '${diff.inHours} jam lalu';
    return '${diff.inDays} hari lalu';
  }

  /// `fromJson` dari payload produk Repake v1 (listing & home).
  /// Memetakan key Indonesia → field Flutter (`judul→title`, `harga→price`,
  /// `kota→location`, `cover_image_url→imageUrl`).
  factory ProductModel.fromJson(Map<String, dynamic> json) {
    final penjual = json['penjual'];
    Map<String, dynamic> seller = const {};
    if (penjual is Map<String, dynamic>) seller = penjual;

    final harga = json['harga'];
    final cover = json['cover_image_url'];

    // Detail mengirim `images[]`; listing tidak. Ambil url penuh bila ada.
    final imageList = json['images'];
    List<String> images = const [];
    if (imageList is List) {
      images = imageList
          .whereType<Map<String, dynamic>>()
          .map((e) => (e['url'] as String?) ?? '')
          .where((e) => e.isNotEmpty)
          .toList();
    }

    return ProductModel(
      id: json['id']?.toString() ?? '',
      title: (json['judul'] as String?) ?? '',
      price: _toInt(harga),
      sellerName: (seller['name'] as String?) ?? '',
      sellerAvatarUrl: seller['avatar_url'] != null
          ? ApiConfig.resolveUrl(seller['avatar_url'] as String)
          : null,
      sellerId: seller['id']?.toString(),
      sellerIsOnline: seller['is_online'] == true,
      location: (json['kota'] as String?) ?? '',
      createdAt: _toDate(json['created_at']),
      condition: (json['kondisi'] as String?) ?? '',
      status: (json['status_label'] as String?) ?? 'Dijual',
      imageUrl: cover != null ? ApiConfig.resolveUrl(cover as String) : null,
      images: images,
      isFavorite: json['is_favorite'] == true,
      description: json['deskripsi'] as String?,
      isNegotiable: json['is_negotiable'] != false,
      favoritesCount: _toInt(json['favorites_count']),
      categoryName: (json['category'] is Map<String, dynamic>)
          ? (json['category'] as Map<String, dynamic>)['name'] as String?
          : null,
      patokanLokasi: json['patokan_lokasi'] as String?,
      slug: json['slug'] as String?,
    );
  }

  static int _toInt(dynamic value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    if (value is String) {
      final cleaned = value.replaceAll(RegExp(r'[^0-9]'), '');
      return int.tryParse(cleaned) ?? 0;
    }
    return 0;
  }

  static DateTime _toDate(dynamic value) {
    if (value is String) {
      return DateTime.tryParse(value) ?? DateTime.now();
    }
    return DateTime.now();
  }
}
