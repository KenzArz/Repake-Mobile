import 'dart:math';

import 'package:flutter/material.dart';

import '../../controllers/AuthController.dart';
import '../../controllers/ProductDetailController.dart';
import '../../controllers/ProfileController.dart';
import '../../core/api_exception.dart';
import '../../models/ProductModel.dart';
import '../../repositories/chat_repository.dart';
import '../../repositories/product_repository.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_text_styles.dart';
import '../../utils/navigation_helper.dart';
import '../auth/login_popup.dart';
import '../chat/chat_room_screen.dart';
import 'add_product_screen.dart';
import 'widgets/product_detail_app_bar.dart';
import 'widgets/product_gallery.dart';
import 'widgets/product_info_section.dart';
import 'widgets/similar_products_section.dart';

// Re-export SellerProfilePage & ProductDetailController untuk kemudahan akses
export '../../controllers/ProductDetailController.dart';
export '../profile/seller_profile.dart' show SellerProfilePage;

/// Alias untuk kemudahan pemanggilan
typedef ProductDetail = ProductDetailPage;

/// Halaman View Detail Produk di aplikasi RePake (MVC Architecture - View Layer).
///
/// Tanggung jawab:
/// - Menyusun tata letak (Layout & Presentation) responsif Desktop & Mobile
/// - Menghubungkan user event (tap, input) ke [ProductDetailController]
/// - Menampilkan dialog, modal chat bottom sheet, dan feedback SnackBar
class ProductDetailPage extends StatefulWidget {
  const ProductDetailPage({
    super.key,
    this.product,
    this.controller,
  });

  /// Data produk yang ditampilkan. Jika null, controller akan memakai data default.
  final ProductModel? product;

  /// Custom controller jika ingin diinjeksi dari luar (misal untuk testing / dependency injection)
  final ProductDetailController? controller;

  @override
  State<ProductDetailPage> createState() => _ProductDetailPageState();
}

class _ProductDetailPageState extends State<ProductDetailPage> {
  late final ProductDetailController _controller;
  late final bool _isLocalController;

  @override
  void initState() {
    super.initState();
    if (widget.controller != null) {
      _controller = widget.controller!;
      _isLocalController = false;
    } else {
      _controller = ProductDetailController(initialProduct: widget.product);
      _isLocalController = true;
      // Muat detail lengkap dari API (galeri, deskripsi, serupa, dll).
      _controller.loadDetail();
    }
  }

  @override
  void dispose() {
    if (_isLocalController) {
      _controller.dispose();
    }
    super.dispose();
  }

  // ---------------------------------------------------------------------------
  // USER ACTIONS / EVENT HANDLERS
  // ---------------------------------------------------------------------------

