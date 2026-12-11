import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../controllers/AuthController.dart';
import '../../controllers/FavoriteController.dart';
import '../../models/ProductModel.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_text_styles.dart';
import '../../utils/navigation_helper.dart';
import '../auth/login_popup.dart';
import '../navigation/main_shell.dart';
import '../navigation/top_appBar.dart';
import '../product/widgets/product_card.dart';
import '../product/widgets/product_options_sheet.dart';

/// Halaman Favorite - Menampilkan daftar produk yang sudah di-favorite user.
/// Layout menggunakan grid 2 kolom yang KONSISTEN dengan landing page (home_screen).
class FavoriteScreen extends StatefulWidget {
  const FavoriteScreen({super.key, this.tabIndex = 1});

  /// Indeks tab Favorit di navbar. Dipakai untuk memuat ulang daftar setiap
  /// kali tab dibuka, karena IndexedStack tidak membangun ulang halaman.
  final int tabIndex;

  @override
  State<FavoriteScreen> createState() => _FavoriteScreenState();
}

class _FavoriteScreenState extends State<FavoriteScreen> {
  final _scrollController = ScrollController();
  final _searchController = TextEditingController();
  final _controller = FavoriteController();

  /// ID produk yang sedang diproses agar tap ganda tidak memicu dua request.
  final Set<String> _pending = <String>{};

  String _query = '';

  ValueListenable<int>? _tabIndex;

  @override
  void initState() {
    super.initState();
    AuthController.instance.role.addListener(_onRoleChanged);
    if (AuthController.instance.isGuest) {
      _controller.reset();
    } else {
      _controller.load();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final notifier = MainShellScope.maybeOf(context)?.tabIndex;
    if (notifier != _tabIndex) {
      _tabIndex?.removeListener(_onTabChanged);
      _tabIndex = notifier;
      _tabIndex?.addListener(_onTabChanged);
    }
  }

  /// Muat ulang favorit saat tab ini dibuka (mis. setelah menekan hati di
  /// beranda atau katalog).
  void _onTabChanged() {
    if (_tabIndex?.value != widget.tabIndex) return;
    if (AuthController.instance.isGuest) return;
    _controller.load(silent: true);
  }

  void _onRoleChanged() {
    if (AuthController.instance.isGuest) {
      _controller.reset();
    } else {
      _controller.load();
    }
  }

  @override
  void dispose() {
    _tabIndex?.removeListener(_onTabChanged);
    AuthController.instance.role.removeListener(_onRoleChanged);
    _controller.dispose();
    _scrollController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _toggleFavorite(ProductModel p) async {
    // Cek guest dulu
    if (AuthController.instance.isGuest) {
      showLoginPopup(
        context,
        onSuccess: () => _controller.load(),
      );
      return;
    }

    if (!_pending.add(p.id)) return;

    final isStillFavorite = await _controller.toggle(p);
    _pending.remove(p.id);

    if (!mounted) return;

    if (!isStillFavorite && _controller.error != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _controller.error!,
            style: AppTextStyles.body().copyWith(fontWeight: FontWeight.w600),
          ),
          backgroundColor: AppColors.errorBase,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        ),
      );
      return;
    }

    // Produk masih favorit (mis. hasil undo) - tidak perlu snackbar.
    if (isStillFavorite) return;

