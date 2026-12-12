import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../../../models/CategoryModel.dart';
import '../../../../theme/app_colors.dart';
import '../../../../theme/app_text_styles.dart';
import '../../widgets/app_network_image.dart';

/// Baris kategori yang bisa di-scroll ke samping (lingkaran + label).
///
/// Tampilan mengikuti website: lingkaran gradasi gelap dengan ikon terang
/// berukuran 32 px, lalu label kecil di bawahnya.
class CategoryList extends StatelessWidget {
  const CategoryList({super.key, required this.categories, this.onTap});

  final List<CategoryModel> categories;
  final ValueChanged<CategoryModel>? onTap;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (var i = 0; i < categories.length; i++) ...[
            if (i > 0) const SizedBox(width: 14),
            _CategoryItem(
              category: categories[i],
              onTap: onTap == null ? null : () => onTap!(categories[i]),
            ),
          ],
        ],
      ),
    );
  }
}

class _CategoryItem extends StatelessWidget {
  const _CategoryItem({required this.category, this.onTap});

  final CategoryModel category;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: SizedBox(
        width: 72,
        child: Column(
          children: [
            Container(
              width: 64,
              height: 64,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: const RadialGradient(
                  center: Alignment(-0.4, -0.5),
                  radius: 0.95,
                  colors: [AppColors.neutral700, AppColors.neutral900],
                ),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.lime.withValues(alpha: 0.22),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: _buildIcon(),
            ),
            const SizedBox(height: 8),
            Text(
              category.name,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyles.caption().copyWith(
                fontSize: 12,
                height: 1.15,
                fontWeight: FontWeight.w600,
                color: AppColors.neutral700,
              ),
            ),
          ],
        ),
      ),
    );
  }

  String get _initials {
    final name = category.name.trim();
    if (name.isEmpty) return '?';
    return name.substring(0, name.length >= 2 ? 2 : 1).toUpperCase();
  }

  Widget _buildInitials() {
    return Text(
      _initials,
      style: AppTextStyles.label().copyWith(
        fontSize: 14,
        fontWeight: FontWeight.w800,
        color: AppColors.lime,
      ),
    );
  }

  /// Ikon kategori: SVG (dari API) dirender via `flutter_svg`; URL raster
  /// lewat `Image.network`; tanpa URL → inisial nama.
  Widget _buildIcon() {
    final url = category.iconUrl;
    if (url == null || url.isEmpty) return _buildInitials();

    if (url.toLowerCase().endsWith('.svg')) {
      return SvgPicture.network(
        url,
        width: 32,
        height: 32,
        fit: BoxFit.contain,
        placeholderBuilder: (_) => _buildInitials(),
      );
    }

    return SizedBox(
      width: 32,
      height: 32,
      child: AppNetworkImage(
        url: url,
        fit: BoxFit.contain,
        errorBuilder: (_, __, ___) => _buildInitials(),
      ),
    );
  }
}
