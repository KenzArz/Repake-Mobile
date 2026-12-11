import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import 'api_config.dart';
import 'api_exception.dart';
import 'session_store.dart';

/// Envelope respons API RePake: `{data, message, meta}`.
class ApiResult {
  const ApiResult({this.data, this.message = '', this.meta});

  final dynamic data;
  final String message;
  final Map<String, dynamic>? meta;

  Map<String, dynamic> get dataMap =>
      data is Map<String, dynamic> ? data as Map<String, dynamic> : const {};

  List<dynamic> get dataList => data is List ? data as List : const [];
}

/// Pembungkus tipis di sekitar `package:http` khusus REST API RePake.
///
/// Bertanggung jawab untuk:
/// - selalu mengirim `Accept: application/json` (mencegah 500 "Session store");
/// - menyertakan Sanctum Bearer token dari [SessionStore] pada semua instance;
/// - membaca envelope `{data, message, meta}` utuh (termasuk `meta` paginasi);
/// - menerjemahkan kegagalan network/timeout/429 menjadi [ApiException].
class ApiClient {
  ApiClient({http.Client? client, String? Function()? tokenProvider})
      : _client = client ?? http.Client(),
        _tokenProvider = tokenProvider ?? (() => SessionStore.token);

  /// Instance bersama untuk seluruh repository. Token dibaca dari sesi,
  /// sehingga login/logout langsung berlaku tanpa wiring ulang.
  static final ApiClient shared = ApiClient();

  final http.Client _client;
  final String? Function() _tokenProvider;

  /// Token override (dipakai saat bootstrap sebelum [SessionStore] siap).
  String? _overrideToken;

  String? get token {
    final value = _overrideToken ?? _tokenProvider();
    return (value != null && value.isNotEmpty) ? value : null;
  }

  /// Set/clear Sanctum bearer token. `null` kembali membaca dari sesi.
  void setToken(String? token) => _overrideToken = token;

  Map<String, String> get _headers => {
        'Accept': ApiConfig.acceptJson,
        if (token != null) 'Authorization': 'Bearer ${token!}',
      };

  Map<String, String> get _jsonHeaders => {
        ..._headers,
        'Content-Type': 'application/json; charset=utf-8',
      };

  /// GET dan kembalikan envelope lengkap.
  Future<ApiResult> get(String path, {Map<String, String>? query}) {
    return _guard(() => _client.get(_uri(path, query), headers: _headers));
  }

  /// POST JSON dan kembalikan envelope lengkap.
  Future<ApiResult> post(
    String path, {
    Object? body,
    Map<String, String>? query,
  }) {
    return _guard(() => _client.post(
          _uri(path, query),
          headers: _jsonHeaders,
          body: jsonEncode(body ?? const <String, dynamic>{}),
        ));
  }

  /// PATCH JSON dan kembalikan envelope lengkap.
  Future<ApiResult> patch(String path, {Object? body}) {
    return _guard(() => _client.patch(
          _uri(path, null),
          headers: _jsonHeaders,
          body: jsonEncode(body ?? const <String, dynamic>{}),
        ));
  }

  /// PUT JSON dan kembalikan envelope lengkap.
  Future<ApiResult> put(String path, {Object? body}) {
    return _guard(() => _client.put(
          _uri(path, null),
          headers: _jsonHeaders,
          body: jsonEncode(body ?? const <String, dynamic>{}),
        ));
  }

  /// DELETE dan kembalikan envelope lengkap.
  Future<ApiResult> delete(String path, {Object? body}) {
    return _guard(() => _client.delete(
          _uri(path, null),
          headers: _jsonHeaders,
          body: body == null ? null : jsonEncode(body),
        ));
  }

  /// Multipart (unggah gambar/produk/avatar).
  ///
  /// [arrayFields] mengirim key berulang berakhiran `[]`, mis.
  /// `delete_images[]=id1&delete_images[]=id2`.
  Future<ApiResult> multipart(
    String path, {
    String method = 'POST',
    Map<String, String> fields = const {},
    Map<String, List<String>> arrayFields = const {},
    Map<String, List<http.MultipartFile>> files = const {},
  }) async {
    // PHP hanya mem-parsing body multipart untuk POST. Untuk PATCH/PUT
    // multipart, kirim POST + `_method` (method spoofing Laravel) agar
    // field tetap terbaca server.
    final upper = method.toUpperCase();
    final spoofed = upper != 'POST';

    final request = http.MultipartRequest(
      spoofed ? 'POST' : upper,
      _uri(path, null),
    )
      ..headers.addAll(_headers)
      ..fields.addAll(fields);

    if (spoofed) request.fields['_method'] = upper;

    arrayFields.forEach((key, values) {
      for (final value in values) {
        request.fields['$key[]'] = value;
      }
    });

    files.forEach((key, list) => request.files.addAll(list));

    return _guard(
      () async {
        final streamed = await _client.send(request);
        return http.Response.fromStream(streamed);
      },
      timeout: ApiConfig.uploadTimeout,
    );
  }

  /// GET biasa, mengembalikan isi `data` dari envelope.
  Future<dynamic> getData(String path, {Map<String, String>? query}) async {
    final result = await get(path, query: query);
    return result.data;
  }

  /// POST JSON, mengembalikan isi `data` dari envelope.
  Future<dynamic> postData(
    String path, {
    Map<String, dynamic>? body,
    Map<String, String>? query,
  }) async {
    final result = await post(path, body: body, query: query);
    return result.data;
  }

  Future<ApiResult> _guard(
    Future<http.Response> Function() run, {
    Duration? timeout,
  }) async {
    try {
      final response = await run().timeout(timeout ?? ApiConfig.timeout);
      return _decode(response);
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

  /// Membangun URI lengkap dari [path] + query.
  Uri _uri(String path, Map<String, String>? query) {
    final joined = path.startsWith('/') ? path : '/$path';
    final uri = Uri.parse('${ApiConfig.baseUrl}$joined');
    if (query == null || query.isEmpty) return uri;
    return uri.replace(
      queryParameters: {...uri.queryParameters, ...query},
    );
  }

  /// Interpretasi respons: 2xx → envelope; selainnya → [ApiException].
  ApiResult _decode(http.Response response) {
    final status = response.statusCode;
    final body = utf8.decode(response.bodyBytes, allowMalformed: true);

    if (status >= 200 && status < 300) {
      if (body.isEmpty) return const ApiResult();
      try {
        final decoded = jsonDecode(body);
        if (decoded is Map<String, dynamic>) {
          final rawMeta = decoded['meta'];
          return ApiResult(
            data: decoded['data'],
            message: decoded['message']?.toString() ?? '',
            meta: rawMeta is Map<String, dynamic> ? rawMeta : null,
          );
        }
        return ApiResult(data: decoded);
      } catch (_) {
        return ApiResult(data: body);
      }
    }

    throw parseApiException(
      body,
      status,
      retryAfterSeconds: int.tryParse(response.headers['retry-after'] ?? ''),
    );
  }

  void dispose() => _client.close();
}
