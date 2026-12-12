import 'package:flutter/material.dart';

import '../../../theme/app_colors.dart';
import '../../widgets/app_network_image.dart';

/// Widget Galeri Foto Produk dengan 3 thumbnail vertikal melayang di sisi kiri.
class ProductGallery extends StatelessWidget {
  const ProductGallery({
    super.key,
    required this.images,
    required this.selectedIndex,
    required this.onSelectIndex,
    required this.height,
  });

  final List<String> images;
  final int selectedIndex;
  final ValueChanged<int> onSelectIndex;
  final double height;

  @override
  Widget build(BuildContext context) {
    final activeUrl = images.isNotEmpty ? images[selectedIndex] : '';

    return Container(
      height: height,
      width: double.infinity,
      decoration: BoxDecoration(
        color: AppColors.neutral200,
        borderRadius: BorderRadius.circular(16),
        image: activeUrl.isNotEmpty
            ? DecorationImage(
                image: appNetworkImageProvider(
                  activeUrl,
                  context: context,
                  logicalWidth: MediaQuery.sizeOf(context).width,
                )!,
                fit: BoxFit.cover,
              )
            : null,
      ),
      child: Stack(
        children: [
          // 3 Thumbnail vertikal di sisi kiri gambar utama (sesuai mockup)
          Positioned(
            left: 16,
            bottom: 20,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: List.generate(images.length, (index) {
                final isSelected = selectedIndex == index;
                final thumbnail = appNetworkImageProvider(
                  images[index],
                  context: context,
                  logicalWidth: 62,
                );
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10.0),
                  child: GestureDetector(
                    onTap: () => onSelectIndex(index),
                    child: Container(
                      width: 62,
                      height: 62,
                      decoration: BoxDecoration(
                        color: AppColors.surfaceElevated,
                        borderRadius: BorderRadius.circular(8),
                        border: isSelected
                            ? Border.all(color: AppColors.lime, width: 2.5)
                            : Border.all(
                                color: AppColors.surfaceElevated, width: 1.5),
                        boxShadow: [
                          BoxShadow(
                            color: AppColors.neutral900.withValues(
                              alpha: 0.26,
                            ),
                            blurRadius: 6,
                            offset: const Offset(0, 2),
                          ),
                        ],
                        image: thumbnail == null
                            ? null
                            : DecorationImage(
                                image: thumbnail,
                                fit: BoxFit.cover,
                              ),
                      ),
                    ),
                  ),
                );
              }),
            ),
          ),
        ],
      ),
    );
  }
}
