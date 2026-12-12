import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../theme/app_colors.dart';
import '../../widgets/app_network_image.dart';

/// Slider banner dengan slide kiri/kanan yang mengintip.
/// Kalau [imageUrls] kosong, ditampilkan 3 placeholder abu-abu.
class BannerSlider extends StatefulWidget {
  const BannerSlider({
    super.key,
    this.imageUrls = const [],
    this.height = 200,
    this.autoPlay = true,
  });

  final List<String> imageUrls;
  final double height;
  final bool autoPlay;

  @override
  State<BannerSlider> createState() => _BannerSliderState();
}

class _BannerSliderState extends State<BannerSlider> {
  final _controller = PageController(viewportFraction: 0.92);
  Timer? _timer;
  int _index = 0;

  int get _count => widget.imageUrls.isEmpty ? 3 : widget.imageUrls.length;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Jangan animasikan banner saat tab-nya tersembunyi (IndexedStack tetap
    // membangun semua tab). Visibility.of ikut berubah saat tab diganti.
    _syncTimer(Visibility.of(context));
  }

  @override
  void didUpdateWidget(covariant BannerSlider oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.autoPlay != widget.autoPlay ||
        oldWidget.imageUrls.length != widget.imageUrls.length) {
      _syncTimer(Visibility.of(context));
    }
  }

  void _syncTimer(bool visible) {
    final shouldRun = widget.autoPlay && visible && _count > 1;
    if (shouldRun) {
      _timer ??= Timer.periodic(const Duration(seconds: 4), (_) => _next());
    } else {
      _timer?.cancel();
      _timer = null;
    }
  }

  void _next() {
    if (!_controller.hasClients) return;
    final current = _controller.page?.round() ?? 0;
    final next = current + 1 >= _count ? 0 : current + 1;
    _controller.animateToPage(
      next,
      duration: const Duration(milliseconds: 400),
      curve: Curves.easeInOut,
    );
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: widget.height,
      child: Column(
        children: [
          Expanded(
            child: PageView.builder(
              controller: _controller,
              itemCount: _count,
              onPageChanged: (i) => setState(() => _index = i),
              itemBuilder: (context, i) {
                return Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: widget.imageUrls.isEmpty
                        ? Container(
                            color: AppColors.neutral300,
                            child: const Center(
                              child: Icon(
                                Icons.image_outlined,
                                size: 48,
                                color: AppColors.neutral500,
                              ),
                            ),
                          )
                        : AppNetworkImage(
                            url: widget.imageUrls[i],
                            fit: BoxFit.cover,
                            loadingBuilder: (context, child, loadingProgress) {
                              if (loadingProgress == null) return child;
                              return Container(
                                color: AppColors.neutral200,
                                child: Center(
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    valueColor: const AlwaysStoppedAnimation<Color>(
                                        AppColors.neutral400),
                                    value: loadingProgress.expectedTotalBytes != null
                                        ? loadingProgress.cumulativeBytesLoaded /
                                            loadingProgress.expectedTotalBytes!
                                        : null,
                                  ),
                                ),
                              );
                            },
                            errorBuilder: (_, __, ___) => Container(
                              color: AppColors.neutral300,
                              child: const Center(
                                child: Icon(
                                  Icons.broken_image_outlined,
                                  size: 48,
                                  color: AppColors.neutral500,
                                ),
                              ),
                            ),
                          ),
                  ),
                );
              },
            ),
          ),
          if (_count > 1) ...[
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var i = 0; i < _count; i++)
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 250),
                    margin: const EdgeInsets.symmetric(horizontal: 2),
                    width: i == _index ? 18 : 6,
                    height: 6,
                    decoration: BoxDecoration(
                      color: i == _index
                          ? AppColors.charcoal
                          : AppColors.neutral300,
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