  Future<void> _toggleFavorite() async {
    if (AuthController.instance.isGuest) {
      showLoginPopup(context);
      return;
    }

    final ok = await _controller.toggleFavorite();
    if (!mounted) return;

    if (!ok) {
      final message = _controller.favoriteError ?? 'Gagal menyimpan favorit.';
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(message),
            behavior: SnackBarBehavior.floating,
          ),
        );
      return;
    }

    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          _controller.isFavorite
              ? '⭐ Produk ditambahkan ke Favorit!'
              : 'Produk dihapus dari Favorit',
          style: AppTextStyles.body().copyWith(fontWeight: FontWeight.w600),
        ),
        backgroundColor: AppColors.charcoal,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  /// Mulai percakapan nyata dengan penjual lalu buka ruang chat.
  Future<void> _startChatWith({String? text, int? offerAmount}) async {
    final user = ProfileController.instance.currentUser;
    final product = _controller.product;
    if (product.id.isEmpty) {
      _showSnack('Produk belum siap. Coba lagi.');
      return;
    }

    try {
      final repository = ChatRepository();
      final chat = await repository.startChat(
        productId: product.id,
        offerAmount: offerAmount,
      );

      final trimmed = text?.trim() ?? '';
      if (trimmed.isNotEmpty) {
        await repository.sendMessage(
          chat.id,
          type: 'text',
          clientId:
              '${DateTime.now().microsecondsSinceEpoch}-${Random().nextInt(1 << 32)}',
          body: trimmed,
        );
      }

      if (!mounted) return;
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => ChatRoomScreen(
            chat: chat,
            currentUserId: user.id,
          ),
        ),
      );
    } on ApiException catch (e) {
      if (mounted) _showSnack(e.displayMessage);
    } catch (_) {
      if (mounted) _showSnack('Gagal membuka chat. Coba lagi.');
    }
  }

  /// Buka chat dari banner order aktif (menunggu COD).
  void _openActiveOrderChat() {
    final order = _controller.activeOrder;
    final conversationId = order?.conversationId;
    if (order == null ||
        conversationId == null ||
        conversationId.isEmpty) {
      _showSnack('Ruang chat untuk transaksi ini belum tersedia.');
      return;
    }
    NavigationHelper.toChatRoom(
      context,
      conversationId: conversationId,
      product: _controller.product,
    );
  }

  /// Buka layar edit produk lalu muat ulang detail bila tersimpan.
  Future<void> _editProduct() async {
    final saved = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => AddProductScreen(initialProduct: _controller.product),
      ),
    );
    if (saved != true || !mounted) return;
    await _controller.loadDetail();
    if (mounted) _showSnack('Produk berhasil diperbarui.');
  }

  /// Konfirmasi lalu hapus produk (soft delete).
  Future<void> _deleteProduct() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus Produk?'),
        content: const Text(
          'Produk akan dihapus dari daftar jual. Tindakan ini tidak dapat '
          'dibatalkan dari aplikasi.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.errorBase,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(
              'Hapus',
              style: AppTextStyles.label().copyWith(
                color: AppColors.textOnDark,
              ),
            ),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    try {
      await ProductRepository().deleteProduct(_controller.product.id);
      if (!mounted) return;
      final messenger = ScaffoldMessenger.of(context);
      Navigator.pop(context);
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Produk berhasil dihapus.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } on ApiException catch (e) {
      if (mounted) _showSnack(e.displayMessage);
    } catch (_) {
      if (mounted) _showSnack('Gagal menghapus produk. Coba lagi.');
    }
  }

  void _showSnack(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  void _submitOffer() {
    if (AuthController.instance.isGuest) {
      showLoginPopup(context);
      return;
    }

    final cleaned = _controller.offerController.text.trim().replaceAll('.', '');
    final amount = int.tryParse(cleaned);
    if (amount == null || amount <= 0) {
      _showSnack('Silakan masukkan nominal penawaran harga');
      return;
    }

    _startChatWith(offerAmount: amount);
  }

  void _openChatDialog() {
    if (AuthController.instance.isGuest) {
      showLoginPopup(context);
      return;
    }

    final messageController = TextEditingController(
      text:
          'Halo kak, apakah barang "${_controller.product.title.replaceAll('\n', ' ')}" masih ada?',
    );

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surfaceElevated,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return Padding(
          padding: EdgeInsets.only(
            left: 20,
            right: 20,
            top: 20,
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 20,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      const CircleAvatar(
                        radius: 18,
                        backgroundColor: AppColors.lime,
                        child: Icon(
                          Icons.person,
                          size: 20,
                          color: AppColors.charcoal,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _controller.product.sellerName,
                            style: AppTextStyles.label().copyWith(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          Text(
                            'Online • Balas dalam beberapa menit',
                            style: AppTextStyles.caption().copyWith(
                              fontSize: 12,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.pop(ctx),
                  ),
                ],
              ),
              const Divider(height: 24),
              Text(
                'Kirim Pesan ke Penjual',
                style: AppTextStyles.label().copyWith(
                  fontWeight: FontWeight.bold,
                  fontSize: 14,
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: messageController,
                maxLines: 3,
                decoration: InputDecoration(
                  hintText: 'Tulis pesan Anda...',
                  filled: true,
                  fillColor: AppColors.neutral50,
                  contentPadding: const EdgeInsets.all(12),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: const BorderSide(color: AppColors.neutral300),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: const BorderSide(color: AppColors.neutral300),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: const BorderSide(color: AppColors.charcoal),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.lime,
                    foregroundColor: AppColors.charcoal,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  onPressed: () {
                    final text = messageController.text.trim();
                    if (text.isEmpty) return;
                    Navigator.pop(ctx);
                    _startChatWith(text: text);
                  },
                  icon: const Icon(Icons.send, size: 18),
                  label: Text(
                    'Kirim Pesan Sekarang',
                    style: AppTextStyles.label().copyWith(
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  void _showReportDialog() {
    if (AuthController.instance.isGuest) {
      showLoginPopup(context);
      return;
    }

    const reasons = <String, String>{
      'penipuan': 'Penipuan',
      'barang_palsu': 'Barang palsu',
      'konten_tidak_pantas': 'Konten tidak pantas',
      'harga_tidak_wajar': 'Harga tidak wajar',
      'lainnya': 'Lainnya',
    };
    var selected = 'penipuan';
    final detailController = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Laporkan Produk'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Produk "${_controller.product.title.replaceAll('\n', ' ')}" '
                  'dari ${_controller.product.sellerName}.',
                  style: AppTextStyles.body(),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: selected,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Alasan'),
                  items: [
                    for (final entry in reasons.entries)
                      DropdownMenuItem(
                        value: entry.key,
                        child: Text(entry.value),
                      ),
                  ],
                  onChanged: (value) {
                    if (value != null) {
                      setDialogState(() => selected = value);
                    }
                  },
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: detailController,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: 'Keterangan',
                    hintText: 'Jelaskan alasan laporanmu (min. 5 karakter)',
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Batal'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.errorBase,
              ),
              onPressed: () async {
                final detail = detailController.text.trim();
                if (detail.length < 5) {
                  _showSnack('Keterangan minimal 5 karakter.');
                  return;
                }
                Navigator.pop(ctx);
                try {
                  await ProductRepository().reportProduct(
                    id: _controller.product.id,
                    alasan: selected,
                    keterangan: detail,
                  );
                  if (mounted) {
                    _showSnack('Laporan Anda telah dikirim dan sedang ditinjau.');
                  }
                } on ApiException catch (e) {
                  if (mounted) _showSnack(e.displayMessage);
                } catch (_) {
                  if (mounted) _showSnack('Gagal mengirim laporan. Coba lagi.');
                }
              },
              child: Text(
                'Laporkan',
                style: AppTextStyles.label().copyWith(
                  color: AppColors.textOnDark,
                ),
              ),
            ),
          ],
        ),
      ),
    ).whenComplete(detailController.dispose);
  }

  // ---------------------------------------------------------------------------
  // BUILD METHOD (PRESENTATION LAYER)
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.surfacePage,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final isWide = constraints.maxWidth >= 768;

            return ListenableBuilder(
              listenable: _controller,
              builder: (context, _) {
                if (_controller.status == DetailStatus.loading &&
                    _controller.images.isEmpty) {
                  return const Center(
                    child: CircularProgressIndicator(
                      color: AppColors.lime600,
                    ),
                  );
                }
                if (_controller.status == DetailStatus.error &&
                    _controller.images.isEmpty) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(32),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            _controller.error ?? 'Gagal memuat produk.',
                            textAlign: TextAlign.center,
                            style: AppTextStyles.body(),
                          ),
                          const SizedBox(height: 16),
                          FilledButton(
                            onPressed: _controller.loadDetail,
                            style: FilledButton.styleFrom(
                              backgroundColor: AppColors.lime500,
                              foregroundColor: AppColors.charcoal,
                            ),
                            child: const Text('Coba lagi'),
                          ),
                        ],
                      ),
                    ),
                  );
                }
                return Column(
                  children: [
                    // 1. STICKY TOP APP BAR ("RePake", Wishlist)
                    ProductDetailAppBar(
                      title: 'RePake',
                      isWide: isWide,
                      isFavorite: _controller.isFavorite,
                      onFavoriteTap: _toggleFavorite,
                    ),

                    // 2. SCROLLABLE BODY CONTENT
                    Expanded(
                      child: SingleChildScrollView(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            // Konten Utama Produk (Galeri di kiri, Info di kanan jika Desktop)
                            Center(
                              child: ConstrainedBox(
                                constraints:
                                    const BoxConstraints(maxWidth: 1200),
                                child: Padding(
                                  padding: EdgeInsets.symmetric(
                                    horizontal: isWide ? 32.0 : 16.0,
                                    vertical: 24.0,
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      if (isWide)
                                        Row(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Expanded(
                                              flex: 5,
                                              child: ProductGallery(
                                                height: 430,
                                                images: _controller.images,
                                                selectedIndex: _controller
                                                    .selectedImageIndex,
                                                onSelectIndex:
                                                    _controller.selectImage,
                                              ),
                                            ),
                                            const SizedBox(width: 36),
                                            Expanded(
                                              flex: 5,
                                              child: ProductInfoSection(
                                                product: _controller.product,
                                                offerController:
                                                    _controller.offerController,
                                                onChatTap: _openChatDialog,
                                                onSubmitOffer: _submitOffer,
                                                onReportTap: _showReportDialog,
                                                sellerRating:
                                                    _controller.sellerStats.rating,
                                                sellerReviewsCount: _controller
                                                    .sellerStats.reviewsCount,
                                                isOwner:
                                                    _controller.viewer.isOwner,
                                                onEditTap: _editProduct,
                                                onDeleteTap: _deleteProduct,
                                                activeOrder:
                                                    _controller.activeOrder,
                                                onOpenChat:
                                                    _openActiveOrderChat,
                                              ),
                                            ),
                                          ],
                                        )
                                      else
                                        Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            ProductGallery(
                                              height: 320,
                                              images: _controller.images,
                                              selectedIndex: _controller
                                                  .selectedImageIndex,
                                              onSelectIndex:
                                                  _controller.selectImage,
                                            ),
                                            const SizedBox(height: 20),
                                            ProductInfoSection(
                                              product: _controller.product,
                                              offerController:
                                                  _controller.offerController,
                                              onChatTap: _openChatDialog,
                                              onSubmitOffer: _submitOffer,
                                              onReportTap: _showReportDialog,
                                              sellerRating: _controller
                                                  .sellerStats.rating,
                                              sellerReviewsCount: _controller
                                                  .sellerStats.reviewsCount,
                                              isOwner:
                                                  _controller.viewer.isOwner,
                                              onEditTap: _editProduct,
                                              onDeleteTap: _deleteProduct,
                                              activeOrder: _controller.activeOrder,
                                              onOpenChat: _openActiveOrderChat,
                                            ),
                                          ],
                                        ),

                                      const SizedBox(height: 48),

                                      // 3. Rekomendasi Produk Serupa (4 Kartu)
                                      SimilarProductsSection(
                                        similarProducts:
                                            _controller.similarProducts,
                                        isWide: isWide,
                                        onProductTap: (item) {
                                          Navigator.push(
                                            context,
                                            MaterialPageRoute(
                                              builder: (context) =>
                                                  ProductDetailPage(
                                                product: item,
                                              ),
                                            ),
                                          );
                                        },
                                        onFavoriteTap: (item) async {
                                          if (AuthController.instance.isGuest) {
                                            showLoginPopup(context);
                                            return;
                                          }
                                          final messenger =
                                              ScaffoldMessenger.of(context);
                                          await _controller
                                              .toggleSimilarFavorite(item);
                                          if (!mounted) return;
                                          final idx = _controller.similarProducts
                                              .indexWhere((e) => e.id == item.id);
                                          final current = idx == -1
                                              ? item
                                              : _controller.similarProducts[idx];
                                          final message =
                                              _controller.favoriteError;
                                          messenger.hideCurrentSnackBar();
                                          messenger.showSnackBar(
                                            SnackBar(
                                              content: Text(
                                                message ??
                                                    (current.isFavorite
                                                        ? '⭐ Produk ditambahkan ke Favorit!'
                                                        : 'Produk dihapus dari Favorit'),
                                              ),
                                              behavior:
                                                  SnackBarBehavior.floating,
                                            ),
                                          );
                                        },
                                        onReportTap: _showReportDialog,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),

                            const SizedBox(height: 48),
                          ],
                        ),
                      ),
                    ),
                  ],
                );
              },
            );
          },
        ),
      ),
    );
  }
}
