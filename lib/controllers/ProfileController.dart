import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:image_picker/image_picker.dart';

import '../core/api_config.dart';
import '../core/api_exception.dart';
import '../models/UserModel.dart';
import '../repositories/profile_repository.dart';

/// Controller untuk Mengelola Profil & Form Edit Profil Pengguna (MVC Architecture).
class ProfileController extends ChangeNotifier {
  ProfileController({UserModel? initialUser}) {
    _currentUser = initialUser ?? UserModel.defaultUser();
    _initControllers();
  }

  static final ProfileController instance = ProfileController();

  /// Pesan sukses [saveProfile]. Dipakai juga oleh view untuk membedakan
  /// sukses dari pesan error API.
  static const String profileSavedMessage = 'Profil berhasil diperbarui!';

  final ProfileRepository _profileRepository = ProfileRepository();

  late UserModel _currentUser;
  File? _avatarFile;
  bool _isLoading = false;
  bool _removeAvatar = false;
  bool _disposed = false;

  final ImagePicker _picker = ImagePicker();

  late final TextEditingController nameController;
  late final TextEditingController emailController;
  late final TextEditingController phoneController;
  late final TextEditingController locationController;
  late final TextEditingController bioController;

  // ---------------------------------------------------------------------------
  // GETTERS
  // ---------------------------------------------------------------------------

  UserModel get currentUser => _currentUser;
  File? get avatarFile => _avatarFile;
  bool get isLoading => _isLoading;
  String? get currentAvatarUrl => _currentUser.avatarUrl;

  // ---------------------------------------------------------------------------
  // INITIALIZATION & SYNC
  // ---------------------------------------------------------------------------

  void _initControllers() {
    nameController = TextEditingController(text: _currentUser.name);
    emailController = TextEditingController(text: _currentUser.email);
    phoneController = TextEditingController(text: _currentUser.phone);
    locationController = TextEditingController(text: _currentUser.location);
    bioController = TextEditingController(text: _currentUser.bio);
  }

  /// Sinkronkan form controllers dengan data user terkini
  void syncControllersWithUser() {
    nameController.text = _currentUser.name;
    emailController.text = _currentUser.email;
    phoneController.text = _currentUser.phone;
    locationController.text = _currentUser.location;
    bioController.text = _currentUser.bio;

    final avatarUrl = _currentUser.avatarUrl;
    // avatarUrl dari API berupa URL http(s); jangan dianggap path file lokal.
    if (!kIsWeb &&
        avatarUrl != null &&
        avatarUrl.isNotEmpty &&
        !avatarUrl.startsWith('http')) {
      final file = File(avatarUrl);
      if (file.existsSync()) {
        _avatarFile = file;
      }
    }

    _notifySafely();
  }

  /// Update data user secara langsung dan sinkronkan form
  void updateUser(UserModel user) {
    _currentUser = user;
    syncControllersWithUser();
  }

  // ---------------------------------------------------------------------------
  // ACTIONS
  // ---------------------------------------------------------------------------

  /// Memilih foto profil dari galeri atau kamera
  Future<void> pickAvatar(ImageSource source) async {
    try {
      final picked = await _picker.pickImage(
        source: source,
        maxWidth: 800,
        maxHeight: 800,
        imageQuality: 85,
      );

      if (picked != null) {
        if (!kIsWeb) {
          _avatarFile = File(picked.path);
        }
        _removeAvatar = false;
        _currentUser = _currentUser.copyWith(avatarUrl: picked.path);

        _notify();
      }
    } catch (e) {
      debugPrint('Error picking avatar: $e');
    }
  }

  /// Menghapus foto profil saat ini
  void removeAvatar() {
    _avatarFile = null;
    _removeAvatar = true;
    _currentUser = _currentUser.copyWith(avatarUrl: '');

    _notify();
  }

  /// Menyimpan perubahan form profil lewat `PATCH /me`.
  ///
  /// Mengembalikan [profileSavedMessage] jika berhasil, atau pesan error yang
  /// layak ditampilkan bila gagal.
  Future<String?> saveProfile() async {
    final name = nameController.text.trim();
    final phone = phoneController.text.trim();
    final kota = locationController.text.trim();
    final bio = bioController.text.trim();

    // Validasi form
    if (name.isEmpty) {
      return 'Nama lengkap tidak boleh kosong';
    }

    _isLoading = true;
    _notify();

    final removeAvatarFlag = _removeAvatar;

    try {
      final updated = await _profileRepository.updateProfile(
        name: name,
        username: _currentUser.username,
        phone: phone,
        kota: kota,
        bio: bio,
        avatar: _avatarFile,
        removeAvatar: removeAvatarFlag,
      );

      final email =
          updated.email.isNotEmpty ? updated.email : _currentUser.email;
      final avatarUrl = updated.avatarUrl;

      _currentUser = UserModel(
        id: updated.id.isEmpty ? _currentUser.id : updated.id,
        name: updated.name,
        email: email,
        phone: updated.phone,
        location: updated.location,
        username: updated.username.isNotEmpty
            ? updated.username
            : _currentUser.username,
        bio: updated.bio,
        avatarUrl: avatarUrl != null && avatarUrl.isNotEmpty
            ? ApiConfig.resolveUrl(avatarUrl)
            : (removeAvatarFlag ? null : _currentUser.avatarUrl),
        rating: _currentUser.rating,
        createdAt: _currentUser.createdAt,
      );

      // Avatar lokal sudah terunggah ke server.
      _avatarFile = null;
      _removeAvatar = false;

      return profileSavedMessage;
    } on ApiException catch (e) {
      return e.displayMessage;
    } catch (e) {
      debugPrint('Error saving profile: $e');
      return 'Gagal menyimpan profil. Periksa koneksi lalu coba lagi.';
    } finally {
      _isLoading = false;
      _notify();
    }
  }

  /// Simpan lokasi/kota lewat `PUT /me/location`.
  Future<void> saveLocation(String kota) async {
    final trimmed = kota.trim();
    if (trimmed.isEmpty) return;

    try {
      final saved = await _profileRepository.updateLocation(trimmed);
      _currentUser = _currentUser.copyWith(location: saved);
      locationController.text = saved;
      _notify();
    } on ApiException catch (e) {
      debugPrint('Gagal menyimpan lokasi: ${e.displayMessage}');
    } catch (e) {
      debugPrint('Gagal menyimpan lokasi: $e');
    }
  }

  // ---------------------------------------------------------------------------
  // HELPERS
  // ---------------------------------------------------------------------------

  /// Notify langsung dari alur async (aman karena tidak dipanggil saat build).
  void _notify() {
    if (_disposed) return;
    notifyListeners();
  }

  /// Defer notifyListeners sampai frame selesai build agar aman saat build.
  void _notifySafely() {
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (!_disposed) notifyListeners();
    });
  }

  @override
  void dispose() {
    _disposed = true;
    nameController.dispose();
    emailController.dispose();
    phoneController.dispose();
    locationController.dispose();
    bioController.dispose();
    super.dispose();
  }
}
