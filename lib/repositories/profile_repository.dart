import 'dart:io';

import 'package:http/http.dart' as http;

import '../core/api_client.dart';
import '../models/SellerStats.dart';
import '../models/UserModel.dart';

/// Hasil `GET /api/v1/me` → `{user, stats}`.
class MeData {
  const MeData({required this.user, required this.stats});

  final UserModel user;
  final SellerStats stats;

  factory MeData.fromJson(Map<String, dynamic> json) {
    final rawUser = json['user'] is Map<String, dynamic>
        ? json['user'] as Map<String, dynamic>
        : const <String, dynamic>{};
    final rawStats = json['stats'] is Map<String, dynamic>
        ? json['stats'] as Map<String, dynamic>
        : const <String, dynamic>{};

    return MeData(
      user: UserModel(
        id: rawUser['id']?.toString() ?? '',
        name: (rawUser['name'] as String?) ?? '',
        email: (rawUser['email'] as String?) ?? '',
        phone: (rawUser['phone'] as String?) ?? '',
        location: (rawUser['kota'] as String?) ?? '',
        username: (rawUser['username'] as String?) ?? '',
        bio: (rawUser['bio'] as String?) ?? '',
        avatarUrl: rawUser['avatar_url'] as String?,
      ),
      stats: SellerStats.fromJson(rawStats),
    );
  }
}

/// Repository profil pengguna yang sedang login (`/api/v1/me`).
class ProfileRepository {
  ProfileRepository({ApiClient? client}) : _client = client ?? ApiClient.shared;

  final ApiClient _client;

  Future<MeData> fetchMe() async {
    final result = await _client.get('/api/v1/me');
    return MeData.fromJson(result.dataMap);
  }

  /// `PATCH /me` — multipart karena avatar opsional.
  Future<UserModel> updateProfile({
    required String name,
    String? username,
    String? phone,
    String? kota,
    String? bio,
    File? avatar,
    bool removeAvatar = false,
  }) async {
    final fields = <String, String>{
      'name': name,
      if (username != null) 'username': username,
      if (phone != null) 'phone': phone,
      if (kota != null) 'kota': kota,
      if (bio != null) 'bio': bio,
      if (removeAvatar) 'remove_avatar': '1',
    };

    final files = <String, List<http.MultipartFile>>{};
    if (avatar != null) {
      files['avatar'] = [
        await http.MultipartFile.fromPath('avatar', avatar.path),
      ];
    }

    final result = await _client.multipart(
      '/api/v1/me',
      method: 'PATCH',
      fields: fields,
      files: files,
    );

    final raw = result.dataMap;
    return UserModel(
      id: raw['id']?.toString() ?? '',
      name: (raw['name'] as String?) ?? name,
      email: (raw['email'] as String?) ?? '',
      phone: (raw['phone'] as String?) ?? (phone ?? ''),
      location: (raw['kota'] as String?) ?? (kota ?? ''),
      username: (raw['username'] as String?) ?? (username ?? ''),
      bio: (raw['bio'] as String?) ?? (bio ?? ''),
      avatarUrl: raw['avatar_url'] as String?,
    );
  }

  /// `PUT /me/location` — hanya `{kota}` (throttle 30/menit).
  Future<String> updateLocation(String kota) async {
    final result = await _client.put(
      '/api/v1/me/location',
      body: {'kota': kota},
    );
    return (result.dataMap['kota'] as String?) ?? kota;
  }
}
