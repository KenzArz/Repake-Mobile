import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import 'api_config.dart';
import 'api_exception.dart';

/// Dokumen yang isinya masih Kosong / belum ada datanya.
/// Pembungkus tipis di sekitar `package:http` khusus REST API RePake.
///
/// Bertanggung jawab untuk:
/// - selalu mengirim `Accept: application/json` (mencegah 500 "Session store");
/// - menyertakan Sanctum Bearer token bila tersedia;
/// - membaca envelope `{data, message, meta}` dan menormalkan error;
/// - menerjemahkan kegagalan network/timeout menjadi [ApiException].
class ApiClient {
  ApiClient({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  String? _token;

  /// Set/clear Sanctum bearer token.
  void setToken(String? token) => _token = token;

  Map<String, String> get _headers => {
        'Accept': ApiConfig.acceptJson,
        if (_token != null && _token!.isNotEmpty)
          'Authorization': 'Bearer $_token',
      };

  /// GET biasa, mengembalikan isi `data` dari envelope.
  Future<dynamic> getData(String path, {Map<String, String>? query}) async {
    final uri = _uri(path, query);
    try {
      final res = await _client
          .get(uri, headers: _headers)
          .timeout(ApiConfig.timeout);
      return _decode(res);
    } on TimeoutException {
      throw const ApiException(
        'Koneksi terlalu lambat. Coba lagi.',
        isNetwork: true,
      );
    } on http.ClientException {
      throw const ApiException(
        'Tidak dapat terhubung ke server.',
        isNetwork: true,
      );
    }
  }

  /// POST dengan JSON body, mengembalikan isi `data` dari envelope.
  Future<dynamic> postData(
    String path, {
    Map<String, dynamic>? body,
    Map<String, String>? query,
  }) async {
    final uri = _uri(path, query);
    try {
      final res = await _client
          .post(
            uri,
            headers: {..._headers, 'Content-Type': 'application/json'},
            body: jsonEncode(body ?? const {}),
          )
          .timeout(ApiConfig.timeout);
      return _decode(res);
    } on TimeoutException {
      throw const ApiException(
        'Koneksi terlalu lambat. Coba lagi.',
        isNetwork: true,
      );
    } on http.ClientException {
      throw const ApiException(
        'Tidak dapat terhubung ke server.',
        isNetwork: true,
      );
    }
  }

  /// Membangun URI lengkap dari [path] + query, memastikan prefix `/api/v1`.
  Uri _uri(String path, Map<String, String>? query) {
    final base = ApiConfig.baseUrl;
    final joined = path.startsWith('/') ? path : '/$path';
    final full = joined.startsWith('/api/') ? '$base$joined' : '$base$joined';
    return Uri.parse(full).replace(queryParameters: query);
  }

  /// Interpretasi respons: 2xx → ambil `data`; selainnya → lemparkan
  /// [ApiException]. Menoleransi bentuk body debug Laravel bila server
  /// masih `APP_DEBUG=true` (tanpa key `data`).
  dynamic _decode(http.Response res) {
    final status = res.statusCode;
    if (status >= 200 && status < 300) {
      return _extractData(res);
    }
    throw parseApiException(res.body, status);
  }

  /// Mengambil `data` dari envelope; jika body tidak punya `data`
  /// (mis. `DELETE`/logout tanpa isi), kembalikan null namun tetap
  /// telusuri `message`.
  dynamic _extractData(http.Response res) {
    if (res.body.isEmpty) return null;
    try {
      final decoded = jsonDecode(res.body);
      if (decoded is Map<String, dynamic>) {
        return decoded['data'];
      }
      return decoded;
    } catch (_) {
      return res.body;
    }
  }

  void dispose() => _client.close();
}