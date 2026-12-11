import 'dart:async';

import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';
import '../../theme/app_text_styles.dart';

/// Jenis toast, mengikuti komponen `flash-toast.blade.php` pada website.
enum AppToastType { success, error, info, warning }

/// Toast ringkas di bagian atas layar.
///
/// Tampilan meniru website: kartu putih dengan garis tepi berwarna, ikon
/// dalam lingkaran, judul + pesan, tombol tutup, dan bilah waktu mundur.
/// Satu toast aktif pada satu waktu; toast baru menggantikan yang lama.
class AppToast {
  AppToast._();

  static OverlayEntry? _current;

  static void dismiss() {
    final entry = _current;
    _current = null;
    if (entry != null && entry.mounted) entry.remove();
  }

  static void show(
    BuildContext context, {
    required String message,
    AppToastType type = AppToastType.success,
    String? title,
    String? actionLabel,
    VoidCallback? onAction,
    Duration duration = const Duration(milliseconds: 4500),
  }) {
    if (message.trim().isEmpty) return;
    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    if (overlay == null) return;

    dismiss();

    late final OverlayEntry entry;
    entry = OverlayEntry(
      builder: (overlayContext) => _ToastOverlay(
        type: type,
        title: title,
        message: message,
        actionLabel: actionLabel,
        onAction: onAction,
        duration: duration,
        onDismissed: () {
          if (identical(_current, entry)) _current = null;
          if (entry.mounted) entry.remove();
        },
      ),
    );

    _current = entry;
    overlay.insert(entry);
  }
}

/// Pintasan pemakaian: `showAppToast(context, message: '...')`.
void showAppToast(
  BuildContext context, {
  required String message,
  AppToastType type = AppToastType.success,
  String? title,
  String? actionLabel,
  VoidCallback? onAction,
  Duration duration = const Duration(milliseconds: 4500),
}) {
  AppToast.show(
    context,
    message: message,
    type: type,
    title: title,
    actionLabel: actionLabel,
    onAction: onAction,
    duration: duration,
  );
}

class _ToastStyle {
  const _ToastStyle({
    required this.border,
    required this.iconBackground,
    required this.iconColor,
    required this.bar,
    required this.icon,
    required this.title,
  });

  final Color border;
  final Color iconBackground;
  final Color iconColor;
  final Color bar;
  final IconData icon;
  final String title;
}

const _ToastStyle _successStyle = _ToastStyle(
  border: Color(0xFFA7F3D0),
  iconBackground: Color(0xFFECFDF5),
  iconColor: Color(0xFF059669),
  bar: Color(0xFF10B981),
  icon: Icons.check_rounded,
  title: 'Berhasil',
);

const _ToastStyle _errorStyle = _ToastStyle(
  border: Color(0xFFFECACA),
  iconBackground: Color(0xFFFEF2F2),
  iconColor: Color(0xFFDC2626),
  bar: Color(0xFFEF4444),
  icon: Icons.priority_high_rounded,
  title: 'Terjadi Kesalahan',
);

const _ToastStyle _infoStyle = _ToastStyle(
  border: Color(0xFFBAE6FD),
  iconBackground: Color(0xFFF0F9FF),
  iconColor: Color(0xFF0284C7),
  bar: Color(0xFF0EA5E9),
  icon: Icons.info_outline_rounded,
  title: 'Informasi',
);

const _ToastStyle _warningStyle = _ToastStyle(
  border: Color(0xFFFDE68A),
  iconBackground: Color(0xFFFFFBEB),
  iconColor: Color(0xFFD97706),
  bar: Color(0xFFF59E0B),
  icon: Icons.warning_amber_rounded,
  title: 'Perhatian',
);

_ToastStyle _styleFor(AppToastType type) {
  switch (type) {
    case AppToastType.success:
      return _successStyle;
    case AppToastType.error:
      return _errorStyle;
    case AppToastType.info:
      return _infoStyle;
    case AppToastType.warning:
      return _warningStyle;
  }
}

class _ToastOverlay extends StatefulWidget {
  const _ToastOverlay({
    required this.type,
    required this.message,
    required this.duration,
    required this.onDismissed,
    this.title,
    this.actionLabel,
    this.onAction,
  });

