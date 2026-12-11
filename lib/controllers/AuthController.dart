import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../core/api_client.dart';
import '../core/api_config.dart';
import '../core/session_store.dart';
import '../models/UserModel.dart';
import '../models/UserRole.dart';
import 'ProfileController.dart';

/// Controller Autentikasi & Manajemen Peran Pengguna (MVC Architecture).
///
/// Mendukung 3 peran:
/// - [UserRole.guest]: Tamu yang belum masuk
/// - [UserRole.user]: Mahasiswa yang sudah login
/// - [UserRole.admin]: Administrator
///
/// Jalur produksi: Firebase ID Token → POST /auth/firebase → Sanctum Bearer.
/// Jalur dev: login simulasi langsung (fallback).
class AuthController {
  AuthController._();

  static final AuthController instance = AuthController._();

  final ValueNotifier<UserRole> role = ValueNotifier<UserRole>(UserRole.guest);

  final ApiClient _apiClient = ApiClient();

  bool get isGuest => role.value == UserRole.guest;
  bool get isUser => role.value == UserRole.user;
  bool get isAdmin => role.value == UserRole.admin;

  /// Bootstrap sesi: cek token tersimpan → tampilkan role.
  Future<void> bootstrap() async {
    await SessionStore.init();
    final token = SessionStore.token;
    if (token != null && token.isNotEmpty) {
      _apiClient.setToken(token);
      try {
        final data = await _apiClient.getData('/api/v1/me');
        final json = data is Map<String, dynamic> ? data : <String, dynamic>{};
        _syncUserFromApi(json);
        role.value = UserRole.user;
      } catch (e) {
        // Token invalid / expired → clear & guest.
        await SessionStore.clearToken();
        _apiClient.setToken(null);
        role.value = UserRole.guest;
      }
    } else {
      role.value = UserRole.guest;
    }
  }

  /// Login via Firebase ID token.
  ///
  /// [idToken] adalah Firebase ID Token yang diperoleh via
  /// `firebase_auth.currentUser.getIdToken()`.
  /// [deviceName] opsional.
  Future<bool> loginWithFirebase({
    required String idToken,
    String deviceName = 'mobile',
  }) async {
    try {
      final res = await http.post(
        Uri.parse('${ApiConfig.baseUrl}/api/v1/auth/firebase'),
        headers: {'Accept': ApiConfig.acceptJson, 'Content-Type': 'application/json'},
        body: jsonEncode({'id_token': idToken, 'device_name': deviceName}),
      );

      if (res.statusCode >= 200 && res.statusCode < 300) {
        final body = jsonDecode(res.body);
        final map = body is Map<String, dynamic> ? body : <String, dynamic>{};
        final data = map['data'];

        if (data is Map<String, dynamic>) {
          final token = data['token'] as String?;
          if (token != null && token.isNotEmpty) {
            await SessionStore.setToken(token);
            _apiClient.setToken(token);
            // Fetch user profile
            try {
              final profile = await _apiClient.getData('/api/v1/me');
              final profileMap = profile is Map<String, dynamic>
                  ? profile
                  : <String, dynamic>{};
              _syncUserFromApi(profileMap);
              role.value = UserRole.user;
            } catch (_) {
              role.value = UserRole.user;
            }
            return true;
          }
        }
      }
      return false;
    } catch (_) {
      return false;
    }
  }

  /// Login dev (simulasi) — hanya untuk testing tanpa Firebase.
  void loginAsUserDev({
    String name = 'Midou_kun',
    String email = 'midou.kun@student.unsika.ac.id',
  }) {
    role.value = UserRole.user;
    ProfileController.instance.updateUser(
      UserModel.defaultUser().copyWith(name: name, email: email),
    );
  }

  void loginAsAdminDev({
    String name = 'Admin RePake',
    String email = 'admin@unsika.ac.id',
  }) {
    role.value = UserRole.admin;
    ProfileController.instance.updateUser(
      UserModel.defaultAdmin().copyWith(name: name, email: email),
    );
  }

  /// Logout: hapus token & kembalikan ke guest.
  Future<void> logout() async {
    try {
      await _apiClient.postData('/api/v1/auth/logout');
    } catch (_) {
      // Abaikan error saat logout; tetap hapus local.
    }
    await SessionStore.clearToken();
    _apiClient.setToken(null);
    role.value = UserRole.guest;
  }

  /// Sinkronisasi data pengguna dari API ke ProfileController.
  void _syncUserFromApi(Map<String, dynamic> json) {
    final user = json['user'] is Map<String, dynamic>
        ? json['user'] as Map<String, dynamic>
        : <String, dynamic>{};
    ProfileController.instance.updateUser(UserModel(
      id: user['id']?.toString() ?? '',
      name: (user['name'] as String?) ?? '',
      email: (user['email'] as String?) ?? '',
      phone: (user['phone'] as String?) ?? '',
      location: (user['kota'] as String?) ?? '',
      avatarUrl: user['avatar_url'] != null
          ? ApiConfig.resolveUrl(user['avatar_url'] as String)
          : null,
    ));
  }

  void setRole(UserRole newRole) {
    role.value = newRole;
  }

  void toggleDevRole() {
    if (role.value == UserRole.guest) {
      role.value = UserRole.user;
    } else if (role.value == UserRole.user) {
      role.value = UserRole.admin;
    } else {
      role.value = UserRole.guest;
    }
  }
}