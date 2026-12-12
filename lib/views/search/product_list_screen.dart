import 'package:flutter/material.dart';

import '../../controllers/AuthController.dart';
import '../../controllers/ProductListController.dart';
import '../../core/api_exception.dart';
import '../../models/CategoryModel.dart';
import '../../models/ProductModel.dart';
import '../../repositories/category_repository.dart';
import '../../repositories/favorite_repository.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_text_styles.dart';
import '../../utils/navigation_helper.dart';
import '../widgets/app_toast.dart';
import '../widgets/location_picker_sheet.dart';
import '../auth/login_popup.dart';
import '../navigation/top_appBar.dart';
import '../product/widgets/product_card.dart';
import '../product/widgets/product_options_sheet.dart';

/// Halaman daftar produk (hasil pencarian, filter kategori/kondisi, dll.)
/// Menggunakan `ProductListController` untuk fetch dari API.
class ProductListScreen extends StatefulWidget {
  const ProductListScreen({
    super.key,
    this.initialCategorySlug,
    this.initialQuery,
  });

  final String? initialCategorySlug;
  final String? initialQuery;

  @override
  State<ProductListScreen> createState() => _ProductListScreenState();
}

class _ProductListScreenState extends State<ProductListScreen> {
  static const _kondisiOptions = [
    'Seperti baru',
    'Dirawat dengan baik',
    'Bekas pakai',
  ];

  final _searchController = TextEditingController();
  final _scrollController = ScrollController();
  late final ProductListController _controller;

  List<CategoryModel> _categories = const [];

  @override
  void initState() {
    super.initState();
    _controller = ProductListController();
    _scrollController.addListener(_onScroll);
    _loadCategories();

    final query = widget.initialQuery?.trim() ?? '';
    if (query.isNotEmpty) {
      _searchController.text = query;
      _controller.setQuery(query);
    } else if (widget.initialCategorySlug != null &&
        widget.initialCategorySlug!.isNotEmpty) {
      _controller.setCategory(widget.initialCategorySlug!);
    } else {
      _controller.load();
    }
  }

  Future<void> _loadCategories() async {
    try {
      final categories = await CategoryRepository().fetchAll();
      if (!mounted) return;
      setState(() => _categories = categories);
    } catch (_) {
      // Abaikan: chip kategori tetap bisa dibuka dengan daftar kosong.
    }
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final position = _scrollController.position;
    if (position.pixels >= position.maxScrollExtent - 300) {
      _controller.loadMore();
    }
  }

  Future<void> _toggleFavorite(ProductModel p) async {
    if (AuthController.instance.isGuest) {
      showLoginPopup(context);
      return;
    }
    _controller.toggleFavoriteLocal(p);
    try {
      final result = await FavoriteRepository().toggle(p.id);
      if (result.isFavorite != !p.isFavorite) {
        _controller.toggleFavoriteLocal(p);
      }
    } on ApiException catch (e) {
      _controller.toggleFavoriteLocal(p);
      if (!mounted) return;
      showAppToast(
        context,
        message: e.displayMessage,
        type: AppToastType.error,
      );
    } catch (_) {
      _controller.toggleFavoriteLocal(p);
    }
  }

  Future<void> _pickLocation() async {
    await showLocationPickerSheet(
      context,
      selectedLabel: _controller.city,
      onSelected: (area) {
        if (area == null) {
          _controller.setLocation();
          return;
        }
        _controller.setLocation(
          kota: area.city.isEmpty ? area.name : area.city,
          lat: area.lat,
          lng: area.lng,
        );
      },
    );
  }

