import 'package:flutter/foundation.dart';

import '../core/api_client.dart';
import '../core/api_config.dart';
import '../core/api_exception.dart';
import '../core/auth_config.dart';
import '../core/session_store.dart';
import '../models/UserModel.dart';
import '../models/UserRole.dart';
import '../services/auth_service.dart';
import 'ProfileController.dart';

/// Controller Autentikasi & Manajemen Peran Pengguna (MVC Architecture).
///
/// Jalur produksi: Google Sign-In → Firebase ID Token → `POST /auth/firebase`
/// → Sanctum Bearer. Jalur dev hanya lewat `--dart-define=DEV_SANCTUM_TOKEN`
/// pada build debug; tidak ada lagi akun palsu.
class AuthController {
  AuthController._();

  static final AuthController instance = AuthController._();

  final ValueNotifier<UserRole> role = ValueNotifier<UserRole>(UserRole.guest);

  final ApiClient _apiClient = ApiClient.shared;

  /// Pesan error terakhir untuk ditampilkan popup login.
  String? lastError;

  bool get isGuest => role.value == UserRole.guest;
  bool get isUser => role.value == UserRole.user;
  bool get isAdmin => role.value == UserRole.admin;

  /// Bootstrap sesi: cek token tersimpan → muat profil → tampilkan role.
  Future<void> bootstrap() async {
    await SessionStore.init();
    final token = SessionStore.token;
    if (token == null || token.isEmpty) {
      role.value = UserRole.guest;
      return;
    }

    _apiClient.setToken(token);
    try {
      final result = await _apiClient.get('/api/v1/me');
      _applyUser(result.dataMap['user']);
    } on ApiException catch (e) {
      if (e.isUnauthorized || e.isForbidden) {
        await _clearSession();
      } else {
        // Offline / server error: pertahankan sesi, jangan paksa logout.
        role.value = UserRole.user;
      }
    } catch (_) {
      role.value = UserRole.user;
    }
  }

  /// Login native Google → Firebase → tukar dengan token Sanctum.
  Future<bool> signInWithGoogle() async {
    lastError = null;
    try {
      final idToken = await AuthService.signInWithGoogle();
      if (idToken == null) return false; // dialog dibatalkan
      return await loginWithFirebase(idToken: idToken);
    } on ApiException catch (e) {
      lastError = e.displayMessage;
      return false;
    } catch (e) {
      lastError = _readableError(e);
      return false;
    }
  }

  /// Login via Firebase ID token (dipakai juga oleh pengujian).
  Future<bool> loginWithFirebase({
    required String idToken,
    String deviceName = 'mobile',
  }) async {
    lastError = null;
    try {
      final result = await _apiClient.post(
        '/api/v1/auth/firebase',
        body: {'id_token': idToken, 'device_name': deviceName},
      );

      final data = result.dataMap;
      final token = data['token'] as String?;
      if (token == null || token.isEmpty) {
        lastError = 'Server tidak mengirim token login.';
        return false;
      }

      await SessionStore.setToken(token);
      _apiClient.setToken(token);

      final user = data['user'];
      if (user is Map<String, dynamic>) {
        _applyUser(user);
      } else {
        await _refreshProfile();
      }
      return true;
    } on ApiException catch (e) {
      lastError = e.displayMessage;
      return false;
    } catch (e) {
      lastError = _readableError(e);
      return false;
    }
  }

  /// Jalur pengembangan: pakai token Sanctum yang sudah ada.
  ///
  /// Hanya aktif pada build debug dengan `--dart-define=DEV_SANCTUM_TOKEN=...`.
  Future<bool> loginWithDevToken() async {
    if (!kDebugMode || !AuthConfig.hasDevToken) {
      lastError = 'Jalur dev tidak aktif.';
      return false;
    }

    final token = AuthConfig.devSanctumToken.trim();
    await SessionStore.init();
    await SessionStore.setToken(token);
    _apiClient.setToken(token);

    try {
      final result = await _apiClient.get('/api/v1/me');
      _applyUser(result.dataMap['user']);
      return true;
    } on ApiException catch (e) {
      lastError = e.displayMessage;
      await _clearSession();
      return false;
    }
  }

  /// Logout: cabut token server, hapus sesi lokal, keluar dari Google.
  Future<void> logout() async {
    try {
      await _apiClient.post('/api/v1/auth/logout');
    } catch (_) {
      // Abaikan error saat logout; tetap hapus sesi lokal.
    }
    await _clearSession();
    await AuthService.signOut();
  }

  Future<void> _refreshProfile() async {
    final result = await _apiClient.get('/api/v1/me');
    _applyUser(result.dataMap['user']);
  }

  Future<void> _clearSession() async {
    await SessionStore.clearToken();
    _apiClient.setToken(null);
    role.value = UserRole.guest;
  }

  /// Sinkronisasi data pengguna + peran dari `UserResource` API.
  void _applyUser(dynamic rawUser) {
    final user = rawUser is Map<String, dynamic>
        ? rawUser
        : <String, dynamic>{};

    final isAdmin = user['is_admin'] == true || user['role'] == 'admin';

    ProfileController.instance.updateUser(UserModel(
      id: user['id']?.toString() ?? '',
      name: (user['name'] as String?) ?? '',
      email: (user['email'] as String?) ?? '',
      phone: (user['phone'] as String?) ?? '',
      location: (user['kota'] as String?) ?? '',
      username: (user['username'] as String?) ?? '',
      bio: (user['bio'] as String?) ?? '',
      avatarUrl: user['avatar_url'] != null
          ? ApiConfig.resolveUrl(user['avatar_url'] as String)
          : null,
    ));

    role.value = isAdmin ? UserRole.admin : UserRole.user;
  }

  String _readableError(Object error) {
    if (error is StateError) return error.message;
    return 'Gagal masuk. Periksa koneksi lalu coba lagi.';
  }
}
