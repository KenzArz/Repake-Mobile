import 'dart:convert';

/// Penanda error dari layer API. Diterjemahkan dari envelope Laravel:
/// sukses `{data, message, meta}`, error `{message, errors{}}`.
class ApiException implements Exception {
  const ApiException(
    this.message, {
    this.statusCode,
    this.errors = const {},
    this.isNetwork = false,
    this.retryAfterSeconds,
  });

  /// Pesan yang layak ditampilkan ke pengguna.
  final String message;

  /// HTTP status code, atau null bila tidak sampai ke server (network/timeout).
  final int? statusCode;

  /// Field validation errors: `{ field: [pesan, ...] }`.
  final Map<String, dynamic> errors;

  /// `true` bila kegagalan karena tidak ada koneksi/timeout, bukan respons server.
  final bool isNetwork;

  /// Nilai header `Retry-After` (detik) saat server membalas 429.
  final int? retryAfterSeconds;

  /// Error 401: perlu login ulang.
  bool get isUnauthorized => statusCode == 401;

  /// Error 403: akun dibanned / tidak berhak.
  bool get isForbidden => statusCode == 403;

  /// Error 404: data tidak ditemukan (pesan server kadang kosong).
  bool get isNotFound => statusCode == 404;

  /// Error 422: validasi field.
  bool get isValidation => statusCode == 422;

  /// Error throttling (terlalu banyak request).
  bool get isThrottle => statusCode == 429;

  /// Error 5xx: kegagalan server, bukan kesalahan pengguna.
  bool get isServerError => statusCode != null && statusCode! >= 500;

  /// Pesan siap tampil, termasuk hitungan mundur saat kena throttle.
  String get displayMessage {
    if (isThrottle && retryAfterSeconds != null && retryAfterSeconds! > 0) {
      return 'Terlalu banyak permintaan. Coba lagi dalam '
          '${retryAfterSeconds!} detik.';
    }
    if (message.trim().isEmpty) {
      return isNotFound
          ? 'Data tidak ditemukan.'
          : 'Terjadi kesalahan. Coba lagi.';
    }
    return message;
  }

  @override
  String toString() => displayMessage;
}

/// Mencoba membuat [ApiException] dari body respons (JSON teks).
ApiException parseApiException(
  String body,
  int? statusCode, {
  bool isNetwork = false,
  int? retryAfterSeconds,
}) {
  if (isNetwork) {
    return const ApiException(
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
          : _fallbackMessage(statusCode);

      final rawErrors = decoded['errors'];
      final errors =
          rawErrors is Map<String, dynamic> ? rawErrors : <String, dynamic>{};

      return ApiException(
        msg,
        statusCode: statusCode,
        errors: errors,
        retryAfterSeconds: retryAfterSeconds,
      );
    }
  } catch (_) {
    // Body bukan JSON (mis. HTML firewall) → jatuh ke default.
  }

  return ApiException(
    _fallbackMessage(statusCode),
    statusCode: statusCode,
    retryAfterSeconds: retryAfterSeconds,
  );
}

String _fallbackMessage(int? statusCode) {
  if (statusCode == null) return 'Server tidak merespons. Coba lagi.';
  if (statusCode == 429) return 'Terlalu banyak permintaan. Coba lagi sebentar.';
  if (statusCode == 401) return 'Sesi berakhir. Silakan masuk lagi.';
  if (statusCode == 403) return 'Kamu tidak punya akses ke data ini.';
  if (statusCode == 404) return 'Data tidak ditemukan.';
  if (statusCode >= 500) return 'Server sedang bermasalah. Coba lagi nanti.';
  return 'Terjadi kesalahan ($statusCode).';
}
