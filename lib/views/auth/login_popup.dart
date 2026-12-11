import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../controllers/AuthController.dart';
import '../../core/auth_config.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_text_styles.dart';

/// Membuka Pop-up Modal "Masuk ke RePake" (Google Sign-In UNSIKA).
/// Mengembalikan `true` jika user berhasil masuk.
Future<bool?> showLoginPopup(
  BuildContext context, {
  VoidCallback? onSuccess,
}) {
  return showDialog<bool>(
    context: context,
    barrierDismissible: true,
    builder: (ctx) => LoginPopupDialog(onSuccess: onSuccess),
  );
}

/// Dialog Pop-up Login RePake.
///
/// Alur produksi: tombol "Continue with Google" membuka pemilih akun Google
/// native, menukar Firebase ID token ke `POST /api/v1/auth/firebase`, lalu
/// menyimpan Sanctum Bearer. Tidak ada akun simulasi.
class LoginPopupDialog extends StatefulWidget {
  const LoginPopupDialog({super.key, this.onSuccess});

  final VoidCallback? onSuccess;

  @override
  State<LoginPopupDialog> createState() => _LoginPopupDialogState();
}

class _LoginPopupDialogState extends State<LoginPopupDialog> {
  bool _isLoading = false;
  String? _error;

  Future<void> _signIn() async {
    if (_isLoading) return;
    setState(() {
      _isLoading = true;
      _error = null;
    });

    final messenger = ScaffoldMessenger.of(context);
    final success = await AuthController.instance.signInWithGoogle();

    if (!mounted) return;
    setState(() => _isLoading = false);

    if (!success) {
      final message = AuthController.instance.lastError;
      if (message != null && message.isNotEmpty) {
        setState(() => _error = message);
      }
      return;
    }

    widget.onSuccess?.call();
    Navigator.of(context).pop(true);

    messenger.showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(Icons.check_circle_rounded,
                color: AppColors.lime, size: 20),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Berhasil masuk ke RePake!',
                style: AppTextStyles.body().copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
        backgroundColor: AppColors.charcoal,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        duration: const Duration(seconds: 3),
      ),
    );
  }

  Future<void> _signInWithDevToken() async {
    if (_isLoading) return;
    setState(() {
      _isLoading = true;
      _error = null;
    });

    final success = await AuthController.instance.loginWithDevToken();
    if (!mounted) return;
    setState(() => _isLoading = false);

    if (!success) {
      setState(() => _error =
          AuthController.instance.lastError ?? 'Token dev tidak valid.');
      return;
    }

    widget.onSuccess?.call();
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 380),
          child: Container(
            decoration: BoxDecoration(
              color: AppColors.surfaceElevated,
              borderRadius: BorderRadius.circular(24),
              boxShadow: [
                BoxShadow(
                  color: AppColors.neutral900.withValues(alpha: 0.1),
                  blurRadius: 24,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Align(
                  alignment: Alignment.topRight,
                  child: IconButton(
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                    icon: const Icon(
                      Icons.close_rounded,
                      size: 24,
                      color: AppColors.neutral700,
                    ),
                    onPressed: _isLoading
                        ? null
                        : () => Navigator.of(context).pop(false),
                    tooltip: 'Tutup',
                  ),
                ),

                const SizedBox(height: 4),

                Container(
                  width: 68,
                  height: 68,
                  decoration: BoxDecoration(
                    color: AppColors.lime,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Image.asset(
                    'assets/images/repake_logo.jpg',
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => const Center(
                      child: Icon(
                        Icons.recycling_rounded,
                        size: 42,
                        color: AppColors.charcoal,
                      ),
                    ),
                  ),
                ),

                const SizedBox(height: 20),

                Text(
                  'Masuk ke RePake',
                  style: AppTextStyles.h3().copyWith(
                    fontWeight: FontWeight.w900,
                    fontSize: 23,
                    color: AppColors.charcoal,
                    letterSpacing: -0.3,
                  ),
                ),

                const SizedBox(height: 10),

                Text(
                  'Silahkan masuk menggunakan\nakun Google UNSIKA anda\nuntuk mulai menjelajahi RePake',
                  textAlign: TextAlign.center,
                  style: AppTextStyles.body().copyWith(
                    color: AppColors.neutral700,
                    fontSize: 14,
                    height: 1.45,
                    fontWeight: FontWeight.w400,
                  ),
                ),

                const SizedBox(height: 24),

                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      backgroundColor: AppColors.surfaceElevated,
                      foregroundColor: AppColors.charcoal,
                      elevation: 0,
                      side: const BorderSide(
                        color: AppColors.neutral300,
                        width: 1.2,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onPressed: _isLoading ? null : _signIn,
                    child: _isLoading
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              valueColor:
                                  AlwaysStoppedAnimation<Color>(AppColors.charcoal),
                            ),
                          )
                        : Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const _GoogleLogoG(size: 22),
                              const SizedBox(width: 12),
                              Text(
                                'Continue with Google',
                                style: AppTextStyles.label().copyWith(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 15.5,
                                  color: AppColors.charcoal,
                                ),
                              ),
                            ],
                          ),
                  ),
                ),

                if (_error != null) ...[
                  const SizedBox(height: 14),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.errorBase.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: AppColors.errorBase.withValues(alpha: 0.25),
                      ),
                    ),
                    child: Text(
                      _error!,
                      textAlign: TextAlign.center,
                      style: AppTextStyles.caption().copyWith(
                        color: AppColors.errorBase,
                        fontSize: 12.5,
                        height: 1.4,
                      ),
                    ),
                  ),
                ],

                if (kDebugMode && AuthConfig.hasDevToken) ...[
                  const SizedBox(height: 10),
                  TextButton(
                    onPressed: _isLoading ? null : _signInWithDevToken,
                    child: Text(
                      'Masuk dengan token dev',
                      style: AppTextStyles.caption().copyWith(
                        color: AppColors.neutral600,
                        decoration: TextDecoration.underline,
                      ),
                    ),
                  ),
                ],

                const SizedBox(height: 20),

                Text(
                  'Dengan masuk, Anda menyetujui\nSyarat dan Ketentuan RePake',
                  textAlign: TextAlign.center,
                  style: AppTextStyles.caption().copyWith(
                    color: AppColors.neutral500,
                    fontSize: 12,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Logo 'G' Google dengan 4 warna khas: Biru, Merah, Kuning, Hijau
class _GoogleLogoG extends StatelessWidget {
  const _GoogleLogoG({this.size = 22});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Image.network(
      'https://upload.wikimedia.org/wikipedia/commons/thumb/c/c1/Google_%22G%22_logo.svg/512px-Google_%22G%22_logo.svg.png',
      width: size,
      height: size,
      errorBuilder: (_, __, ___) => CustomPaint(
        size: Size(size, size),
        painter: _GooglePainter(),
      ),
    );
  }
}

class _GooglePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2;

    final paintBlue = Paint()
      ..color = AppColors.googleBlue
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.5;

    final paintRed = Paint()
      ..color = AppColors.googleRed
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.5;

    final paintYellow = Paint()
      ..color = AppColors.googleYellow
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.5;

    final paintGreen = Paint()
      ..color = AppColors.googleGreen
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.5;

    final rect = Rect.fromCircle(center: center, radius: radius - 2);

    canvas.drawArc(rect, -0.8, 1.2, false, paintBlue);
    canvas.drawArc(rect, 0.4, 1.2, false, paintGreen);
    canvas.drawArc(rect, 1.6, 1.2, false, paintYellow);
    canvas.drawArc(rect, 2.8, 1.2, false, paintRed);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
