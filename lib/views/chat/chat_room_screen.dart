import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../controllers/ChatController.dart';
import '../../models/ChatModel.dart';
import '../../models/MessageModel.dart';
import '../../models/OfferModel.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_text_styles.dart';
import '../widgets/app_network_image.dart';
import '../widgets/app_toast.dart';
import 'widgets/chat_bubble.dart';
import 'widgets/chat_image_editor_page.dart';
import 'widgets/offer_action_sheet.dart';
import 'widgets/offer_bubble.dart';
import 'widgets/product_card_chat.dart';

/// Halaman chat room 1-on-1 dengan product card dan offer system.
///
/// Data dimuat dari REST API (`GET /api/v1/chats/{id}`) lalu diperbarui
/// dengan polling tiap 3 detik (`/messages?after=<lastId>`).
class ChatRoomScreen extends StatefulWidget {
  const ChatRoomScreen({
    super.key,
    required this.chat,
    required this.currentUserId,
  });

  final ChatModel chat;
  final String currentUserId;

  @override
  State<ChatRoomScreen> createState() => _ChatRoomScreenState();
}

class _ChatRoomScreenState extends State<ChatRoomScreen> {
  late final ChatController _controller;
  final _messageController = TextEditingController();
  final _scrollController = ScrollController();

  final _imagePicker = ImagePicker();
  final _attachButtonKey = GlobalKey();
  final _attachMenuController = OverlayPortalController();
  bool _showAttachMenu = false;
  bool _pickingImage = false;
  final List<_PendingChatImage> _pendingImages = [];
  int _activeImageIndex = 0;
  int _lastMessageCount = -1;

  @override
  void initState() {
    super.initState();
    _controller = ChatController(initialConversation: widget.chat);
    _messageController.addListener(_onInputChanged);
    _init();
  }

  Future<void> _init() async {
    await _controller.openConversation(
      widget.chat.id,
      currentUserId: widget.currentUserId,
    );
    if (!mounted) return;
    _controller.startPolling();
    _scheduleScrollToBottom();
  }

  void _onInputChanged() {
    if (!mounted) return;
    setState(() {});
  }

