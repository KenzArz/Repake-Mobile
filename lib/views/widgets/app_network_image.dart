import 'package:flutter/material.dart';

/// Batas atas lebar decode (px) agar gambar besar tidak pernah didecode
/// mentah-mentah walau constraint layout-nya tak terbatas.
const int _maxDecodeWidth = 1600;

/// Gambar jaringan yang otomatis di-decode sesuai ukuran render.
///
/// Backend mengirim gambar beresolusi tinggi (banner 2752x1536, produk
/// 1600x1200, avatar 1079x1027). Tanpa `cacheWidth`, Flutter men-decode
/// seluruh piksel tersebut ke memori/GPU meski hanya digambar 24-345dp,
/// yang membuat scroll berat. Widget ini membaca lebar dari `LayoutBuilder`
/// lalu mengalikannya dengan device pixel ratio supaya decode tetap tajam
/// tetapi jauh lebih kecil.
class AppNetworkImage extends StatelessWidget {
  const AppNetworkImage({
    super.key,
    required this.url,
    this.fit = BoxFit.cover,
    this.alignment = Alignment.center,
    this.loadingBuilder,
    this.errorBuilder,
    this.frameBuilder,
    this.filterQuality = FilterQuality.low,
  });

  final String url;
  final BoxFit fit;
  final AlignmentGeometry alignment;
  final ImageLoadingBuilder? loadingBuilder;
  final ImageErrorWidgetBuilder? errorBuilder;
  final ImageFrameBuilder? frameBuilder;
  final FilterQuality filterQuality;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final cacheWidth = _decodeWidth(context, constraints);
        return Image.network(
          url,
          fit: fit,
          alignment: alignment,
          cacheWidth: cacheWidth,
          filterQuality: filterQuality,
          loadingBuilder: loadingBuilder,
          errorBuilder: errorBuilder,
          frameBuilder: frameBuilder,
        );
      },
    );
  }
}

/// `ImageProvider` yang sudah diperkecil untuk `CircleAvatar`,
/// `DecorationImage`, dan `Image` biasa (yang tidak memakai widget di atas).
///
/// [logicalWidth] adalah ukuran tampil dalam dp (mis. diameter avatar).
/// Hanya lebar yang dibatasi agar rasio aspek tetap terjaga.
ImageProvider? appNetworkImageProvider(
  String? url, {
  required BuildContext context,
  required double logicalWidth,
}) {
  final trimmed = url?.trim() ?? '';
  if (trimmed.isEmpty) return null;

  final dpr = MediaQuery.devicePixelRatioOf(context);
  final width = (logicalWidth * dpr).round().clamp(1, _maxDecodeWidth);
  return ResizeImage(
    NetworkImage(trimmed),
    width: width,
    allowUpscaling: false,
  );
}

/// Hitung lebar decode (px) dari constraint layout saat ini.
int? _decodeWidth(BuildContext context, BoxConstraints constraints) {
  if (!constraints.hasBoundedWidth || !constraints.maxWidth.isFinite) {
    return null;
  }
  if (constraints.maxWidth <= 0) return null;

  final dpr = MediaQuery.devicePixelRatioOf(context);
  final width = (constraints.maxWidth * dpr).round();
  if (width <= 0) return null;
  return width.clamp(1, _maxDecodeWidth);
}