    // Show snackbar feedback dengan undo action
    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          '💔 Produk dihapus dari Favorit',
          style: AppTextStyles.body().copyWith(
            color: AppColors.textOnDark,
            fontWeight: FontWeight.w600,
          ),
        ),
        backgroundColor: AppColors.charcoal,
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        duration: const Duration(seconds: 4),
        // Flutter 3.50 membuat SnackBar dengan action persisten secara default;
        // paksa tetap menutup otomatis agar tidak menutupi konten.
        persist: false,
        action: SnackBarAction(
          label: 'BATAL',
          textColor: AppColors.lime,
          onPressed: () async {
            // Toggle ulang lewat API lalu kembalikan ke posisi semula.
            final restored = await _controller.toggle(p);
            if (!mounted || restored) return;
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  _controller.error ?? 'Gagal mengembalikan produk favorit.',
                ),
                backgroundColor: AppColors.errorBase,
                behavior: SnackBarBehavior.floating,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _card(ProductModel p) {
    return ProductCard(
      product: p,
      onTap: () => NavigationHelper.toProductDetail(context, p),
      onFavoriteTap: () => _toggleFavorite(p),
      onMoreTap: () => showProductOptionsSheet(context, p),
    );
  }

  Widget _sectionTitle(String text, {String? subtitle}) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 24, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(text, style: AppTextStyles.h4()),
          if (subtitle != null) ...[
            const SizedBox(height: 4),
            Text(
              subtitle,
              style: AppTextStyles.body().copyWith(
                fontSize: 13,
                color: AppColors.neutral600,
              ),
            ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            TopAppBar(
              scrollController: _scrollController,
              searchController: _searchController,
              onSearchSubmitted: (query) {
                setState(() => _query = query.trim());
              },
              onProfileTap: () => NavigationHelper.toProfile(context),
            ),
            Expanded(
              child: ListenableBuilder(
                listenable: _controller,
                builder: (context, _) {
                  if (_controller.status == FavoriteStatus.loading &&
                      _controller.isEmpty) {
                    return const Center(
                      child: CircularProgressIndicator(color: AppColors.lime600),
                    );
                  }

                  if (_controller.status == FavoriteStatus.error &&
                      _controller.isEmpty) {
                    return _buildErrorState(
                      _controller.error ?? 'Gagal memuat produk favorit.',
                    );
                  }

                  return _buildContent();
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildContent() {
    final normalizedQuery = _query.toLowerCase();
    final items = normalizedQuery.isEmpty
        ? _controller.items
        : _controller.items
            .where((p) => p.title.toLowerCase().contains(normalizedQuery))
            .toList();
    final rowCount = (items.length + 1) ~/ 2;

    return RefreshIndicator(
      color: AppColors.lime600,
      onRefresh: () async {
        if (AuthController.instance.isGuest) return;
        await _controller.load(silent: true);
      },
      child: CustomScrollView(
        controller: _scrollController,
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          if (items.isEmpty)
            SliverFillRemaining(
              hasScrollBody: false,
              child: _buildEmptyState(searching: normalizedQuery.isNotEmpty),
            )
          else ...[
            // Header dengan jumlah item
            SliverToBoxAdapter(
              child: _sectionTitle(
                'Produk Favorit',
                subtitle: '${items.length} produk tersimpan',
              ),
            ),

            // Grid 2 kolom - SAMA PERSIS dengan landing page
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              sliver: SliverList(
                delegate: SliverChildBuilderDelegate(
                  (context, row) {
                    final a = items[row * 2];
                    final bIndex = row * 2 + 1;
                    final b = bIndex < items.length ? items[bIndex] : null;
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: IntrinsicHeight(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Expanded(child: _card(a)),
                            const SizedBox(width: 12),
                            Expanded(
                              child: b != null
                                  ? _card(b)
                                  : const SizedBox.shrink(),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                  childCount: rowCount,
                ),
              ),
            ),

            // Ruang kosong di bawah supaya tidak tertutup navbar
            const SliverToBoxAdapter(child: SizedBox(height: 96)),
          ],
        ],
      ),
    );
  }

  /// Error state ketika daftar favorit gagal dimuat.
  Widget _buildErrorState(String message) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.cloud_off_rounded,
              size: 48,
              color: AppColors.neutral400,
            ),
            const SizedBox(height: 16),
            Text(
              message,
              textAlign: TextAlign.center,
              style: AppTextStyles.body(),
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: () => _controller.load(),
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.lime500,
                foregroundColor: AppColors.charcoal,
              ),
              child: const Text('Coba lagi'),
            ),
          ],
        ),
      ),
    );
  }

  /// Empty state ketika belum ada produk favorite
  Widget _buildEmptyState({bool searching = false}) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // Icon besar
            Container(
              width: 120,
              height: 120,
              decoration: const BoxDecoration(
                color: AppColors.neutral100,
                shape: BoxShape.circle,
              ),
              child: Icon(
                searching ? Icons.search_off_rounded : Icons.favorite_border,
                size: 60,
                color: AppColors.neutral400,
              ),
            ),
            const SizedBox(height: 24),

            // Judul
            Text(
              AuthController.instance.isGuest
                  ? 'Masuk untuk Favorit'
                  : (searching
                      ? 'Favorit Tidak Ditemukan'
                      : 'Belum Ada Favorit'),
              style: AppTextStyles.h3().copyWith(
                fontWeight: FontWeight.bold,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 12),

            // Deskripsi
            Text(
              AuthController.instance.isGuest
                  ? 'Masuk ke RePake untuk menyimpan dan melihat produk favoritmu.'
                  : (searching
                      ? 'Tidak ada produk favorit yang cocok dengan pencarianmu.'
                      : 'Kamu belum menambahkan produk ke favorit.\nMulai jelajahi dan tandai produk yang kamu suka!'),
              style: AppTextStyles.body().copyWith(
                color: AppColors.neutral600,
                height: 1.5,
              ),
              textAlign: TextAlign.center,
            ),
            if (!searching) ...[
              const SizedBox(height: 32),

              // Tombol CTA
              FilledButton.icon(
                onPressed: AuthController.instance.isGuest
                    ? () => showLoginPopup(
                          context,
                          onSuccess: () => _controller.load(),
                        )
                    : () {
                        final shell = MainShellScope.maybeOf(context);
                        if (shell != null) {
                          shell.selectTab(0);
                        } else {
                          Navigator.of(context).popUntil((r) => r.isFirst);
                        }
                      },
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.lime,
                  foregroundColor: AppColors.charcoal,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 32,
                    vertical: 16,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                icon: Icon(
                  AuthController.instance.isGuest
                      ? Icons.login_rounded
                      : Icons.explore_outlined,
                ),
                label: Text(
                  AuthController.instance.isGuest
                      ? 'Masuk ke RePake'
                      : 'Jelajahi Produk',
                  style: AppTextStyles.label().copyWith(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