  final AppToastType type;
  final String message;
  final String? title;
  final String? actionLabel;
  final VoidCallback? onAction;
  final Duration duration;
  final VoidCallback onDismissed;

  @override
  State<_ToastOverlay> createState() => _ToastOverlayState();
}

class _ToastOverlayState extends State<_ToastOverlay>
    with TickerProviderStateMixin {
  late final AnimationController _enter;
  late final AnimationController _progress;
  bool _closing = false;

  @override
  void initState() {
    super.initState();
    _enter = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 240),
    );
    _progress = AnimationController(vsync: this, duration: widget.duration)
      ..addStatusListener((status) {
        if (status == AnimationStatus.completed) _close();
      });
    _enter.forward();
    _progress.forward();
  }

  @override
  void dispose() {
    _enter.dispose();
    _progress.dispose();
    super.dispose();
  }

  Future<void> _close() async {
    if (_closing) return;
    _closing = true;
    _progress.stop();
    try {
      await _enter.reverse();
    } on TickerCanceled {
      // Overlay sudah dilepas lebih dulu (mis. toast baru menggantikan).
      return;
    }
    if (mounted) widget.onDismissed();
  }

  void _runAction() {
    final action = widget.onAction;
    _close();
    action?.call();
  }

  @override
  Widget build(BuildContext context) {
    final style = _styleFor(widget.type);
    final topInset = MediaQuery.paddingOf(context).top + 8;

    final slide = Tween<Offset>(
      begin: const Offset(0, -0.08),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _enter, curve: Curves.easeOutCubic));

    return Positioned(
      top: topInset,
      left: 16,
      right: 16,
      child: FadeTransition(
        opacity: _enter,
        child: SlideTransition(
          position: slide,
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Semantics(
                liveRegion: true,
                container: true,
                child: Material(
                  color: Colors.transparent,
                  child: Container(
                    decoration: BoxDecoration(
                      color: AppColors.surfaceElevated,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: style.border),
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x1F000000),
                          blurRadius: 24,
                          offset: Offset(0, 10),
                          spreadRadius: -4,
                        ),
                      ],
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Padding(
                          padding: const EdgeInsets.fromLTRB(14, 14, 8, 12),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                width: 40,
                                height: 40,
                                decoration: BoxDecoration(
                                  color: style.iconBackground,
                                  shape: BoxShape.circle,
                                ),
                                child: Icon(
                                  style.icon,
                                  size: 21,
                                  color: style.iconColor,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Padding(
                                  padding: const EdgeInsets.only(top: 1),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        widget.title ?? style.title,
                                        style: AppTextStyles.label().copyWith(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w700,
                                          color: AppColors.textPrimary,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        widget.message,
                                        maxLines: 4,
                                        overflow: TextOverflow.ellipsis,
                                        style: AppTextStyles.body().copyWith(
                                          fontSize: 13,
                                          height: 1.45,
                                          color: AppColors.textSecondary,
                                        ),
                                      ),
                                      if (widget.actionLabel != null)
                                        Padding(
                                          padding:
                                              const EdgeInsets.only(top: 4),
                                          child: InkWell(
                                            onTap: _runAction,
                                            borderRadius:
                                                BorderRadius.circular(6),
                                            child: Padding(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                horizontal: 2,
                                                vertical: 4,
                                              ),
                                              child: Text(
                                                widget.actionLabel!,
                                                style:
                                                    AppTextStyles.smallLabel()
                                                        .copyWith(
                                                  fontWeight: FontWeight.w800,
                                                  color: AppColors.lime700,
                                                  letterSpacing: 0.3,
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                              ),
                              const SizedBox(width: 4),
                              InkResponse(
                                onTap: _close,
                                radius: 18,
                                child: const Padding(
                                  padding: EdgeInsets.all(6),
                                  child: Icon(
                                    Icons.close_rounded,
                                    size: 16,
                                    color: AppColors.neutral400,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        SizedBox(
                          height: 3,
                          width: double.infinity,
                          child: ColoredBox(
                            color: AppColors.neutral100,
                            child: ScaleTransition(
                              scale: Tween<double>(begin: 1, end: 0).animate(
                                CurvedAnimation(
                                  parent: _progress,
                                  curve: Curves.linear,
                                ),
                              ),
                              alignment: Alignment.centerLeft,
                              child: ColoredBox(color: style.bar),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
