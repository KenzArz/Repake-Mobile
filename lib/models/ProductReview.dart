/// Satu ulasan produk dari `GET /api/v1/products/{id}` (`reviews[]`).
class ProductReview {
  const ProductReview({
    required this.id,
    required this.rating,
    this.comment,
    this.reviewerName = '',
    this.reviewerAvatarUrl,
    this.createdAt,
  });

  final String id;
  final int rating;
  final String? comment;
  final String reviewerName;
  final String? reviewerAvatarUrl;
  final DateTime? createdAt;

  factory ProductReview.fromJson(Map<String, dynamic> json) {
    final reviewer = json['reviewer'];
    final reviewerMap =
        reviewer is Map<String, dynamic> ? reviewer : const <String, dynamic>{};

    return ProductReview(
      id: '${json['id'] ?? ''}',
      rating: (json['rating'] as num?)?.toInt() ?? 0,
      comment: (json['komentar'] as String?)?.trim(),
      reviewerName: (reviewerMap['name'] as String?) ?? '',
      reviewerAvatarUrl: reviewerMap['avatar_url'] as String?,
      createdAt: DateTime.tryParse('${json['created_at'] ?? ''}'),
    );
  }
}
