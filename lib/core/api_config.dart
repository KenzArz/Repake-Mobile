/// Konfigurasi base URL API Laravel (RePake).
///
/// Default menunjuk ke production. Untuk pengembangan lokal/emulator bisa
/// di-override via `--dart-define=API_BASE_URL=...`:
///
///   flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8000
///
/// Catatan: jangan akhiri dengan slash `/`.
class ApiConfig {
  ApiConfig._();

  /// Production API RePake.
  static const String baseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'https://repake.dpdns.org',
  );

  /// Semua request ke `/api/*` WAJIB membawa header ini agar Laravel
  /// merespons JSON (bukan 500 "Session store not set").
  static const String acceptJson = 'application/json';

  /// Timeout default per request.
  static const Duration timeout = Duration(seconds: 20);

  /// Timeout untuk unggah multipart (gambar bisa besar).
  static const Duration uploadTimeout = Duration(seconds: 90);

  /// Menyelesaiakan URL media yang dikirim relatif (banner, ikon kategori)
  /// menjadi URL absolut berdasarkan [baseUrl].
  ///
  /// Jika [url] sudah `http(s)://`, dikembalikan apa adanya.
  static String resolveUrl(String url) {
    if (url.startsWith('http://') || url.startsWith('https://')) return url;
    if (url.startsWith('/')) return '$baseUrl$url';
    return '$baseUrl/$url';
  }
}