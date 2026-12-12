import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:image/image.dart' as img;
import 'package:path_provider/path_provider.dart';

import '../../../theme/app_colors.dart';
import '../../../theme/app_text_styles.dart';

/// Editor foto chat: crop, blur area sensitif, dan spidol warna.
///
/// Perilaku mengikuti editor foto website (`resources/js/chat-image-editor.js`):
/// - Crop dengan rasio bebas / 1:1 / 4:3 / 16:9.
/// - Blur kuas untuk menutup bagian sensitif.
/// - Spidol 8 warna preset dengan ukuran kuas 2–20.
/// - Undo, reset, dan hasil akhir disimpan sebagai JPEG kualitas 85.
///
/// Halaman ini mengembalikan path file hasil edit lewat `Navigator.pop`.
class ChatImageEditorPage extends StatefulWidget {
  const ChatImageEditorPage({
    super.key,
    required this.sourcePath,
    required this.fileName,
  });

  final String sourcePath;
  final String fileName;

  @override
  State<ChatImageEditorPage> createState() => _ChatImageEditorPageState();
}

class _ChatImageEditorPageState extends State<ChatImageEditorPage> {
  static const _maxSide = 1920;
  static const _minCropSide = 24.0;

  static const _colors = <Color>[
    Color(0xFF4B4B4B),
    Color(0xFFA6A6A6),
    Color(0xFFFFFFFF),
    Color(0xFF29B6F6),
    Color(0xFF4CAF50),
    Color(0xFFAB7BFF),
    Color(0xFFFF9800),
    Color(0xFFF44336),
  ];

  ui.Image? _original;
  ui.Image? _base;
  ui.Image? _blurred;

  final List<_Stroke> _strokes = [];
  final List<_Snapshot> _history = [];
  _Stroke? _activeStroke;

  _Tool _tool = _Tool.pen;
  Color _color = const Color(0xFFF44336);
  double _brush = 6;
  Rect _cropRect = Rect.zero;
  double? _cropAspect;
  _CropDrag? _cropDrag;

  bool _loading = true;
  bool _saving = false;
  bool _dirty = false;
  String? _loadError;

