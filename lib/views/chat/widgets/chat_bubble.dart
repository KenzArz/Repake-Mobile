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
                      ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: SizedBox(
                          width: 200,
                          child: AppNetworkImage(
                            url: imageUrls.first,
                            fit: BoxFit.cover,
                            loadingBuilder: (_, child, progress) {
                              if (progress == null) return child;
                              return const SizedBox(
                                width: 200,
                                height: 120,
                                child: Center(
                                  child: SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  ),
                                ),
                              );
                            },
                            errorBuilder: (_, __, ___) => _imageFallback(),
                          ),
                        ),
                      ),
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

  Widget _imageFallback() {
    return Container(
      width: 200,
      height: 120,
      alignment: Alignment.center,
      color: AppColors.neutral300,
      child: Text(
        '[Gambar]',
        style: AppTextStyles.caption().copyWith(color: AppColors.textSecondary),
      ),
    );
  }
}
