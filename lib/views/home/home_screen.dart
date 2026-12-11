import 'package:flutter/material.dart';

import '../../controllers/AuthController.dart';
import '../../controllers/HomeController.dart';
import '../../controllers/ProfileController.dart';
import '../../core/api_exception.dart';
import '../../models/CodAreaModel.dart';
import '../../models/ProductModel.dart';
import '../../repositories/cod_area_repository.dart';
import '../../repositories/favorite_repository.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_text_styles.dart';
import '../../utils/navigation_helper.dart';
import '../auth/login_popup.dart';
import '../navigation/top_appBar.dart';
import '../product/widgets/product_card.dart';
import '../product/widgets/product_options_sheet.dart';
import 'widgets/banner_slider.dart';
import 'widgets/category_list.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _scrollController = ScrollController();
  final _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadForCurrentUser();
    AuthController.instance.role.addListener(_onRoleChanged);
  }

  void _onRoleChanged() {
    if (AuthController.instance.isUser) _loadForCurrentUser(force: true);
  }

  /// Beranda mengikuti kota profil (preset area COD) bila sudah login.
  void _loadForCurrentUser({bool force = false}) {
    final user = ProfileController.instance.currentUser;
    final kota = AuthController.instance.isUser && user.location.isNotEmpty
        ? user.location
        : null;
    HomeController.instance.load(kota: kota, force: force);
  }

  @override
  void dispose() {
    AuthController.instance.role.removeListener(_onRoleChanged);
    _scrollController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _pickLocation() async {
    List<CodAreaModel> areas;
    try {
      areas = await CodAreaRepository().fetchAll();
    } catch (_) {
      areas = CodAreaRepository.fallback;
    }
    if (!mounted) return;

    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.surfaceElevated,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.symmetric(vertical: 12),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
              child: Text('Pilih Lokasi', style: AppTextStyles.h5()),
            ),
            ListTile(
              leading: const Icon(Icons.public),
              title: const Text('Semua Lokasi'),
              onTap: () {
                Navigator.pop(sheetContext);
                HomeController.instance.clearLocation();
                HomeController.instance.load(force: true);
              },
            ),
            const Divider(height: 1),
            for (final area in areas)
              ListTile(
                leading: const Icon(Icons.place_outlined),
                title: Text(area.name),
                subtitle: area.city.isEmpty ? null : Text(area.city),
                onTap: () {
                  Navigator.pop(sheetContext);
                  HomeController.instance.setLocation(
                    kota: area.city,
                    lat: area.lat,
                    lng: area.lng,
                  );
                },
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _toggleFavorite(ProductModel p) async {
    if (AuthController.instance.isGuest) {
      showLoginPopup(context);
      return;
    }

    // Optimistis: UI langsung berubah, dikembalikan bila request gagal.
    HomeController.instance.toggleFavoriteLocal(p);
    try {
      final result = await FavoriteRepository().toggle(p.id);
      final serverState = result.isFavorite;
      if (serverState != !p.isFavorite) {
        HomeController.instance.toggleFavoriteLocal(p);
      }
    } on ApiException catch (e) {
      HomeController.instance.toggleFavoriteLocal(p);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.displayMessage),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (_) {
      HomeController.instance.toggleFavoriteLocal(p);
    }
  }

  Widget _card(ProductModel p) {
    return ProductCard(
      product: p,
      onTap: () => NavigationHelper.toProductDetail(context, p),
      onFavoriteTap: () => _toggleFavorite(p),
      onMoreTap: () => showProductOptionsSheet(context, p),
    );
  }

  Widget _sectionTitle(String text, {VoidCallback? onTap}) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 24, 16, 12),
      child: Row(
        children: [
          Expanded(child: Text(text, style: AppTextStyles.h4())),
          if (onTap != null)
            InkWell(
              onTap: onTap,
              borderRadius: BorderRadius.circular(999),
              child: const Padding(
                padding: EdgeInsets.all(4),
                child: Icon(
                  Icons.chevron_right_rounded,
                  size: 22,
                  color: AppColors.neutral600,
                ),
              ),
            ),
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
            ListenableBuilder(
              listenable: HomeController.instance,
              builder: (context, _) {
                final selectedKota = HomeController.instance.kota;
                return TopAppBar(
                  scrollController: _scrollController,
                  searchController: _searchController,
                  initiallyExpanded: false,
                  showLocation: true,
                  locationLabel: (selectedKota == null || selectedKota.isEmpty)
                      ? 'Pilih Lokasimu'
                      : selectedKota,
                  onLocationTap: _pickLocation,
                  onSearchSubmitted: (query) {
                    NavigationHelper.toProductList(
                      context,
                      initialQuery: query,
                    );
                  },
                  onProfileTap: () => NavigationHelper.toProfile(context),
                );
              },
            ),
            Expanded(
              child: ListenableBuilder(
                listenable: HomeController.instance,
                builder: (context, _) {
                  final c = HomeController.instance;
                  if (c.status == HomeStatus.loading) return const _Loading();
                  if (c.status == HomeStatus.error && !c.hasData) {
                    return _Error(
                      message: c.error ?? 'Gagal memuat data.',
                      onRetry: () => _loadForCurrentUser(force: true),
                    );
                  }
                  return _buildContent(c);
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildContent(HomeController c) {
    final bannerUrls = [
      for (final b in c.banners)
        if (b.imagePath != null && b.imagePath!.isNotEmpty) b.imagePath!,
    ];
    final rowCount = (c.latest.length + 1) ~/ 2;

    return RefreshIndicator(
      onRefresh: () => c.load(silent: true, force: true),
      child: CustomScrollView(
        controller: _scrollController,
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.only(top: 12),
              child: bannerUrls.isNotEmpty
                  ? BannerSlider(imageUrls: bannerUrls)
                  : const BannerSlider(),
            ),
          ),

          SliverToBoxAdapter(child: _sectionTitle('Mau cari apa?')),
          SliverToBoxAdapter(
            child: CategoryList(
              categories: c.categories,
              onTap: (category) {
                NavigationHelper.toProductList(
                  context,
                  initialCategorySlug: category.slug,
                );
              },
            ),
          ),

          if (c.nearby.isNotEmpty) ...[
            SliverToBoxAdapter(
              child: _sectionTitle(
                'Ada di dekat kamu',
                onTap: () => NavigationHelper.toProductList(context),
              ),
            ),
            SliverToBoxAdapter(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (var i = 0; i < c.nearby.length; i++) ...[
                        if (i > 0) const SizedBox(width: 12),
                        SizedBox(width: 175, child: _card(c.nearby[i])),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ],

          SliverToBoxAdapter(
            child: _sectionTitle(
              'Baru di RePake',
              onTap: () => NavigationHelper.toProductList(context),
            ),
          ),
          if (c.latest.isEmpty)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Center(
                  child: Text(
                    'Belum ada produk dijual.',
                    style: AppTextStyles.body(),
                  ),
                ),
              ),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              sliver: SliverList(
                delegate: SliverChildBuilderDelegate(
                  (context, row) {
                    final a = c.latest[row * 2];
                    final bIndex = row * 2 + 1;
                    final b = bIndex < c.latest.length ? c.latest[bIndex] : null;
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

          const SliverToBoxAdapter(child: SizedBox(height: 96)),
        ],
      ),
    );
  }
}

class _Loading extends StatelessWidget {
  const _Loading();
  @override
  Widget build(BuildContext context) {
    return const Center(
      child: CircularProgressIndicator(color: AppColors.lime600),
    );
  }
}

class _Error extends StatelessWidget {
  const _Error({required this.message, required this.onRetry});
  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(message,
                textAlign: TextAlign.center, style: AppTextStyles.body()),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: onRetry,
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
}