  double get _shortestSide {
    final base = _base;
    if (base == null) return 1;
    return math.min(base.width, base.height).toDouble();
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    final disposed = <ui.Image>{};
    void disposeImage(ui.Image? image) {
      if (image != null && disposed.add(image)) image.dispose();
    }

    disposeImage(_blurred);
    if (_base != _original) disposeImage(_base);
    for (final snapshot in _history) {
      if (snapshot.base != _original) disposeImage(snapshot.base);
    }
    disposeImage(_original);
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final bytes = await File(widget.sourcePath).readAsBytes();
      var image = await _decode(bytes);

      final longest = math.max(image.width, image.height);
      if (longest > _maxSide) {
        final scale = _maxSide / longest;
        final width = math.max(1, (image.width * scale).round());
        final height = math.max(1, (image.height * scale).round());
        final resized = await _decode(bytes, width: width, height: height);
        image.dispose();
        image = resized;
      }

      if (!mounted) {
        image.dispose();
        return;
      }

      _original = image;
      _base = image;
      _cropRect = _fullRect(image);
      await _rebuildBlurred();

      if (!mounted) return;
      setState(() => _loading = false);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _loadError = 'Foto tidak bisa dibuka untuk diedit.';
      });
    }
  }

  Future<ui.Image> _decode(
    List<int> bytes, {
    int? width,
    int? height,
  }) async {
    final codec = await ui.instantiateImageCodec(
      bytes is Uint8List ? bytes : Uint8List.fromList(bytes),
      targetWidth: width,
      targetHeight: height,
    );
    final frame = await codec.getNextFrame();
    codec.dispose();
    return frame.image;
  }

  Rect _fullRect(ui.Image image) {
    return Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble());
  }

  double _blurSigma() {
    return math.max(6, _shortestSide * 0.012);
  }

  Future<void> _rebuildBlurred() async {
    final base = _base;
    if (base == null) return;

    final sigma = _blurSigma();
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    canvas.drawImage(
      base,
      Offset.zero,
      Paint()..imageFilter = ui.ImageFilter.blur(sigmaX: sigma, sigmaY: sigma),
    );
    final picture = recorder.endRecording();
    final blurred = await picture.toImage(base.width, base.height);
    picture.dispose();

    if (!mounted) {
      blurred.dispose();
      return;
    }

    final previous = _blurred;
    setState(() => _blurred = blurred);
    if (previous != null && previous != blurred) previous.dispose();
  }

  // ---------------------------------------------------------------------------
  // GESTURE
  // ---------------------------------------------------------------------------

  void _onPointerDown(Offset local, double scale) {
    if (_loading) return;
    final point = local / scale;

    if (_tool == _Tool.crop) {
      _startCrop(point, scale);
      return;
    }

    setState(() {
      _activeStroke = _Stroke(
        tool: _tool,
        color: _color,
        size: _strokeWidth(),
        points: [point],
      );
    });
  }

  void _onPointerMove(Offset local, double scale) {
    final point = local / scale;

    if (_tool == _Tool.crop) {
      _moveCrop(point);
      return;
    }

    final stroke = _activeStroke;
    if (stroke == null) return;

    if (stroke.points.last != point) {
      setState(() => stroke.points.add(point));
    }
  }

  void _onPointerUp() {
    if (_tool == _Tool.crop) {
      _cropDrag = null;
      return;
    }

    final stroke = _activeStroke;
    if (stroke == null) return;

    setState(() {
      _strokes.add(stroke);
      _activeStroke = null;
      _dirty = true;
    });
  }

  double _strokeWidth() {
    return math.max(4, _shortestSide * _brush / 100);
  }

  // ---------------------------------------------------------------------------
  // CROP
  // ---------------------------------------------------------------------------

  void _startCrop(Offset point, double scale) {
    final rect = _cropRect;
    final radius = 22 / scale;
    final corners = <String, Offset>{
      'nw': rect.topLeft,
      'ne': rect.topRight,
      'sw': rect.bottomLeft,
      'se': rect.bottomRight,
    };

    String? handle;
    for (final entry in corners.entries) {
      if ((entry.value - point).distance <= radius) {
        handle = entry.key;
        break;
      }
    }

    final inside = rect.contains(point);
    if (handle == null && !inside) return;

    setState(() {
      _cropDrag = _CropDrag(
        mode: handle ?? 'move',
        last: point,
      );
    });
  }

  void _moveCrop(Offset point) {
    final drag = _cropDrag;
    final base = _base;
    if (drag == null || base == null) return;

    if (drag.mode == 'move') {
      final delta = point - drag.last;
      setState(() {
        _cropRect = Rect.fromLTWH(
          (_cropRect.left + delta.dx)
              .clamp(0, base.width - _cropRect.width)
              .toDouble(),
          (_cropRect.top + delta.dy)
              .clamp(0, base.height - _cropRect.height)
              .toDouble(),
          _cropRect.width,
          _cropRect.height,
        );
        drag.last = point;
      });
      return;
    }

    _resizeCrop(drag.mode, point, base);
  }

  void _resizeCrop(String mode, Offset point, ui.Image base) {
    final width = base.width.toDouble();
    final height = base.height.toDouble();

    final anchors = <String, Offset>{
      'nw': Offset(_cropRect.right, _cropRect.bottom),
      'ne': Offset(_cropRect.left, _cropRect.bottom),
      'sw': Offset(_cropRect.right, _cropRect.top),
      'se': Offset(_cropRect.left, _cropRect.top),
    };
    final anchor = anchors[mode]!;
    final signX = point.dx >= anchor.dx ? 1 : -1;
    final signY = point.dy >= anchor.dy ? 1 : -1;
    final minSide = math.max(
      _minCropSide,
      math.min(width, height) * 0.03,
    );

    var newWidth = (point.dx - anchor.dx)
        .abs()
        .clamp(minSide, signX > 0 ? width - anchor.dx : anchor.dx)
        .toDouble();
    var newHeight = (point.dy - anchor.dy)
        .abs()
        .clamp(minSide, signY > 0 ? height - anchor.dy : anchor.dy)
        .toDouble();

    final aspect = _cropAspect;
    if (aspect != null) {
      if (newWidth / newHeight > aspect) {
        newWidth = newHeight * aspect;
      } else {
        newHeight = newWidth / aspect;
      }
      newWidth = math.min(newWidth, signX > 0 ? width - anchor.dx : anchor.dx);
      newHeight =
          math.min(newHeight, signY > 0 ? height - anchor.dy : anchor.dy);
    }

    setState(() {
      _cropRect = Rect.fromLTWH(
        signX > 0 ? anchor.dx : anchor.dx - newWidth,
        signY > 0 ? anchor.dy : anchor.dy - newHeight,
        newWidth,
        newHeight,
      );
    });
  }

  void _setAspect(double? aspect) {
    setState(() {
      _cropAspect = aspect;
      final base = _base;
      if (aspect != null && base != null) {
        final width = base.width.toDouble();
        final height = base.height.toDouble();
        final center = _cropRect.center;

        var newWidth = width;
        var newHeight = width / aspect;
        if (newHeight > height) {
          newHeight = height;
          newWidth = height * aspect;
        }

        _cropRect = Rect.fromLTWH(
          (center.dx - newWidth / 2).clamp(0, width - newWidth).toDouble(),
          (center.dy - newHeight / 2).clamp(0, height - newHeight).toDouble(),
          newWidth,
          newHeight,
        );
      }
    });
  }

  Future<void> _applyCrop() async {
    final base = _base;
    if (base == null || _cropDrag != null) return;

    final left = _cropRect.left.round();
    final top = _cropRect.top.round();
    final width = _cropRect.width.round();
    final height = _cropRect.height.round();
    if (width < _minCropSide || height < _minCropSide) return;

    setState(() => _loading = true);
    try {
      final flattened = await _flatten(base, _strokes);
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      canvas.drawImageRect(
        flattened,
        Rect.fromLTWH(
          left.toDouble(),
          top.toDouble(),
          width.toDouble(),
          height.toDouble(),
        ),
        Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()),
        Paint(),
      );
      final picture = recorder.endRecording();
      final cropped = await picture.toImage(width, height);
      picture.dispose();
      flattened.dispose();

      _history.add(_Snapshot(base: base, strokes: List.of(_strokes)));
      if (_history.length > 6) {
        final removed = _history.removeAt(0);
        if (removed.base != _original) removed.base.dispose();
      }

      if (!mounted) {
        cropped.dispose();
        return;
      }

      setState(() {
        _base = cropped;
        _strokes.clear();
        _activeStroke = null;
        _cropRect = _fullRect(cropped);
        _cropAspect = null;
        _dirty = true;
        _loading = false;
      });
      await _rebuildBlurred();
    } catch (_) {
      if (!mounted) return;
      setState(() => _loading = false);
      _showMessage('Crop gagal. Coba lagi.');
    }
  }

  // ---------------------------------------------------------------------------
  // UNDO / RESET
  // ---------------------------------------------------------------------------

  void _undo() {
    if (_loading) return;

    if (_strokes.isNotEmpty) {
      setState(() => _strokes.removeLast());
      return;
    }

    if (_history.isEmpty) return;

    final snapshot = _history.removeLast();
    setState(() {
      _base = snapshot.base;
      _strokes
        ..clear()
        ..addAll(snapshot.strokes);
      _cropRect = _fullRect(snapshot.base);
      _cropAspect = null;
      _activeStroke = null;
    });
    _rebuildBlurred();
  }

  void _reset() {
    final original = _original;
    if (original == null || _loading) return;

    setState(() {
      _base = original;
      _strokes.clear();
      _history.clear();
      _activeStroke = null;
      _cropRect = _fullRect(original);
      _cropAspect = null;
      _dirty = false;
    });
    _rebuildBlurred();
  }

  // ---------------------------------------------------------------------------
  // SAVE
  // ---------------------------------------------------------------------------

  Future<void> _save() async {
    if (_saving) return;

    // Foto tanpa perubahan dikirim apa adanya, seperti website.
    if (!_dirty) {
      Navigator.of(context).pop(widget.sourcePath);
      return;
    }

    final base = _base;
    if (base == null) return;

    setState(() => _saving = true);
    try {
      final flattened = await _flatten(base, _strokes);
      final byteData = await flattened.toByteData(
        format: ui.ImageByteFormat.rawRgba,
      );
      if (byteData == null) throw StateError('Gagal membaca gambar.');

      final photo = img.Image.fromBytes(
        width: flattened.width,
        height: flattened.height,
        bytes: byteData.buffer,
        numChannels: 4,
        order: img.ChannelOrder.rgba,
      );
      final encoded = img.encodeJpg(photo, quality: 85);
      flattened.dispose();

      final directory = await getTemporaryDirectory();
      final name = _baseName(widget.fileName);
      final output = File(
        '${directory.path}/$name-edit-${DateTime.now().millisecondsSinceEpoch}.jpg',
      );
      await output.writeAsBytes(encoded, flush: true);

      if (!mounted) return;
      Navigator.of(context).pop(output.path);
    } catch (_) {
      if (!mounted) return;
      setState(() => _saving = false);
      _showMessage('Foto gagal disimpan. Coba lagi.');
    }
  }

  String _baseName(String name) {
    final dot = name.lastIndexOf('.');
    final base = dot > 0 ? name.substring(0, dot) : name;
    final safe = base.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_');
    return safe.isEmpty ? 'foto' : safe;
  }

  Future<ui.Image> _flatten(ui.Image base, List<_Stroke> strokes) async {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    final size = Rect.fromLTWH(
      0,
      0,
      base.width.toDouble(),
      base.height.toDouble(),
    );
    canvas.drawRect(size, Paint()..color = Colors.white);
    canvas.drawImage(base, Offset.zero, Paint());
    for (final stroke in strokes) {
      _paintStroke(canvas, stroke, _blurred);
    }
    final picture = recorder.endRecording();
    final result = await picture.toImage(base.width, base.height);
    picture.dispose();
    return result;
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  // ---------------------------------------------------------------------------
  // BUILD
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final base = _base;

    return Scaffold(
      backgroundColor: AppColors.charcoal,
      appBar: AppBar(
        backgroundColor: AppColors.surfaceElevated,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        leadingWidth: 76,
        leading: TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(),
          child: Text(
            'Batal',
            style: AppTextStyles.body().copyWith(
              color: AppColors.textPrimary,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        title: Text(
          'Edit foto',
          style: AppTextStyles.h5().copyWith(color: AppColors.textPrimary),
        ),
        actions: [
          TextButton(
            onPressed: _loading || _saving ? null : _save,
            child: Text(
              'Selesai',
              style: AppTextStyles.body().copyWith(
                color: AppColors.lime700,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
      body: Stack(
        children: [
          Column(
            children: [
              _buildToolbar(),
              Expanded(child: _buildCanvas(base)),
            ],
          ),
          if (_saving)
            Positioned.fill(
              child: ColoredBox(
                color: Colors.black.withValues(alpha: 0.45),
                child: const Center(
                  child: SizedBox(
                    width: 28,
                    height: 28,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildCanvas(ui.Image? base) {
    if (_loading && base == null) {
      return const Center(
        child: CircularProgressIndicator(color: Colors.white),
      );
    }

    if (_loadError != null || base == null) {
      return Center(
        child: Text(
          _loadError ?? 'Foto tidak bisa dibuka.',
          style: AppTextStyles.body().copyWith(color: Colors.white),
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        const padding = 12.0;
        final availableWidth =
            math.max(1.0, constraints.maxWidth - padding * 2);
        final availableHeight =
            math.max(1.0, constraints.maxHeight - padding * 2);
        final scale = math.min(
          availableWidth / base.width,
          availableHeight / base.height,
        );
        final width = base.width * scale;
        final height = base.height * scale;

        return Center(
          child: SizedBox(
            width: width,
            height: height,
            child: Listener(
              behavior: HitTestBehavior.opaque,
              onPointerDown: (event) =>
                  _onPointerDown(event.localPosition, scale),
              onPointerMove: (event) =>
                  _onPointerMove(event.localPosition, scale),
              onPointerUp: (_) => _onPointerUp(),
              onPointerCancel: (_) => _onPointerUp(),
              child: CustomPaint(
                size: Size(width, height),
                painter: _EditorPainter(
                  base: base,
                  blurred: _blurred,
                  strokes: _strokes,
                  activeStroke: _activeStroke,
                  tool: _tool,
                  cropRect: _cropRect,
                  scale: scale,
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildToolbar() {
    return Material(
      color: AppColors.surfaceElevated,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Row(
              children: [
                _toolButton(
                  tool: _Tool.crop,
                  icon: Icons.crop_rounded,
                  label: 'Crop',
                ),
                const SizedBox(width: 6),
                _toolButton(
                  tool: _Tool.blur,
                  icon: Icons.water_drop_outlined,
                  label: 'Blur',
                ),
                const SizedBox(width: 6),
                _toolButton(
                  tool: _Tool.pen,
                  icon: Icons.edit_rounded,
                  label: 'Spidol',
                ),
                const SizedBox(width: 10),
                Container(
                  width: 1,
                  height: 24,
                  color: AppColors.borderDefault,
                ),
                const SizedBox(width: 6),
                IconButton(
                  onPressed: _loading || (_strokes.isEmpty && _history.isEmpty)
                      ? null
                      : _undo,
                  tooltip: 'Urungkan',
                  icon: const Icon(Icons.undo_rounded),
                ),
                TextButton(
                  onPressed: _loading ? null : _reset,
                  child: Text(
                    'Reset',
                    style: AppTextStyles.smallLabel().copyWith(
                      color: AppColors.textSecondary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1, color: AppColors.borderDefault),
          AnimatedSize(
            duration: const Duration(milliseconds: 180),
            alignment: Alignment.topCenter,
            child: _buildToolSettings(),
          ),
        ],
      ),
    );
  }

  Widget _buildToolSettings() {
    switch (_tool) {
      case _Tool.crop:
        return Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
          child: Row(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      _aspectButton('Bebas', null),
                      const SizedBox(width: 6),
                      _aspectButton('1:1', 1),
                      const SizedBox(width: 6),
                      _aspectButton('4:3', 4 / 3),
                      const SizedBox(width: 6),
                      _aspectButton('16:9', 16 / 9),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton(
                onPressed: _loading ? null : _applyCrop,
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.charcoal,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  minimumSize: const Size(0, 36),
                ),
                child: const Text('Terapkan'),
              ),
            ],
          ),
        );

      case _Tool.blur:
        return _brushSettings(showColors: false);

      case _Tool.pen:
        return _brushSettings(showColors: true);
    }
  }

  Widget _brushSettings({required bool showColors}) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 6, 12, 10),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              const Icon(
                Icons.line_weight_rounded,
                size: 18,
                color: AppColors.textSecondary,
              ),
              Expanded(
                child: Slider(
                  min: 2,
                  max: 20,
                  divisions: 18,
                  value: _brush,
                  activeColor: AppColors.charcoal,
                  inactiveColor: AppColors.neutral300,
                  onChanged: (value) => setState(() => _brush = value),
                ),
              ),
              SizedBox(
                width: 28,
                child: Text(
                  _brush.round().toString(),
                  textAlign: TextAlign.end,
                  style: AppTextStyles.smallLabel().copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
            ],
          ),
          if (showColors)
            SizedBox(
              height: 34,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: _colors.length,
                separatorBuilder: (_, __) => const SizedBox(width: 10),
                itemBuilder: (context, index) {
                  final color = _colors[index];
                  final selected = color == _color;
                  return GestureDetector(
                    onTap: () => setState(() => _color = color),
                    child: Container(
                      width: 28,
                      height: 28,
                      decoration: BoxDecoration(
                        color: color,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: selected
                              ? AppColors.charcoal
                              : Colors.black.withValues(alpha: 0.15),
                          width: selected ? 2.5 : 1,
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }

  Widget _toolButton({
    required _Tool tool,
    required IconData icon,
    required String label,
  }) {
    final selected = _tool == tool;
    return GestureDetector(
      onTap: () => setState(() => _tool = tool),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration: BoxDecoration(
          color: selected ? AppColors.charcoal : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 16,
              color: selected ? Colors.white : AppColors.textSecondary,
            ),
            const SizedBox(width: 5),
            Text(
              label,
              style: AppTextStyles.smallLabel().copyWith(
                color: selected ? Colors.white : AppColors.textSecondary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _aspectButton(String label, double? aspect) {
    final selected = _cropAspect == aspect;
    return GestureDetector(
      onTap: () => _setAspect(aspect),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration: BoxDecoration(
          color: selected ? AppColors.charcoal : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: selected ? AppColors.charcoal : AppColors.borderDefault,
          ),
        ),
        child: Text(
          label,
          style: AppTextStyles.smallLabel().copyWith(
            color: selected ? Colors.white : AppColors.textSecondary,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// PAINTING
// -----------------------------------------------------------------------------

class _EditorPainter extends CustomPainter {
  _EditorPainter({
    required this.base,
    required this.blurred,
    required this.strokes,
    required this.activeStroke,
    required this.tool,
    required this.cropRect,
    required this.scale,
  });

  final ui.Image base;
  final ui.Image? blurred;
  final List<_Stroke> strokes;
  final _Stroke? activeStroke;
  final _Tool tool;
  final Rect cropRect;
  final double scale;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(scale);
    canvas.drawImage(base, Offset.zero, Paint());

    for (final stroke in strokes) {
      _paintStroke(canvas, stroke, blurred);
    }
    if (activeStroke != null) {
      _paintStroke(canvas, activeStroke!, blurred);
    }

    if (tool == _Tool.crop) {
      _paintCropOverlay(canvas, base.width.toDouble());
    }

    canvas.restore();
  }

  void _paintCropOverlay(Canvas canvas, double width) {
    final imageBounds = Rect.fromLTWH(0, 0, width, base.height.toDouble());
    final overlay = Paint()..color = Colors.black.withValues(alpha: 0.55);

    canvas.saveLayer(imageBounds, Paint());
    canvas.drawRect(imageBounds, overlay);
    canvas.drawRect(
      cropRect,
      Paint()..blendMode = BlendMode.clear,
    );

    final line = math.max(2.0, width / 700);
    canvas.drawRect(
      cropRect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = line
        ..color = Colors.white.withValues(alpha: 0.95),
    );

    final guide = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = line / 2
      ..color = Colors.white.withValues(alpha: 0.35);
    for (var index = 1; index <= 2; index++) {
      final x = cropRect.left + cropRect.width * index / 3;
      final y = cropRect.top + cropRect.height * index / 3;
      canvas.drawLine(
        Offset(x, cropRect.top),
        Offset(x, cropRect.bottom),
        guide,
      );
      canvas.drawLine(
        Offset(cropRect.left, y),
        Offset(cropRect.right, y),
        guide,
      );
    }

    final handle = math.max(12.0, width / 40);
    final handlePaint = Paint()..color = Colors.white;
    for (final corner in [
      cropRect.topLeft,
      cropRect.topRight,
      cropRect.bottomLeft,
      cropRect.bottomRight,
    ]) {
      canvas.drawRect(
        Rect.fromCenter(center: corner, width: handle, height: handle),
        handlePaint,
      );
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _EditorPainter oldDelegate) => true;
}

void _paintStroke(Canvas canvas, _Stroke stroke, ui.Image? blurred) {
  if (stroke.points.isEmpty) return;

  if (stroke.tool == _Tool.pen) {
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke.size
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = stroke.color.withValues(alpha: 0.55);

    if (stroke.points.length == 1) {
      canvas.drawCircle(
        stroke.points.first,
        stroke.size / 2,
        paint..style = PaintingStyle.fill,
      );
      return;
    }

    final path = Path()..moveTo(stroke.points.first.dx, stroke.points.first.dy);
    for (var index = 1; index < stroke.points.length; index++) {
      path.lineTo(stroke.points[index].dx, stroke.points[index].dy);
    }
    canvas.drawPath(path, paint);
    return;
  }

  if (blurred == null) return;

  final radius = stroke.size / 2;
  final step = math.max(2.0, radius * 0.35);
  final samples = _densify(stroke.points, step);
  final paint = Paint();

  for (final point in samples) {
    canvas.save();
    canvas.clipPath(
      Path()..addOval(Rect.fromCircle(center: point, radius: radius)),
    );
    canvas.drawImage(blurred, Offset.zero, paint);
    canvas.restore();
  }
}

List<Offset> _densify(List<Offset> points, double step) {
  if (points.length < 2) return points;

  final out = <Offset>[points.first];
  for (var index = 1; index < points.length; index++) {
    final from = points[index - 1];
    final to = points[index];
    final distance = (to - from).distance;
    final steps = math.max(1, (distance / math.max(1, step)).ceil());

    for (var stepIndex = 1; stepIndex <= steps; stepIndex++) {
      out.add(
        Offset(
          from.dx + (to.dx - from.dx) * stepIndex / steps,
          from.dy + (to.dy - from.dy) * stepIndex / steps,
        ),
      );
    }
  }
  return out;
}

// -----------------------------------------------------------------------------
// MODELS
// -----------------------------------------------------------------------------

enum _Tool { crop, blur, pen }

class _Stroke {
  _Stroke({
    required this.tool,
    required this.color,
    required this.size,
    required this.points,
  });

  final _Tool tool;
  final Color color;
  final double size;
  final List<Offset> points;
}

class _Snapshot {
  _Snapshot({required this.base, required this.strokes});

  final ui.Image base;
  final List<_Stroke> strokes;
}

class _CropDrag {
  _CropDrag({required this.mode, required this.last});

  final String mode;
  Offset last;
}
