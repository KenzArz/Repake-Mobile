/// Statistik penjual dari API (`seller_stats`, `stats`, atau `/me.stats`).
class SellerStats {
  const SellerStats({
    this.rating = 0,
    this.reviewsCount = 0,
    this.soldCount = 0,
    this.productsCount = 0,
    this.favoritesCount = 0,
  });

  final double rating;
  final int reviewsCount;
  final int soldCount;
  final int productsCount;
  final int favoritesCount;

  factory SellerStats.fromJson(Map<String, dynamic> json) {
    double asDouble(dynamic value) {
      if (value is num) return value.toDouble();
      if (value is String) return double.tryParse(value) ?? 0;
      return 0;
    }

    int asInt(dynamic value) {
      if (value is num) return value.toInt();
      if (value is String) return int.tryParse(value) ?? 0;
      return 0;
    }

    return SellerStats(
      rating: asDouble(json['rating']),
      reviewsCount: asInt(json['reviews_count']),
      soldCount: asInt(json['sold_count']),
      productsCount: asInt(json['products_count']),
      favoritesCount: asInt(json['favorites_count']),
    );
  }
}
