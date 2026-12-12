import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show ScrollDirection;

import '../../controllers/AuthController.dart';
import '../../controllers/NotificationController.dart';
import '../../controllers/ProfileController.dart';
import '../../models/UserRole.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_text_styles.dart';
import '../auth/login_popup.dart';
import '../admin/admin_dashboard_screen.dart';
import '../notifications/notifications_screen.dart';
import '../product/add_product_screen.dart';
import '../widgets/app_network_image.dart';
import 'main_shell.dart';

/// Appbar Repake dengan 2 kondisi:
/// - Expanded : logo + aksi + search bar di bawahnya (saat di paling atas)
/// - Collapsed: logo + ikon search + aksi (saat di-scroll ke bawah)
///
/// Tata letak mengikuti website: logo RePake, tombol "+Jual", lalu avatar.
/// Pemilih lokasi (opsional) tampil sebagai pil di bawah baris utama.
class TopAppBar extends StatefulWidget {
  const TopAppBar({
    super.key,
    required this.scrollController,
    this.searchController,
    this.onSearchSubmitted,
    this.onProfileTap,
    this.collapseOffset = 24,
    this.showSearch = true,
    this.initiallyExpanded = true,
    this.showLocation = false,
    this.locationLabel = 'Pilih Lokasimu',
    this.onLocationTap,
  });

  /// Controller dari ListView/ScrollView di bawah appbar.
  final ScrollController scrollController;
  final TextEditingController? searchController;
  final ValueChanged<String>? onSearchSubmitted;
  final VoidCallback? onProfileTap;

  /// Seberapa jauh scroll (px) sebelum appbar mengecil.
  final double collapseOffset;

  /// Tampilkan search bar atau tidak. Jika false, hanya logo + aksi.
  final bool showSearch;

  /// Mulai dengan search bar terbuka (mis. halaman katalog).
  final bool initiallyExpanded;

  /// Tampilkan pil pemilih lokasi di bawah baris utama.
  final bool showLocation;
  final String locationLabel;
  final VoidCallback? onLocationTap;

  @override
  State<TopAppBar> createState() => _TopAppBarState();
}

class _TopAppBarState extends State<TopAppBar> {
  final _focusNode = FocusNode();
  late bool _expanded;

  /// Apakah pengguna pernah menggeser halaman. Mencegah appbar otomatis
  /// membuka kolom pencarian saat controller pertama kali menempel (offset 0).
  bool _userScrolled = false;

  bool get _isScrolledDown =>
      widget.scrollController.hasClients &&
      widget.scrollController.offset > widget.collapseOffset;

