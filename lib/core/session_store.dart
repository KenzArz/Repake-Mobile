import 'dart:async';

import 'package:shared_preferences/shared_preferences.dart';

/// Kunci token Sanctum yang disimpan di perangkat.
const String _kTokenKey = 'repake_sanctum_token';

/// Penyimpan sesi pengguna (token & peran) menggunakan `shared_preferences`.
class SessionStore {
  SessionStore._();
  static String? _cachedToken;
  static SharedPreferences? _prefs;

  static Future<void> init() async {
    _prefs ??= await SharedPreferences.getInstance();
    _cachedToken = _prefs?.getString(_kTokenKey);
  }

  static String? get token => _cachedToken;

  static Future<void> setToken(String t) async {
    _cachedToken = t;
    await (_prefs ?? await SharedPreferences.getInstance())
        .setString(_kTokenKey, t);
  }

  static Future<void> clearToken() async {
    _cachedToken = null;
    await (_prefs ?? await SharedPreferences.getInstance())
        .remove(_kTokenKey);
  }

  static Future<void> clearAll() async {
    _cachedToken = null;
    final p = _prefs ?? await SharedPreferences.getInstance();
    await p.clear();
  }
}