import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../../../models/CategoryModel.dart';
import '../../../../theme/app_colors.dart';
import '../../../../theme/app_text_styles.dart';

/// Baris kategori yang bisa di-scroll ke samping (lingkaran + label).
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
            if (i > 0) const SizedBox(width: 16),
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
            CircleAvatar(
              radius: 32,
              backgroundColor: AppColors.neutral200,
              child: _buildIcon(),
            ),
            const SizedBox(height: 8),
            Text(
              category.name,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyles.label(),
            ),
          ],
        ),
      ),
    );
  }

  /// Ikon kategori: SVG (dari API) dirender via `flutter_svg`; URL raster
  /// lewat `NetworkImage`; tanpa URL → ikon fallback.
  Widget _buildIcon() {
    final url = category.iconUrl;
    if (url == null || url.isEmpty) {
      return const Icon(
        Icons.category_outlined,
        size: 28,
        color: AppColors.neutral500,
      );
    }
    if (url.toLowerCase().endsWith('.svg')) {
      return ClipOval(
        child: SvgPicture.network(
          url,
          width: 64,
          height: 64,
          fit: BoxFit.cover,
          placeholderBuilder: (_) => const Icon(
            Icons.category_outlined,
            size: 28,
            color: AppColors.neutral500,
          ),
        ),
      );
    }
    return CircleAvatar(
      radius: 32,
      backgroundColor: AppColors.neutral200,
      backgroundImage: NetworkImage(url),
    );
  }
}
