import 'package:flutter/material.dart';

import '../../controllers/AuthController.dart';
import '../../controllers/HomeController.dart';
import '../../models/ProductModel.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_text_styles.dart';
import '../../utils/navigation_helper.dart';
import '../auth/login_popup.dart';
import '../navigation/top_appBar.dart';
import '../product/widgets/product_card.dart';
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
    HomeController.instance.load();
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  void _toggleFavorite(ProductModel p) {
    if (AuthController.instance.isGuest) {
      showLoginPopup(context);
      return;
    }
    HomeController.instance.toggleFavoriteLocal(p);
  }

  Widget _card(ProductModel p) {
    return ProductCard(
      product: p,
      onTap: () => NavigationHelper.toProductDetail(context, p),
      onFavoriteTap: () => _toggleFavorite(p),
      onMoreTap: () {
        // TODO: menu "Laporkan" dll.
      },
    );
  }

  Widget _sectionTitle(String text) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 24, 16, 12),
      child: Text(text, style: AppTextStyles.h4()),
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
                NavigationHelper.toProductList(context);
                // _searchController.text = query; // handled by controller
              },
              onProfileTap: () => NavigationHelper.toProfile(context),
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
                      onRetry: () => c.load(),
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
      onRefresh: () => c.load(silent: true),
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
              child: _sectionTitle('Ada di Dekat Kamu'),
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

          SliverToBoxAdapter(child: _sectionTitle('Baru di Repake')),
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