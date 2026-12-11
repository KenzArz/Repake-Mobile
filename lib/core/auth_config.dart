/// Konfigurasi autentikasi Firebase/Google untuk RePake.
class AuthConfig {
  AuthConfig._();

  /// OAuth client tipe 3 (web) dari `android/app/google-services.json`.
  ///
  /// Dipakai sebagai `serverClientId` Google Sign-In agar Android menerima
  /// `idToken` yang bisa ditukar menjadi Firebase ID token.
  static const String webClientId = String.fromEnvironment(
    'GOOGLE_WEB_CLIENT_ID',
    defaultValue:
        '282336867969-eei60eskp15e5hd07ipge2r0uv4s3uaq.apps.googleusercontent.com',
  );

  /// Token Sanctum khusus pengembangan. Isi lewat:
  ///
  ///   flutter run --dart-define=DEV_SANCTUM_TOKEN=1|xxxx
  ///
  /// Kosong berarti jalur dev dimatikan (default produksi).
  static const String devSanctumToken = String.fromEnvironment(
    'DEV_SANCTUM_TOKEN',
  );

  static bool get hasDevToken => devSanctumToken.trim().isNotEmpty;
}