  void _scheduleScrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scrollController.hasClients) return;
      _scrollController.jumpTo(_scrollController.position.maxScrollExtent);
    });
  }

  @override
  void dispose() {
    _messageController.removeListener(_onInputChanged);
    _controller.stopPolling();
    _controller.dispose();
    _messageController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  // ---------------------------------------------------------------------------
  // ACTIONS
  // ---------------------------------------------------------------------------

  Future<void> _sendText() async {
    final text = _messageController.text.trim();
    if (text.isEmpty || _controller.isSending) return;

    final ok = await _controller.sendText(text);
    if (!mounted) return;

    if (ok) {
      _messageController.clear();
    } else {
      _showSnack(
        _controller.roomError ?? 'Gagal mengirim pesan.',
        type: AppToastType.error,
      );
    }
  }

  Future<bool> _handleAction(Future<bool> action) async {
    final ok = await action;
    if (!mounted) return ok;
    if (!ok) {
      _showSnack(
        _controller.roomError ?? 'Gagal memproses permintaan.',
        type: AppToastType.error,
      );
    }
    return ok;
  }

  Future<void> _showOfferSheet({int? initialAmount, String? messageId}) async {
    final chat = _controller.conversation ?? widget.chat;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => OfferActionSheet(
        chat: chat,
        currentUserId: widget.currentUserId,
        initialAmount: initialAmount,
        onOfferSubmit: (price) {
          Navigator.of(sheetContext).pop();
          if (messageId != null) {
            _handleAction(_controller.updateOffer(messageId, price));
          } else {
            _handleAction(_controller.sendOffer(price));
          }
        },
      ),
    );
  }

  Future<void> _showMarkSoldDialog() async {
    final completionType = await showDialog<String>(
      context: context,
      builder: (dialogContext) => SimpleDialog(
        title: const Text('Tandai Produk Terjual'),
        children: [
          SimpleDialogOption(
            onPressed: () => Navigator.of(dialogContext).pop('stock_out'),
            child: const Text('Stok habis (produk terjual)'),
          ),
          SimpleDialogOption(
            onPressed: () => Navigator.of(dialogContext).pop('stock_available'),
            child: const Text('Stok masih tersedia'),
          ),
        ],
      ),
    );

    if (completionType == null || !mounted) return;
    await _handleAction(
      _controller.markSold(completionType: completionType),
    );
  }

  void _showSnack(String message, {AppToastType type = AppToastType.info}) {
    showAppToast(context, message: message, type: type);
  }

  void _toggleAttachMenu() {
    if (_pickingImage || _controller.isSending) return;
    if (_showAttachMenu) {
      _closeAttachMenu();
      return;
    }
    setState(() => _showAttachMenu = true);
    _attachMenuController.show();
  }

  void _closeAttachMenu() {
    if (!_showAttachMenu) return;
    _attachMenuController.hide();
    if (mounted) setState(() => _showAttachMenu = false);
  }

  Future<void> _onAttachImage() async {
    _closeAttachMenu();
    if (_pickingImage || _controller.isSending) return;

    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      backgroundColor: AppColors.surfaceElevated,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(
                Icons.photo_library_outlined,
                color: AppColors.lime700,
              ),
              title: const Text('Pilih dari galeri'),
              onTap: () => Navigator.of(sheetContext).pop(ImageSource.gallery),
            ),
            ListTile(
              leading: const Icon(
                Icons.photo_camera_outlined,
                color: AppColors.lime700,
              ),
              title: const Text('Ambil foto'),
              onTap: () => Navigator.of(sheetContext).pop(ImageSource.camera),
            ),
          ],
        ),
      ),
    );
    if (source == null || !mounted) return;

    setState(() => _pickingImage = true);
    try {
      final List<XFile> picked;
      if (source == ImageSource.camera) {
        final shot = await _imagePicker.pickImage(
          source: ImageSource.camera,
          imageQuality: 85,
          maxWidth: 1920,
          maxHeight: 1920,
        );
        picked = shot == null ? const [] : [shot];
      } else {
        picked = await _imagePicker.pickMultiImage(
          imageQuality: 85,
          maxWidth: 1920,
          maxHeight: 1920,
        );
      }
      if (picked.isEmpty || !mounted) return;

      // Foto ditahan dulu sebagai lampiran supaya bisa diedit/dihapus,
      // sama seperti alur website. Pengiriman terjadi saat tombol kirim ditekan.
      await _stageChatImages(picked);
    } catch (_) {
      if (mounted) {
        _showSnack('Gagal mengambil gambar. Coba lagi.',
            type: AppToastType.error);
      }
    } finally {
      if (mounted) setState(() => _pickingImage = false);
    }
  }

  /// Tambahkan foto ke daftar lampiran dengan batas yang sama seperti server:
  /// 20 foto, 8 MB per foto, dan total 25 MB.
  Future<void> _stageChatImages(List<XFile> files) async {
    if (files.isEmpty) return;

    final remaining = 20 - _pendingImages.length;
    if (remaining <= 0) {
      _showSnack('Maksimal 20 foto sekali kirim.', type: AppToastType.warning);
      return;
    }

    var total = 0;
    for (final item in _pendingImages) {
      try {
        total += await File(item.path).length();
      } catch (_) {
        // File sementara sudah hilang; biarkan validasi ukuran dilewati.
      }
    }

    final accepted = <_PendingChatImage>[];
    var skipped = 0;

    for (final file in files.take(remaining)) {
      if (_pendingImages.any((e) => e.path == file.path) ||
          accepted.any((e) => e.path == file.path)) {
        skipped++;
        continue;
      }

      final length = await File(file.path).length();
      if (length > 8 * 1024 * 1024 || total + length > 25 * 1024 * 1024) {
        skipped++;
        continue;
      }

      total += length;
      accepted.add(_PendingChatImage(path: file.path, name: file.name));
    }

    if (accepted.isEmpty) {
      _showSnack(
        files.length > remaining
            ? 'Maksimal 20 foto sekali kirim.'
            : 'Foto tidak bisa ditambahkan. Periksa jumlah atau ukurannya.',
        type: AppToastType.warning,
      );
      return;
    }

    final startIndex = _pendingImages.length;
    setState(() {
      _pendingImages.addAll(accepted);
      _activeImageIndex = startIndex;
    });

    if (skipped > 0 || files.length > remaining) {
      _showSnack(
        'Sebagian foto tidak ikut karena batas jumlah atau ukuran.',
        type: AppToastType.warning,
      );
    }
  }

  /// Pilih foto yang ditampilkan besar di panel pratinjau.
  void _selectPendingImage(int index) {
    if (index < 0 || index >= _pendingImages.length) return;
    setState(() => _activeImageIndex = index);
  }

  void _clearPendingImages() {
    if (_pendingImages.isEmpty) return;
    setState(() {
      _pendingImages.clear();
      _activeImageIndex = 0;
    });
  }

  void _removePendingImage(int index) {
    if (index < 0 || index >= _pendingImages.length) return;

    setState(() {
      _pendingImages.removeAt(index);
      if (index < _activeImageIndex) _activeImageIndex--;
      if (_pendingImages.isEmpty) {
        _activeImageIndex = 0;
      } else if (_activeImageIndex >= _pendingImages.length) {
        _activeImageIndex = _pendingImages.length - 1;
      }
    });
  }

  Future<void> _editPendingImage(int index) async {
    if (index < 0 || index >= _pendingImages.length) return;
    final item = _pendingImages[index];

    if (item.path.toLowerCase().endsWith('.gif')) {
      _showSnack(
        'GIF tidak bisa diedit. Kirim apa adanya atau pilih foto biasa.',
        type: AppToastType.warning,
      );
      return;
    }

    final result = await Navigator.of(context).push<String>(
      MaterialPageRoute(
        builder: (_) => ChatImageEditorPage(
          sourcePath: item.path,
          fileName: item.name,
        ),
      ),
    );
    if (result == null || !mounted) return;

    setState(() {
      _pendingImages[index] = _PendingChatImage(
        path: result,
        name: item.name,
      );
    });
  }

  /// Kirim teks saja, atau lampiran foto dengan teks kolom input sebagai
  /// caption. Ini menggantikan `_sendText` sebagai aksi tombol kirim.
  Future<void> _sendCurrent() async {
    if (_controller.isSending || _pickingImage) return;

    final text = _messageController.text.trim();
    if (_pendingImages.isEmpty) {
      await _sendText();
      return;
    }

    final ok = await _handleAction(
      _controller.sendImages(
        [for (final item in _pendingImages) item.path],
        caption: text,
      ),
    );
    if (!ok || !mounted) return;

    setState(() => _pendingImages.clear());
    _messageController.clear();
  }

  void _onAttachOffer() {
    _closeAttachMenu();
    final reason = _controller.offerBlockedReason;
    if (reason != null) {
      _showSnack(reason, type: AppToastType.warning);
      return;
    }
    _showOfferSheet();
  }

  /// Menu lampiran dirender lewat overlay agar bisa menerima sentuhan.
  ///
  /// Sebelumnya menu hanya digambar di luar batas `Stack` input sehingga
  /// terlihat tetapi tidak bisa ditekan (Stack menolak hit test di luar
  /// ukurannya).
  Widget _buildAttachMenuOverlay(BuildContext overlayContext) {
    final buttonBox =
        _attachButtonKey.currentContext?.findRenderObject() as RenderBox?;
    final overlay = Overlay.of(overlayContext);
    final overlayBox = overlay.context.findRenderObject() as RenderBox?;
    if (buttonBox == null || overlayBox == null || !buttonBox.hasSize) {
      return const SizedBox.shrink();
    }

    final buttonTopLeft =
        buttonBox.localToGlobal(Offset.zero, ancestor: overlayBox);
    final bottom = overlayBox.size.height - buttonTopLeft.dy + 8;

    return Stack(
      children: [
        Positioned.fill(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: _closeAttachMenu,
          ),
        ),
        Positioned(
          left: 16,
          bottom: bottom,
          child: _buildAttachMenuCard(),
        ),
      ],
    );
  }

  Widget _buildAttachMenuCard() {
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: AppColors.surfaceElevated,
        borderRadius: BorderRadius.circular(8),
        boxShadow: [
          BoxShadow(
            color: AppColors.neutral900.withValues(alpha: 0.15),
            blurRadius: 12,
            spreadRadius: 2,
            offset: const Offset(0, 4),
          ),
          BoxShadow(
            color: AppColors.neutral900.withValues(alpha: 0.08),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _AttachOption(
            icon: Icons.image_outlined,
            label: 'Gambar',
            color: AppColors.lime700,
            onTap: _onAttachImage,
          ),
          if (_controller.canOffer) ...[
            const SizedBox(height: 4),
            _AttachOption(
              icon: Icons.attach_money,
              label: 'Tawar',
              color: AppColors.warningBase,
              onTap: _onAttachOffer,
            ),
          ],
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // BUILD
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final messages = _controller.messages;
        if (messages.length != _lastMessageCount) {
          _lastMessageCount = messages.length;
          _scheduleScrollToBottom();
        }
        return _buildScaffold();
      },
    );
  }

  Widget _buildScaffold() {
    final chat = _controller.conversation ?? widget.chat;
    final currentUserId = widget.currentUserId;
    final isSeller = chat.isSeller(currentUserId);
    final otherName = chat.getOtherUserName(currentUserId);
    final otherAvatar = chat.getOtherUserAvatar(currentUserId);
    final online = _controller.otherUserOnline;

    final activeOffer = _controller.activeOffer;
    final activeOfferId = activeOffer?.id;
    final canRespondToOffer = activeOfferId != null &&
        isSeller &&
        activeOffer?.offerData?.status == OfferStatus.pending;

    return Scaffold(
      appBar: AppBar(
        backgroundColor: AppColors.surfaceElevated,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: AppColors.textPrimary),
          onPressed: () => Navigator.pop(context),
        ),
        title: Row(
          children: [
            _HeaderAvatar(url: otherAvatar, online: online),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    otherName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.label().copyWith(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  Text(
                    online ? 'Online' : 'Offline',
                    style: AppTextStyles.caption().copyWith(
                      fontSize: 11,
                      color: online
                          ? AppColors.successBase
                          : AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          if (_controller.canMarkSold)
            PopupMenuButton<String>(
              icon: const Icon(Icons.more_vert, color: AppColors.textPrimary),
              onSelected: (value) {
                if (value == 'sold') _showMarkSoldDialog();
              },
              itemBuilder: (_) => const [
                PopupMenuItem(
                  value: 'sold',
                  child: Text('Tandai Terjual'),
                ),
              ],
            )
          else
            const Padding(
              padding: EdgeInsets.only(right: 12),
              child: Icon(Icons.more_vert, color: AppColors.textPrimary),
            ),
        ],
      ),
      body: Column(
        children: [
          if (_pendingImages.isEmpty) ...[
            // Product card selalu tampil; badge/aksi hanya bila ada offer.
            ProductCardChat(
              chat: chat,
              offer: activeOffer?.offerData,
              currentUserId: currentUserId,
              onTap: () {
                // Detail produk ditangani modul lain; no-op di sini.
              },
              onAccept: canRespondToOffer
                  ? () => _handleAction(_controller.acceptOffer(activeOfferId))
                  : null,
              onReject: canRespondToOffer
                  ? () => _handleAction(_controller.rejectOffer(activeOfferId))
                  : null,
            ),

            // Chat messages
            Expanded(child: _buildMessages(currentUserId, isSeller)),
          ] else
            // Pratinjau lampiran menggantikan produk + daftar pesan,
            // sama seperti panel pratinjau di website.
            Expanded(child: _buildAttachmentPreview()),

          // Input area
          _buildInputArea(),
        ],
      ),
    );
  }

  Widget _buildMessages(String currentUserId, bool isSeller) {
    if (_controller.roomLoading && _controller.messages.isEmpty) {
      return const Center(
        child: CircularProgressIndicator(color: AppColors.lime700),
      );
    }

    if (_controller.roomError != null && _controller.messages.isEmpty) {
      return _RoomErrorState(
        message: _controller.roomError!,
        onRetry: _init,
      );
    }

    final messages = _controller.messages;
    if (messages.isEmpty) {
      return Center(
        child: Text(
          'Mulai percakapan',
          style: AppTextStyles.body().copyWith(color: AppColors.textMuted),
        ),
      );
    }

    return ListView.builder(
      controller: _scrollController,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      itemCount: messages.length,
      itemBuilder: (context, i) {
        return _buildMessage(messages[i], currentUserId, isSeller);
      },
    );
  }

  Widget _buildMessage(
    MessageModel message,
    String currentUserId,
    bool isSeller,
  ) {
    final isMe = message.senderId == currentUserId;

    switch (message.messageType) {
      case MessageType.offer:
        final offer = message.offerData;
        if (offer == null) return const SizedBox.shrink();

        final isPending = offer.status == OfferStatus.pending;
        final canRespond = isPending && isSeller && !isMe;
        final canModify = isPending && !isSeller && isMe;

        return OfferBubble(
          message: message,
          isMe: isMe,
          isSeller: isSeller,
          onAccept: canRespond
              ? () => _handleAction(_controller.acceptOffer(message.id))
              : null,
          onReject: canRespond
              ? () => _handleAction(_controller.rejectOffer(message.id))
              : null,
          onEdit: canModify
              ? () => _showOfferSheet(
                    initialAmount: offer.offeredPrice,
                    messageId: message.id,
                  )
              : null,
          onCancel: canModify
              ? () => _handleAction(_controller.cancelOffer(message.id))
              : null,
        );

      case MessageType.system:
        return _SystemMessage(text: message.message ?? 'Pesan sistem');

      case MessageType.image:
        return ChatBubble(
          message: message.message ?? '',
          isMe: isMe,
          timestamp: message.timestamp,
          imageUrls: message.imageUrls,
        );

      case MessageType.text:
        final text = message.message ?? '';
        if (text.trim().isEmpty) return const SizedBox.shrink();
        return ChatBubble(
          message: text,
          isMe: isMe,
          timestamp: message.timestamp,
        );
    }
  }

  /// Panel pratinjau lampiran: gambar besar + aksi Edit/Hapus,
  /// mengikuti panel pratinjau website dengan gaya mobile.
  Widget _buildAttachmentPreview() {
    final index = _activeImageIndex.clamp(0, _pendingImages.length - 1).toInt();
    final item = _pendingImages[index];

    return Container(
      color: AppColors.surfaceElevated,
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
            decoration: const BoxDecoration(
              color: AppColors.surfaceElevated,
              border: Border(
                bottom: BorderSide(color: AppColors.borderDefault),
              ),
            ),
            child: Row(
              children: [
                _PreviewCircleButton(
                  icon: Icons.close_rounded,
                  tooltip: 'Buang semua foto',
                  onTap: _clearPendingImages,
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.neutral100,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    '${index + 1} / ${_pendingImages.length}',
                    style: AppTextStyles.caption().copyWith(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
                const Spacer(),
                _PreviewActionButton(
                  icon: Icons.edit_outlined,
                  label: 'Edit',
                  background: AppColors.charcoal,
                  foreground: Colors.white,
                  onTap: () => _editPendingImage(index),
                ),
                const SizedBox(width: 8),
                _PreviewActionButton(
                  icon: Icons.delete_outline_rounded,
                  label: 'Hapus',
                  background: AppColors.errorTint,
                  foreground: AppColors.errorShade,
                  onTap: () => _removePendingImage(index),
                ),
              ],
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: SizedBox.expand(
                child: Image.file(
                  File(item.path),
                  fit: BoxFit.contain,
                  cacheWidth: 1400,
                  filterQuality: FilterQuality.medium,
                  errorBuilder: (_, __, ___) => Center(
                    child: Text(
                      'Foto tidak bisa ditampilkan.',
                      style: AppTextStyles.body().copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPendingStrip() {
    return SizedBox(
      height: 64,
      child: LayoutBuilder(
        builder: (context, constraints) {
          return SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: ConstrainedBox(
              constraints: BoxConstraints(minWidth: constraints.maxWidth),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var index = 0; index < _pendingImages.length; index++)
                    Padding(
                      padding: EdgeInsets.only(
                        right: index == _pendingImages.length - 1 ? 0 : 8,
                      ),
                      child: _buildPendingThumb(index),
                    ),
                  const SizedBox(width: 8),
                  _buildAddPhotoTile(),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildPendingThumb(int index) {
    final item = _pendingImages[index];
    final active = index == _activeImageIndex;

    return SizedBox(
      width: 64,
      height: 64,
      child: Stack(
        children: [
          Positioned.fill(
            child: GestureDetector(
              onTap: () => _selectPendingImage(index),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 150),
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: active ? AppColors.lime500 : AppColors.borderDefault,
                    width: active ? 2.5 : 1,
                  ),
                  color: AppColors.neutral100,
                ),
                child: Image.file(
                  File(item.path),
                  fit: BoxFit.cover,
                  cacheWidth: 200,
                  errorBuilder: (_, __, ___) => const Icon(
                    Icons.broken_image_outlined,
                    color: AppColors.textMuted,
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            top: 2,
            left: 2,
            child: GestureDetector(
              onTap: () => _removePendingImage(index),
              child: Container(
                width: 20,
                height: 20,
                decoration: const BoxDecoration(
                  color: Colors.black54,
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.close, size: 14, color: Colors.white),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAddPhotoTile() {
    return GestureDetector(
      onTap: _pickingImage ? null : _onAttachImage,
      child: CustomPaint(
        painter: _DashedBorderPainter(
          color: AppColors.neutral400,
          radius: 12,
          strokeWidth: 1.4,
        ),
        child: Container(
          width: 64,
          height: 64,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: AppColors.neutral50,
            borderRadius: BorderRadius.circular(12),
          ),
          child: const Icon(
            Icons.add_rounded,
            size: 24,
            color: AppColors.textSecondary,
          ),
        ),
      ),
    );
  }

  Widget _buildInputArea() {
    final hasText = _messageController.text.trim().isNotEmpty;
    final canSend =
        (hasText || _pendingImages.isNotEmpty) && !_controller.isSending;

    return Container(
      decoration: const BoxDecoration(
        color: AppColors.surfaceElevated,
        border: Border(top: BorderSide(color: AppColors.borderDefault)),
      ),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (_pendingImages.isNotEmpty) ...[
                _buildPendingStrip(),
                const SizedBox(height: 8),
              ],
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  // Attach button
                  OverlayPortal(
                    controller: _attachMenuController,
                    overlayChildBuilder: _buildAttachMenuOverlay,
                    child: IconButton(
                      key: _attachButtonKey,
                      onPressed: _toggleAttachMenu,
                      icon: Icon(
                        _showAttachMenu
                            ? Icons.close
                            : Icons.attach_file_rounded,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),

                  // Text input
                  Expanded(
                    child: TextField(
                      controller: _messageController,
                      maxLines: null,
                      textCapitalization: TextCapitalization.sentences,
                      style: AppTextStyles.body(),
                      onSubmitted: (_) {
                        if (canSend) _sendCurrent();
                      },
                      decoration: InputDecoration(
                        isDense: true,
                        filled: true,
                        fillColor: AppColors.surfaceElevated,
                        hintText: _pendingImages.isEmpty
                            ? 'Ketik di sini...'
                            : 'Tambah keterangan...',
                        hintStyle: AppTextStyles.body()
                            .copyWith(color: AppColors.textMuted),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 12,
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(24),
                          borderSide: const BorderSide(
                            color: AppColors.borderDefault,
                          ),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(24),
                          borderSide: const BorderSide(
                            color: AppColors.charcoal,
                            width: 1.5,
                          ),
                        ),
                      ),
                    ),
                  ),

                  // Send button
                  IconButton(
                    onPressed: canSend ? _sendCurrent : null,
                    icon: Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color:
                            canSend ? AppColors.lime500 : AppColors.neutral300,
                        shape: BoxShape.circle,
                      ),
                      child: _controller.isSending
                          ? const Padding(
                              padding: EdgeInsets.all(11),
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: AppColors.neutral600,
                              ),
                            )
                          : Icon(
                              Icons.send_rounded,
                              size: 20,
                              color: canSend
                                  ? AppColors.charcoal
                                  : AppColors.neutral500,
                            ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Avatar kecil di app bar dengan indikator online.
class _HeaderAvatar extends StatelessWidget {
  const _HeaderAvatar({required this.url, required this.online});

  final String? url;
  final bool online;

  @override
  Widget build(BuildContext context) {
    final fallback = Container(
      width: 36,
      height: 36,
      decoration: BoxDecoration(
        color: AppColors.neutral300,
        shape: BoxShape.circle,
        border: Border.all(color: AppColors.borderDefault),
      ),
      child: const Icon(
        Icons.person,
        size: 20,
        color: AppColors.textSecondary,
      ),
    );

    final avatar = (url != null && url!.isNotEmpty)
        ? ClipOval(
            child: SizedBox(
              width: 36,
              height: 36,
              child: AppNetworkImage(
                url: url!,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => fallback,
              ),
            ),
          )
        : fallback;

    return SizedBox(
      width: 36,
      height: 36,
      child: Stack(
        children: [
          avatar,
          if (online)
            Positioned(
              right: 0,
              bottom: 0,
              child: Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  color: AppColors.successBase,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: AppColors.surfaceElevated,
                    width: 2,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Pesan sistem (teks tengah, italic).
class _SystemMessage extends StatelessWidget {
  const _SystemMessage({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Center(
        child: Text(
          text,
          textAlign: TextAlign.center,
          style: AppTextStyles.caption().copyWith(
            color: AppColors.textSecondary,
            fontStyle: FontStyle.italic,
          ),
        ),
      ),
    );
  }
}

/// Tampilan error room + tombol coba lagi.
class _RoomErrorState extends StatelessWidget {
  const _RoomErrorState({required this.message, required this.onRetry});

  final String message;
  final Future<void> Function() onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.cloud_off_rounded,
              size: 48,
              color: AppColors.neutral400,
            ),
            const SizedBox(height: 12),
            Text(
              message,
              textAlign: TextAlign.center,
              style: AppTextStyles.body().copyWith(color: AppColors.textMuted),
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: () => onRetry(),
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.lime,
                foregroundColor: AppColors.charcoal,
              ),
              child: const Text('Coba Lagi'),
            ),
          ],
        ),
      ),
    );
  }
}

/// Opsi attach (gambar atau tawar).
class _AttachOption extends StatelessWidget {
  const _AttachOption({
    required this.icon,
    required this.label,
    required this.onTap,
    this.color,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(4),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 28,
              height: 28,
              decoration: BoxDecoration(
                color: color ?? AppColors.lime700,
                shape: BoxShape.circle,
              ),
              child: Icon(
                icon,
                size: 16,
                color: AppColors.textOnDark,
              ),
            ),
            const SizedBox(width: 10),
            Text(
              label,
              style: AppTextStyles.body().copyWith(
                fontSize: 14,
                fontWeight: FontWeight.w500,
                color: AppColors.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Foto yang sudah dipilih tetapi belum dikirim.
///
/// Ditahan di composer agar pengguna bisa mengedit (crop/blur/spidol) atau
/// menghapusnya sebelum menekan tombol kirim, seperti alur website.
class _PendingChatImage {
  const _PendingChatImage({required this.path, required this.name});

  final String path;
  final String name;
}

/// Tombol bulat di bar aksi panel pratinjau lampiran.
class _PreviewCircleButton extends StatelessWidget {
  const _PreviewCircleButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: Container(
          width: 40,
          height: 40,
          decoration: const BoxDecoration(
            color: AppColors.neutral100,
            shape: BoxShape.circle,
          ),
          child: Icon(icon, size: 20, color: AppColors.textPrimary),
        ),
      ),
    );
  }
}

/// Tombol berlabel di panel pratinjau (Edit/Hapus).
class _PreviewActionButton extends StatelessWidget {
  const _PreviewActionButton({
    required this.icon,
    required this.label,
    required this.background,
    required this.foreground,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color background;
  final Color foreground;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 16, color: foreground),
            const SizedBox(width: 6),
            Text(
              label,
              style: AppTextStyles.smallLabel().copyWith(
                color: foreground,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Border putus-putus untuk petak "tambah foto".
class _DashedBorderPainter extends CustomPainter {
  const _DashedBorderPainter({
    required this.color,
    required this.radius,
    this.strokeWidth = 1,
  });

  final Color color;
  final double radius;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          Offset.zero & size,
          Radius.circular(radius),
        ),
      );
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;

    const dash = 5.0;
    const gap = 4.0;
    for (final metric in path.computeMetrics()) {
      var distance = 0.0;
      while (distance < metric.length) {
        canvas.drawPath(
          metric.extractPath(
            distance,
            math.min(distance + dash, metric.length),
          ),
          paint,
        );
        distance += dash + gap;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DashedBorderPainter oldDelegate) {
    return oldDelegate.color != color ||
        oldDelegate.radius != radius ||
        oldDelegate.strokeWidth != strokeWidth;
  }
}
