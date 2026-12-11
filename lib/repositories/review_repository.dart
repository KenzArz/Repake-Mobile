import '../core/api_client.dart';

/// Repository ulasan pesanan (`/api/v1/orders/{id}/reviews`).
class ReviewRepository {
  ReviewRepository({ApiClient? client}) : _client = client ?? ApiClient.shared;

  final ApiClient _client;

  /// `POST /api/v1/orders/{orderId}/reviews`.
  ///
  /// [rating] wajib 1..5, [komentar] opsional (maks. 500 karakter).
  /// Sukses membalas envelope `{data: ReviewResource, message}`.
  Future<void> createReview({
    required String orderId,
    required int rating,
    String? komentar,
  }) async {
    final comment = komentar?.trim();
    await _client.post(
      '/api/v1/orders/$orderId/reviews',
      body: {
        'rating': rating,
        if (comment != null && comment.isNotEmpty) 'komentar': comment,
      },
    );
  }
}