  @override
  void initState() {
    super.initState();
    _expanded = widget.initiallyExpanded;
    widget.scrollController.addListener(_onScroll);
    _focusNode.addListener(_onFocusChange);
    AuthController.instance.role.addListener(_onRoleChanged);
    // Muat badge notifikasi sekali (hanya untuk pengguna yang sudah masuk).
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (AuthController.instance.role.value != UserRole.guest) {
        NotificationController.instance.loadUnread();
      }
    });
  }

  @override
  void didUpdateWidget(covariant TopAppBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.scrollController != widget.scrollController) {
      oldWidget.scrollController.removeListener(_onScroll);
      widget.scrollController.addListener(_onScroll);
    }
  }

  @override
  void dispose() {
    widget.scrollController.removeListener(_onScroll);
    AuthController.instance.role.removeListener(_onRoleChanged);
    _focusNode.removeListener(_onFocusChange);
    _focusNode.dispose();
    super.dispose();
  }

  /// Segarkan badge ketika pengguna selesai login.
  void _onRoleChanged() {
    if (AuthController.instance.role.value == UserRole.guest) return;
    NotificationController.instance.loadUnread(force: true);
  }

  Future<void> _openNotifications() async {
    final shell = MainShellScope.maybeOf(context);
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => NotificationsScreen(onOpenTab: shell?.selectTab),
      ),
    );
    if (!mounted) return;
    NotificationController.instance.loadUnread(force: true);
  }

  /// Tombol "+Jual": pindah ke tab Jual bila sedang di dalam MainShell,
  /// atau buka form jual sebagai halaman baru.
  void _openSell() {
    if (AuthController.instance.isGuest) {
      showLoginPopup(context);
      return;
    }
    final shell = MainShellScope.maybeOf(context);
    if (shell != null) {
      shell.selectTab(2);
      return;
    }
    Navigator.of(context).push<void>(
      MaterialPageRoute(builder: (_) => const AddProductScreen()),
    );
  }

  void _onScroll() {
    final c = widget.scrollController;
    if (!c.hasClients) return;

    if (c.position.userScrollDirection != ScrollDirection.idle) {
      _userScrolled = true;
    }

    // Di paling atas -> tampil penuh, tapi hanya bila pengguna memang pernah
    // menggeser. Tanpa ini appbar langsung terbuka saat pertama kali dirender.
    if (c.offset <= 0) {
      if (_userScrolled) _setExpanded(true);
      return;
    }

    // Scroll ke bawah melewati batas -> kecilkan (dan tutup keyboard).
    if (c.offset > widget.collapseOffset &&
        c.position.userScrollDirection == ScrollDirection.reverse) {
      _collapse();
    }
  }

  // Dipanggil saat search bar kehilangan / mendapat fokus.
  void _onFocusChange() {
    // Fokus hilang (tap di luar, keyboard ditutup) saat halaman sudah
    // di-scroll -> kecilkan lagi.
    if (!_focusNode.hasFocus && _isScrolledDown) {
      _setExpanded(false);
    }
  }

  void _collapse() {
    if (_focusNode.hasFocus) _focusNode.unfocus();
    _setExpanded(false);
  }

  void _setExpanded(bool value) {
    if (!mounted || _expanded == value) return;
    setState(() => _expanded = value);
  }

  void _openSearch() {
    setState(() => _expanded = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focusNode.requestFocus();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: AppColors.surfacePage,
        border: Border(bottom: BorderSide(color: AppColors.borderDefault)),
      ),
      padding: const EdgeInsets.fromLTRB(16, 10, 12, 10),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            height: 40,
            child: Row(
              children: [
                // Logo + wordmark (mengikuti website).
                Expanded(
                  child: Row(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: Image.asset(
                          'assets/images/repake_logo.jpg',
                          width: 28,
                          height: 28,
                          fit: BoxFit.cover,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          'RePake',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTextStyles.h4().copyWith(
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.3,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                // Ikon search saat collapsed.
                if (widget.showSearch)
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 200),
                    child: _expanded
                        ? const SizedBox(key: ValueKey('no-search'), width: 4)
                        : IconButton(
                            key: const ValueKey('search-icon'),
                            onPressed: _openSearch,
                            icon: const Icon(Icons.search),
                            color: AppColors.textPrimary,
                            tooltip: 'Cari',
                            visualDensity: VisualDensity.compact,
                          ),
                  ),
                const SizedBox(width: 2),
                _SellButton(onTap: _openSell),
                // Ikon notifikasi & pesanan hanya untuk pengguna yang sudah masuk.
                ValueListenableBuilder<UserRole>(
                  valueListenable: AuthController.instance.role,
                  builder: (context, role, _) {
                    if (role == UserRole.guest) {
                      return const SizedBox.shrink();
                    }
                    return Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (role == UserRole.admin)
                          _AdminDashboardButton(
                            onTap: () => Navigator.of(context).push<void>(
                              MaterialPageRoute(
                                builder: (_) => const AdminDashboardScreen(),
                              ),
                            ),
                          ),
                        _NotificationBell(onTap: _openNotifications),
                      ],
                    );
                  },
                ),
                const SizedBox(width: 2),
                _ProfileButton(onTap: widget.onProfileTap),
              ],
            ),
          ),
          // Pil lokasi (opsional).
          if (widget.showLocation)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: _LocationPill(
                label: widget.locationLabel,
                onTap: widget.onLocationTap,
              ),
            ),
          // Search field hanya ditampilkan jika showSearch = true
          if (widget.showSearch)
            AnimatedSize(
              duration: const Duration(milliseconds: 250),
              curve: Curves.easeOut,
              alignment: Alignment.topCenter,
              child: _expanded
                  ? Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: _SearchField(
                        controller: widget.searchController,
                        focusNode: _focusNode,
                        onSubmitted: widget.onSearchSubmitted,
                      ),
                    )
                  : const SizedBox(width: double.infinity),
            ),
        ],
      ),
    );
  }
}

/// Tombol hijau "+Jual" di header.
class _SellButton extends StatelessWidget {
  const _SellButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.lime400,
      borderRadius: BorderRadius.circular(8),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        splashColor: AppColors.charcoal.withAlpha(40),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Text(
            '+Jual',
            style: AppTextStyles.label().copyWith(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: AppColors.charcoal,
            ),
          ),
        ),
      ),
    );
  }
}

/// Pil lokasi di bawah header (mirip "Pilih Lokasimu" pada website).
class _LocationPill extends StatelessWidget {
  const _LocationPill({required this.label, this.onTap});

  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surfacePage,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: AppColors.neutral300),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          height: 38,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(
            children: [
              const Icon(
                Icons.place_outlined,
                size: 16,
                color: AppColors.neutral700,
              ),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.body().copyWith(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: AppColors.neutral700,
                  ),
                ),
              ),
              const Icon(
                Icons.keyboard_arrow_down,
                size: 18,
                color: AppColors.neutral500,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SearchField extends StatelessWidget {
  const _SearchField({
    this.controller,
    required this.focusNode,
    this.onSubmitted,
  });

  final TextEditingController? controller;
  final FocusNode focusNode;
  final ValueChanged<String>? onSubmitted;

  OutlineInputBorder _border(Color color) => OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide(color: color),
      );

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      focusNode: focusNode,
      textInputAction: TextInputAction.search,
      onSubmitted: onSubmitted,
      // Tap di luar search bar -> batal mengetik (tutup keyboard).
      onTapOutside: (_) => focusNode.unfocus(),
      style: AppTextStyles.body(),
      decoration: InputDecoration(
        isDense: true,
        filled: true,
        fillColor: AppColors.surfacePage,
        hintText: 'Cari sepeda, laptop, sofa...',
        hintStyle:
            AppTextStyles.body().copyWith(color: AppColors.textSecondary),
        prefixIcon:
            const Icon(Icons.search, size: 20, color: AppColors.textPrimary),
        contentPadding: const EdgeInsets.symmetric(vertical: 12),
        enabledBorder: _border(AppColors.neutral300),
        focusedBorder: _border(AppColors.charcoal),
      ),
    );
  }
}

