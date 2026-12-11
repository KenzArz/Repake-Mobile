import 'package:flutter/material.dart';

import '../../controllers/AuthController.dart';
import '../../controllers/ProductListController.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_text_styles.dart';
import '../auth/login_popup.dart';
import '../navigation/top_appBar.dart';
import '../product/widgets/product_card.dart';

/// Halaman daftar produk (hasil pencarian, filter kategori/kondisi, dll.)
/// Menggunakan `ProductListController` untuk fetch dari API.
class ProductListScreen extends StatefulWidget {
  const ProductListScreen({this.initialCategorySlug});
  final String? initialCategorySlug;

  @override
  State<ProductListScreen> createState() => _ProductListScreenState();
}

class _ProductListScreenState extends State<ProductListScreen> {
  final _searchController = TextEditingController();
  late final ProductListController _controller;

  @override
  void initState() {
    super.initState();
    _controller = ProductListController();
    if (widget.initialCategorySlug != null &&
        widget.initialCategorySlug!.isNotEmpty) {
      _controller.setCategory(widget.initialCategorySlug!);
    }
    _controller.load();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            TopAppBar(
              scrollController: ScrollController(),
              searchController: _searchController,
              onSearchSubmitted: _controller.setQuery,
              showSearch: true,
              onProfileTap: () {
                if (AuthController.instance.isGuest) {
                  showLoginPopup(context);
                  return;
                }
                // Navigate to own profile (stub)
              },
            ),
            Expanded(
              child: ListenableBuilder(
                listenable: _controller,
                builder: (context, _) {
                  final c = _controller;
                  if (c.status == ListStatus.loading && c.items.isEmpty) {
                    return const _CenterLoading();
                  }
                  if (c.status == ListStatus.error && c.items.isEmpty) {
                    return _CenterError(
                      message: c.error ?? 'Gagal memuat produk.',
                      onRetry: c.load,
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

  Widget _buildContent(ProductListController c) {
    return RefreshIndicator(
      onRefresh: () => c.refresh(),
      child: Padding(
        padding: const EdgeInsets.only(top: 12),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 16),
          children: [
            // Status / jumlah hasil
            Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: Text(
                'Menampilkan ${c.items.length} produk${c.city != null ? ' di ${c.city}' : ''}',
                style: AppTextStyles.caption().copyWith(
                  color: AppColors.textMuted,
                ),
              ),
            ),
            if (c.items.isEmpty) ...[
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 48),
                child: Center(
                  child: Text(
                    'Tidak ada produk yang cocok.',
                    style: AppTextStyles.body(),
                  ),
                ),
              ),
            ] else ...[
              for (int i = 0; i < c.items.length; i += 2) ...[
                if (i > 0) const SizedBox(height: 12),
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(
                        child: ProductCard(
                          product: c.items[i],
                          onTap: () {
                            Navigator.pushNamed(
                              context,
                              '/product_detail',
                              arguments: c.items[i],
                            );
                          },
                          onFavoriteTap: () {
                            // TODO: toggle favorit via API
                          },
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: (i + 1 < c.items.length)
                            ? ProductCard(
                                product: c.items[i + 1],
                                onTap: () {
                                  Navigator.pushNamed(
                                    context,
                                    '/product_detail',
                                    arguments: c.items[i + 1],
                                  );
                                },
                                onFavoriteTap: () {
                                  // TODO: toggle favorit via API
                                },
                              )
                            : const SizedBox.shrink(),
                      ),
                    ],
                  ),
                ),
              ],
            ],
            // Infinite scroll indicator
            if (c.status == ListStatus.loadingMore) ...[
              const Padding(
                padding: EdgeInsets.all(16),
                child: Center(child: CircularProgressIndicator()),
              ),
            ],
            const SizedBox(height: 96),
          ],
        ),
      ),
    );
  }
}

class _CenterLoading extends StatelessWidget {
  const _CenterLoading();
  @override
  Widget build(BuildContext context) => const Center(
        child: CircularProgressIndicator(color: AppColors.lime600),
      );
}

class _CenterError extends StatelessWidget {
  const _CenterError({required this.message, required this.onRetry});
  final String message;
  final VoidCallback onRetry;
  @override
  Widget build(BuildContext context) => Center(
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
