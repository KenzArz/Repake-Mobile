import 'package:flutter/material.dart';

import '../../../theme/app_colors.dart';
import '../../../theme/app_text_styles.dart';
import '../../widgets/app_network_image.dart';

/// Bubble chat text biasa (bukan offer).
///
/// Bila [imageUrls] berisi, gambar pertama ditampilkan di atas teks.
/// Untuk pesan gambar tanpa teks, tampil thumbnail (fallback `[Gambar]`).
class ChatBubble extends StatelessWidget {
  const ChatBubble({
    super.key,
    required this.message,
    required this.isMe,
    required this.timestamp,
    this.imageUrls = const [],
  });

  final String message;
  final bool isMe; // true = pesan dari current user
  final DateTime timestamp;
  final List<String> imageUrls;

  bool get _hasImage => imageUrls.isNotEmpty;
  bool get _hasText => message.trim().isNotEmpty;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Row(
        mainAxisAlignment:
            isMe ? MainAxisAlignment.end : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Avatar lawan bicara (hanya untuk pesan mereka)
          if (!isMe) ...[
            Container(
              width: 28,
              height: 28,
              margin: const EdgeInsets.only(right: 8, top: 4),
              decoration: BoxDecoration(
                color: AppColors.neutral300,
                shape: BoxShape.circle,
                border: Border.all(color: AppColors.borderDefault, width: 0.5),
              ),
              child: const Icon(
                Icons.person,
                size: 16,
                color: AppColors.textSecondary,
              ),
            ),
          ],

          // Bubble
          LayoutBuilder(
            builder: (context, constraints) {
              return Container(
                constraints: BoxConstraints(
                  maxWidth: MediaQuery.sizeOf(context).width * 0.75,
                ),
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: isMe ? AppColors.lime500 : AppColors.neutral200,
                  borderRadius: BorderRadius.only(
                    topLeft: const Radius.circular(16),
                    topRight: const Radius.circular(16),
                    bottomLeft: Radius.circular(isMe ? 16 : 4),
                    bottomRight: Radius.circular(isMe ? 4 : 16),
                  ),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (_hasImage) ...[
                      _buildImageGrid(),
                      if (_hasText) const SizedBox(height: 6),
                    ],
                    if (_hasText)
                      Text(
                        message,
                        style: AppTextStyles.body().copyWith(
                          fontSize: 15,
                          fontWeight: FontWeight.w500,
                          color:
                              isMe ? AppColors.charcoal : AppColors.textPrimary,
                        ),
                      )
                    else if (!_hasImage)
                      Text(
                        '[Gambar]',
                        style: AppTextStyles.body().copyWith(
                          fontSize: 15,
                          fontWeight: FontWeight.w500,
                          color:
                              isMe ? AppColors.charcoal : AppColors.textPrimary,
                        ),
                      ),
                  ],
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  /// Satu gambar tampil besar; beberapa gambar tampil sebagai grid 2 kolom
  /// dengan maksimal 4 petak dan penanda "+N" untuk sisanya.
  Widget _buildImageGrid() {
    if (imageUrls.length == 1) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: SizedBox(
          width: 200,
          child: AspectRatio(
            aspectRatio: 4 / 3,
            child: _image(imageUrls.first),
          ),
        ),
      );
    }

    if (imageUrls.length == 2) {
      return SizedBox(
        width: 220,
        child: Row(
          children: [
            Expanded(child: AspectRatio(aspectRatio: 1, child: _tile(0))),
            const SizedBox(width: 4),
            Expanded(child: AspectRatio(aspectRatio: 1, child: _tile(1))),
          ],
        ),
      );
    }

    if (imageUrls.length == 3) {
      return SizedBox(
        width: 220,
        height: 144,
        child: Row(
          children: [
            SizedBox(width: 144, height: 144, child: _tile(0)),
            const SizedBox(width: 4),
            Expanded(
              child: Column(
                children: [
                  Expanded(child: _tile(1)),
                  const SizedBox(height: 4),
                  Expanded(child: _tile(2)),
                ],
              ),
            ),
          ],
        ),
      );
    }

    final visible = imageUrls.take(4).toList();
    final remaining = imageUrls.length - visible.length;

    return SizedBox(
      width: 220,
      child: GridView.count(
        crossAxisCount: 2,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        mainAxisSpacing: 4,
        crossAxisSpacing: 4,
        children: [
          for (var index = 0; index < visible.length; index++)
            _tile(
              index,
              remaining: index == visible.length - 1 ? remaining : 0,
            ),
        ],
      ),
    );
  }

  /// Satu petak gambar dengan sudut membulat; petak terakhir pada grid
  /// menampilkan sisa gambar bila lebih dari empat.
  Widget _tile(int index, {int remaining = 0}) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: Stack(
        fit: StackFit.expand,
        children: [
          _image(imageUrls[index]),
          if (remaining > 0)
            Container(
              color: Colors.black.withValues(alpha: 0.45),
              alignment: Alignment.center,
              child: Text(
                '+$remaining',
                style: AppTextStyles.h4().copyWith(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _image(String url) {
    return AppNetworkImage(
      url: url,
      fit: BoxFit.cover,
      loadingBuilder: (_, child, progress) {
        if (progress == null) return child;
        return Container(
          color: AppColors.neutral300,
          alignment: Alignment.center,
          child: const SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
        );
      },
      errorBuilder: (_, __, ___) => _imageFallback(),
    );
  }

  Widget _imageFallback() {
    return Container(
      alignment: Alignment.center,
      color: AppColors.neutral300,
      child: Text(
        '[Gambar]',
        style: AppTextStyles.caption().copyWith(color: AppColors.textSecondary),
      ),
    );
  }
}