class _ProfileButton extends StatelessWidget {
  const _ProfileButton({this.onTap});

  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<UserRole>(
      valueListenable: AuthController.instance.role,
      builder: (context, role, _) {
        if (role == UserRole.guest) {
          return Material(
            color: AppColors.lime,
            borderRadius: BorderRadius.circular(20),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onTap,
              splashColor: AppColors.charcoal.withAlpha(55),
              highlightColor: AppColors.charcoal.withAlpha(50),
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.login_rounded,
                        size: 16, color: AppColors.charcoal),
                    const SizedBox(width: 5),
                    Text(
                      'Masuk',
                      style: AppTextStyles.label().copyWith(
                        fontWeight: FontWeight.w800,
                        color: AppColors.charcoal,
                        fontSize: 12.5,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }

        return ListenableBuilder(
          listenable: ProfileController.instance,
          builder: (context, _) {
            final avatarFile = ProfileController.instance.avatarFile;
            final avatarUrl = ProfileController.instance.currentUser.avatarUrl;

            ImageProvider? avatarImage;
            if (avatarFile != null) {
              if (kIsWeb) {
                avatarImage = appNetworkImageProvider(
                  avatarFile.path,
                  context: context,
                  logicalWidth: 34,
                );
              } else {
                avatarImage = FileImage(avatarFile);
              }
            } else if (avatarUrl != null && avatarUrl.isNotEmpty) {
              if (kIsWeb ||
                  avatarUrl.startsWith('http') ||
                  avatarUrl.startsWith('blob:')) {
                avatarImage = appNetworkImageProvider(
                  avatarUrl,
                  context: context,
                  logicalWidth: 34,
                );
              } else {
                final f = File(avatarUrl);
                if (f.existsSync()) {
                  avatarImage = FileImage(f);
                }
              }
            }

            return Tooltip(
              message: 'Profil',
              child: Material(
                color: AppColors.lime200,
                shape: const CircleBorder(),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: onTap,
                  splashColor: AppColors.charcoal.withAlpha(55),
                  highlightColor: AppColors.charcoal.withAlpha(50),
                  hoverColor: AppColors.charcoal.withAlpha(25),
                  child: SizedBox(
                    width: 34,
                    height: 34,
                    child: avatarImage != null
                        ? Ink.image(
                            image: avatarImage,
                            fit: BoxFit.cover,
                            width: 34,
                            height: 34,
                          )
                        : const Center(
                            child: Icon(
                              Icons.person,
                              size: 20,
                              color: AppColors.textPrimary,
                            ),
                          ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }
}

/// Ikon lonceng dengan badge jumlah notifikasi belum dibaca.
class _NotificationBell extends StatelessWidget {
  const _NotificationBell({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: NotificationController.instance,
      builder: (context, _) {
        final count = NotificationController.instance.unreadCount;
        return SizedBox(
          width: 34,
          height: 34,
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.center,
            children: [
              IconButton(
                onPressed: onTap,
                tooltip: 'Notifikasi',
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints.tightFor(
                  width: 34,
                  height: 34,
                ),
                iconSize: 21,
                color: AppColors.textPrimary,
                icon: const Icon(Icons.notifications_none_rounded),
              ),
              if (count > 0)
                Positioned(
                  right: 1,
                  top: 1,
                  child: IgnorePointer(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 4,
                        vertical: 1,
                      ),
                      constraints: const BoxConstraints(minWidth: 15),
                      decoration: BoxDecoration(
                        color: AppColors.errorBase,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: AppColors.surfacePage,
                          width: 1.5,
                        ),
                      ),
                      child: Text(
                        count > 99 ? '99+' : '$count',
                        textAlign: TextAlign.center,
                        style: AppTextStyles.smallLabel().copyWith(
                          color: AppColors.textOnDark,
                          fontSize: 9,
                          height: 1.2,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

/// Ikon pintasan menuju Dashboard Admin (hanya untuk peran admin).
class _AdminDashboardButton extends StatelessWidget {
  const _AdminDashboardButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 34,
      height: 34,
      child: IconButton(
        onPressed: onTap,
        tooltip: 'Dashboard Admin',
        padding: EdgeInsets.zero,
        constraints: const BoxConstraints.tightFor(width: 34, height: 34),
        iconSize: 21,
        color: AppColors.textPrimary,
        icon: const Icon(Icons.dashboard_outlined),
      ),
    );
  }
}
