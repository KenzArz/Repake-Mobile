import 'dart:convert';

/// Penanda error dari layer API. Diterjemahkan dari envelope Laravel:
/// sukses `{data, message, meta}`, error `{message, errors{}}`.
class ApiException implements Exception {
  const ApiException(
    this.message, {
    this.statusCode,
    this.errors = const {},
    this.isNetwork = false,
  });

  /// Pesan yang layak ditampilkan ke pengguna.
  final String message;

  /// HTTP status code, atau null bila tidak sampai ke server (network/timeout).
  final int? statusCode;

  /// Field validation errors: `{ field: [pesan, ...] }`.
  final Map<String, dynamic> errors;

  /// `true` bila kegagalan karena tidak ada koneksi/timeout, bukan respons server.
  final bool isNetwork;

  /// Error 401: perlu login ulang.
  bool get isUnauthorized => statusCode == 401;

  /// Error 403: akun dibanned / tidak berhak.
  bool get isForbidden => statusCode == 403;

  /// Error 422: validasi field.
  bool get isValidation => statusCode == 422;

  /// Error throttling (terlalu banyak request).
  bool get isThrottle => statusCode == 429;

  @override
  String toString() => message;
}

/// Mencoba membuat [ApiException] dari body respons (JSON teks).
ApiException parseApiException(
  String body,
  int? statusCode, {
  bool isNetwork = false,
}) {
  if (isNetwork) {
    return ApiException(
      'Tidak ada koneksi. Periksa internetmu lalu coba lagi.',
      isNetwork: true,
    );
  }

  try {
    final decoded = jsonDecode(body);
    if (decoded is Map<String, dynamic>) {
      final message = decoded['message'];
      final msg = message is String && message.isNotEmpty
          ? message
          : 'Terjadi kesalahan. Coba lagi. (${statusCode ?? '-'})';

      final rawErrors = decoded['errors'];
      final errors =
          rawErrors is Map<String, dynamic> ? rawErrors : <String, dynamic>{};

      return ApiException(msg, statusCode: statusCode, errors: errors);
    }
  } catch (_) {
    // Body bukan JSON (mis. HTML firewall) → jatuh ke default.
  }

  return ApiException(
    statusCode == null
        ? 'Server tidak merespons. Coba lagi.'
        : 'Terjadi kesalahan ($statusCode).',
    statusCode: statusCode,
  );
}