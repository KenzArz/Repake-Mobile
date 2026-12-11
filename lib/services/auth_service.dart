import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../core/auth_config.dart';

/// Autentikasi native: Google Sign-In → Firebase ID token.
///
/// Firebase sengaja diinisialisasi malas (lazy) agar `main.dart` tidak perlu
/// diubah dan aplikasi tetap bisa dibuka tanpa konfigurasi Firebase.
class AuthService {
  AuthService._();

  static bool _firebaseReady = false;
  static bool _googleReady = false;

  static Future<void> _ensureFirebase() async {
    if (_firebaseReady) return;
    await Firebase.initializeApp();
    _firebaseReady = true;
  }

  static Future<void> _ensureGoogle() async {
    if (_googleReady) return;
    await GoogleSignIn.instance.initialize(
      serverClientId: AuthConfig.webClientId,
    );
    _googleReady = true;
  }

  /// Membuka pemilih akun Google lalu mengembalikan Firebase ID token.
  ///
  /// `null` berarti pengguna membatalkan dialog.
  static Future<String?> signInWithGoogle() async {
    await _ensureFirebase();
    await _ensureGoogle();

    final GoogleSignInAccount account;
    try {
      account = await GoogleSignIn.instance.authenticate();
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled) return null;
      throw StateError(
        e.description?.isNotEmpty == true
            ? e.description!
            : 'Google Sign-In gagal (${e.code.name}).',
      );
    }

    final googleIdToken = account.authentication.idToken;
    if (googleIdToken == null || googleIdToken.isEmpty) {
      throw StateError(
        'Google tidak mengirim ID token. Pastikan SHA-1 aplikasi terdaftar '
        'di Firebase Console.',
      );
    }

    final credential = GoogleAuthProvider.credential(idToken: googleIdToken);
    final userCredential =
        await FirebaseAuth.instance.signInWithCredential(credential);
    final user = userCredential.user;
    if (user == null) {
      throw StateError('Firebase tidak mengembalikan data pengguna.');
    }

    final idToken = await user.getIdToken(true);
    if (idToken == null || idToken.isEmpty) {
      throw StateError('Gagal mengambil Firebase ID token.');
    }
    return idToken;
  }

  static Future<void> signOut() async {
    try {
      await FirebaseAuth.instance.signOut();
    } catch (_) {
      // Abaikan: Firebase mungkin belum diinisialisasi.
    }
    try {
      await GoogleSignIn.instance.signOut();
    } catch (_) {
      // Abaikan: Google Sign-In mungkin belum diinisialisasi.
    }
  }
}
