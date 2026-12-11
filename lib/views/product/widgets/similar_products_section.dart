import 'package:flutter/material.dart';

import '../../../models/ProductModel.dart';
import '../../../theme/app_colors.dart';
import '../../../theme/app_text_styles.dart';
import '../../../utils/navigation_helper.dart';
import 'product_card.dart';

/// Bagian Rekomendasi "Produk yang Mirip" yang responsif (Row untuk Desktop, Horizontal scroll untuk Mobile).
class SimilarProductsSection extends StatelessWidget {
  const SimilarProductsSection({
    super.key,
    required this.similarProducts,
    required this.isWide,
    required this.onProductTap,
    required this.onFavoriteTap,
    required this.onReportTap,
  });

  final List<ProductModel> similarProducts;
  final bool isWide;
  final ValueChanged<ProductModel> onProductTap;
  final ValueChanged<ProductModel> onFavoriteTap;
  final VoidCallback onReportTap;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Produk yang Mirip',
          style: AppTextStyles.h5().copyWith(
            fontWeight: FontWeight.w700,
            color: AppColors.charcoal,
          ),
        ),
        const SizedBox(height: 16),
        if (similarProducts.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
            decoration: BoxDecoration(
              color: AppColors.surfaceElevated,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.neutral200),
            ),
            child: Column(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: const BoxDecoration(
                    color: AppColors.neutral100,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.inventory_2_outlined,
                    size: 22,
                    color: AppColors.neutral500,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'Belum ada produk yang mirip',
                  textAlign: TextAlign.center,
                  style: AppTextStyles.label().copyWith(
                    fontWeight: FontWeight.w800,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Saat ini belum ada barang lain dalam kategori serupa '
                  'yang tersedia.',
                  textAlign: TextAlign.center,
                  style: AppTextStyles.caption().copyWith(
                    color: AppColors.textMuted,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 16),
                OutlinedButton(
                  onPressed: () => NavigationHelper.toProductList(context),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.charcoal,
                    side: const BorderSide(color: AppColors.neutral300),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 10,
                    ),
                  ),
                  child: Text(
                    'Jelajah Semua Produk',
                    style: AppTextStyles.label().copyWith(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          )
        else if (isWide)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (int i = 0; i < similarProducts.length; i++) ...[
                if (i > 0) const SizedBox(width: 16),
                Expanded(
                  child: ProductCard(
                    product: similarProducts[i],
                    onTap: () => onProductTap(similarProducts[i]),
                    onFavoriteTap: () => onFavoriteTap(similarProducts[i]),
                    onMoreTap: onReportTap,
                  ),
                ),
              ],
            ],
          )
        else
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (int i = 0; i < similarProducts.length; i++) ...[
                  if (i > 0) const SizedBox(width: 14),
                  SizedBox(
                    width: 210,
                    child: ProductCard(
                      product: similarProducts[i],
                      onTap: () => onProductTap(similarProducts[i]),
                      onFavoriteTap: () => onFavoriteTap(similarProducts[i]),
                      onMoreTap: onReportTap,
                    ),
                  ),
                ],
              ],
            ),
          ),
      ],
    );
  }
}