  Future<void> _pickCategories() async {
    if (_categories.isEmpty) await _loadCategories();
    if (!mounted) return;

    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.surfaceElevated,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => SafeArea(
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.symmetric(vertical: 12),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
                child: Text('Pilih Kategori', style: AppTextStyles.h5()),
              ),
              for (final category in _categories)
                CheckboxListTile(
                  value: _controller.categories.contains(category.slug),
                  title: Text(category.name),
                  onChanged: (_) {
                    final slug = category.slug;
                    if (slug == null || slug.isEmpty) return;
                    _controller.toggleCategory(slug);
                    setSheetState(() {});
                  },
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
                child: Row(
                  children: [
                    TextButton(
                      onPressed: () {
                        _controller.setCategory(null);
                        setSheetState(() {});
                      },
                      child: const Text('Reset'),
                    ),
                    const Spacer(),
                    FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.lime,
                        foregroundColor: AppColors.charcoal,
                      ),
                      onPressed: () => Navigator.pop(ctx),
                      child: const Text('Selesai'),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _pickConditions() async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.surfaceElevated,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => SafeArea(
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.symmetric(vertical: 12),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
                child: Text('Kondisi Barang', style: AppTextStyles.h5()),
              ),
              for (final condition in _kondisiOptions)
                CheckboxListTile(
                  value: _controller.conditions.contains(condition),
                  title: Text(condition),
                  onChanged: (_) {
                    _controller.toggleCondition(condition);
                    setSheetState(() {});
                  },
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
                child: Align(
                  alignment: Alignment.centerRight,
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.lime,
                      foregroundColor: AppColors.charcoal,
                    ),
                    onPressed: () => Navigator.pop(ctx),
                    child: const Text('Selesai'),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _pickSort() async {
    const options = <String, String>{
      'terbaru': 'Terbaru',
      'terdekat': 'Terdekat',
      'termurah': 'Termurah',
      'termahal': 'Termahal',
    };
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.surfaceElevated,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.symmetric(vertical: 12),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
              child: Text('Urutkan', style: AppTextStyles.h5()),
            ),
            for (final entry in options.entries)
              RadioListTile<String>(
                value: entry.key,
                groupValue: _controller.sort,
                title: Text(entry.value),
                onChanged: (value) {
                  if (value == null) return;
                  Navigator.pop(ctx);
                  _controller.setSort(value);
                },
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _pickPrice() async {
    final minController = TextEditingController(
      text: _controller.minPrice?.toString() ?? '',
    );
    final maxController = TextEditingController(
      text: _controller.maxPrice?.toString() ?? '',
    );

    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Rentang Harga'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: minController,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Minimal (Rp)',
                prefixText: 'Rp ',
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: maxController,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Maksimal (Rp)',
                prefixText: 'Rp ',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              _controller.setPriceRange();
            },
            child: const Text('Reset'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.lime,
              foregroundColor: AppColors.charcoal,
            ),
            onPressed: () {
              int? parse(String value) {
                final digits = value.replaceAll(RegExp(r'[^0-9]'), '');
                if (digits.isEmpty) return null;
                return int.tryParse(digits);
              }

              Navigator.pop(ctx);
              _controller.setPriceRange(
                min: parse(minController.text),
                max: parse(maxController.text),
              );
            },
            child: const Text('Terapkan'),
          ),
        ],
      ),
    ).whenComplete(() {
      minController.dispose();
      maxController.dispose();
    });
  }

  String _sortLabel(String sort) {
    switch (sort) {
      case 'termurah':
        return 'Termurah';
      case 'termahal':
        return 'Termahal';
      case 'terdekat':
        return 'Terdekat';
      default:
        return 'Terbaru';
    }
  }

  String _priceLabel(ProductListController c) {
    String rupiah(int value) => value.toString().replaceAllMapped(
          RegExp(r'\B(?=(\d{3})+(?!\d))'),
          (_) => '.',
        );
    final min = c.minPrice;
    final max = c.maxPrice;
    if (min == null && max == null) return 'Harga';
    if (min != null && max != null) return 'Rp ${rupiah(min)} – ${rupiah(max)}';
    if (min != null) return '≥ Rp ${rupiah(min)}';
    return '≤ Rp ${rupiah(max!)}';
  }

  String _categoryName(String slug) {
    for (final category in _categories) {
      if (category.slug == slug) return category.name;
    }
    return slug;
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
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
              scrollController: _scrollController,
              searchController: _searchController,
              onSearchSubmitted: _controller.setQuery,
              showSearch: true,
              onProfileTap: () => NavigationHelper.toProfile(context),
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
    final hasFilter = c.categories.isNotEmpty ||
        c.conditions.isNotEmpty ||
        c.city != null ||
        c.minPrice != null ||
        c.maxPrice != null;

    return RefreshIndicator(
      onRefresh: () => c.refresh(),
      child: CustomScrollView(
        controller: _scrollController,
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          // Header statis: judul hasil + baris chip filter + chip aktif.
          // Padding atas/kiri/kanan mengikuti padding ListView sebelumnya
          // (16,16,16,96); bagian bawah ditutup oleh spacer di akhir.
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
            sliver: SliverList(
              delegate: SliverChildListDelegate([
                // Judul hasil, mengikuti website: "N Pencarian untuk 'q'".
                Text(
                  '${c.total} Pencarian'
                  '${c.query != null && c.query!.isNotEmpty ? " untuk '${c.query}'" : ''}',
                  style:
                      AppTextStyles.h4().copyWith(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 14),

                // Baris chip filter.
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      _FilterChipButton(
                        label: 'Kategori',
                        activeCount: c.categories.length,
                        onTap: _pickCategories,
                      ),
                      const SizedBox(width: 8),
                      _FilterChipButton(
                        label: 'Urutkan: ${_sortLabel(c.sort)}',
                        onTap: _pickSort,
                      ),
                      const SizedBox(width: 8),
                      _FilterChipButton(
                        label: 'Kondisi',
                        activeCount: c.conditions.length,
                        onTap: _pickConditions,
                      ),
                      const SizedBox(width: 8),
                      _FilterChipButton(
                        label: _priceLabel(c),
                        active: c.minPrice != null || c.maxPrice != null,
                        onTap: _pickPrice,
                      ),
                      const SizedBox(width: 8),
                      _FilterChipButton(
                        label: c.city ?? 'Lokasi',
                        active: c.city != null,
                        onTap: _pickLocation,
                      ),
                    ],
                  ),
                ),

                // Chip filter aktif yang bisa dihapus.
                if (hasFilter) ...[
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final slug in c.categories)
                        _ActiveChip(
                          label: _categoryName(slug),
                          onRemove: () => c.toggleCategory(slug),
                        ),
                      for (final condition in c.conditions)
                        _ActiveChip(
                          label: condition,
                          onRemove: () => c.toggleCondition(condition),
                        ),
                      if (c.minPrice != null || c.maxPrice != null)
                        _ActiveChip(
                          label: _priceLabel(c),
                          onRemove: () => c.setPriceRange(),
                        ),
                      if (c.city != null)
                        _ActiveChip(
                          label: c.city!,
                          onRemove: () => c.setLocation(),
                        ),
                    ],
                  ),
                ],

                const SizedBox(height: 14),
              ]),
            ),
          ),

          // Daftar produk: satu baris sliver = dua produk, dibangun on demand.
          if (c.items.isEmpty)
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              sliver: SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 48),
                  child: Center(
                    child: Text(
                      'Tidak ada produk yang cocok.',
                      style: AppTextStyles.body(),
                    ),
                  ),
                ),
              ),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              sliver: SliverList(
                delegate: SliverChildBuilderDelegate(
                  (context, rowIndex) => Padding(
                    padding: EdgeInsets.only(top: rowIndex == 0 ? 0 : 12),
                    child: _buildProductRow(c, rowIndex * 2),
                  ),
                  childCount: (c.items.length + 1) ~/ 2,
                ),
              ),
            ),

          // Indikator infinite scroll.
          if (c.status == ListStatus.loadingMore)
            const SliverPadding(
              padding: EdgeInsets.symmetric(horizontal: 16),
              sliver: SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.all(16),
                  child: Center(child: CircularProgressIndicator()),
                ),
              ),
            ),

          // Spacer bawah, menggantikan padding bawah ListView (96).
          const SliverToBoxAdapter(child: SizedBox(height: 96)),
        ],
      ),
    );
  }

  /// Satu baris dua kolom produk yang dimulai dari indeks [i].
  Widget _buildProductRow(ProductListController c, int i) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: ProductCard(
              product: c.items[i],
              onTap: () => NavigationHelper.toProductDetail(
                context,
                c.items[i],
              ),
              onFavoriteTap: () => _toggleFavorite(c.items[i]),
              onMoreTap: () => showProductOptionsSheet(
                context,
                c.items[i],
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: (i + 1 < c.items.length)
                ? ProductCard(
                    product: c.items[i + 1],
                    onTap: () => NavigationHelper.toProductDetail(
                      context,
                      c.items[i + 1],
                    ),
                    onFavoriteTap: () => _toggleFavorite(c.items[i + 1]),
                    onMoreTap: () => showProductOptionsSheet(
                      context,
                      c.items[i + 1],
                    ),
                  )
                : const SizedBox.shrink(),
          ),
        ],
      ),
    );
  }
}

/// Chip filter berbentuk pil dengan opsional jumlah filter aktif.
class _FilterChipButton extends StatelessWidget {
  const _FilterChipButton({
    required this.label,
    required this.onTap,
    this.activeCount = 0,
    this.active = false,
  });

  final String label;
  final VoidCallback onTap;
  final int activeCount;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final highlighted = active || activeCount > 0;
    return Material(
      color: highlighted ? AppColors.lime100 : Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(999),
        side: BorderSide(
          color: highlighted ? AppColors.lime600 : AppColors.neutral300,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label,
                style: AppTextStyles.caption().copyWith(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: AppColors.neutral800,
                ),
              ),
              if (activeCount > 0) ...[
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 5),
                  constraints: const BoxConstraints(minWidth: 17),
                  height: 17,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: AppColors.lime600,
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: Text(
                    '$activeCount',
                    style: AppTextStyles.caption().copyWith(
                      fontSize: 10,
                      height: 1,
                      fontWeight: FontWeight.w800,
                      color: AppColors.charcoal,
                    ),
                  ),
                ),
              ],
              const SizedBox(width: 4),
              const Icon(
                Icons.keyboard_arrow_down,
                size: 16,
                color: AppColors.neutral600,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Chip kecil untuk filter yang sedang aktif, dengan tombol hapus.
class _ActiveChip extends StatelessWidget {
  const _ActiveChip({required this.label, required this.onRemove});

  final String label;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.only(left: 10, right: 4),
      decoration: BoxDecoration(
        color: AppColors.neutral100,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: AppColors.neutral300),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: AppTextStyles.caption().copyWith(
              fontSize: 12,
              color: AppColors.neutral800,
            ),
          ),
          InkWell(
            onTap: onRemove,
            borderRadius: BorderRadius.circular(999),
            child: const Padding(
              padding: EdgeInsets.all(4),
              child: Icon(
                Icons.close,
                size: 14,
                color: AppColors.neutral600,
              ),
            ),
          ),
        ],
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
