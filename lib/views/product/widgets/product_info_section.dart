import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../models/ActiveOrderInfo.dart';
import '../../../models/ProductModel.dart';
import '../../../theme/app_colors.dart';
import '../../../theme/app_text_styles.dart';
import '../../profile/seller_profile.dart';
import '../../widgets/app_network_image.dart';
import '../../widgets/app_toast.dart';

/// Bagian detail info produk: Seller Info, Judul, Harga, Tag status, Deskripsi,
/// tombol Chat Penjual, dan form Tawar Harga.
class ProductInfoSection extends StatelessWidget {
  const ProductInfoSection({
    super.key,
    required this.product,
    required this.offerController,
    required this.onChatTap,
    required this.onSubmitOffer,
    required this.onReportTap,
    this.sellerRating = 4.5,
    this.sellerReviewsCount = 0,
    this.isOwner = false,
    this.onEditTap,
    this.onDeleteTap,
    this.activeOrder,
    this.onOpenChat,
  });

  final ProductModel product;
  final TextEditingController offerController;
  final VoidCallback onChatTap;
  final VoidCallback onSubmitOffer;
  final VoidCallback onReportTap;
  final double sellerRating;
  final int sellerReviewsCount;
  final bool isOwner;
  final VoidCallback? onEditTap;
  final VoidCallback? onDeleteTap;
  final ActiveOrderInfo? activeOrder;
  final VoidCallback? onOpenChat;

  bool get _isSold => product.status.toLowerCase() != 'dijual';

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Baris Info Penjual (Foto, Nama, Rating bintang kuning 4.5, Lokasi, Titik 3)
        _buildSellerInfoRow(context),

        const SizedBox(height: 14),

        // Judul Produk (web: text-2xl font-black, Bricolage)
        Text(
          product.title,
          style: AppTextStyles.h3().copyWith(
            fontWeight: FontWeight.w800,
            color: AppColors.charcoal,
            height: 1.2,
          ),
        ),

        const SizedBox(height: 10),

        // Harga Produk (Rp 670.000)
        Text(
          product.priceLabel,
          style: AppTextStyles.h3().copyWith(
            fontWeight: FontWeight.w800,
            color: AppColors.charcoal,
          ),
        ),

        const SizedBox(height: 14),

        // Baris 3 Tag: status, kondisi, kategori (dari API)
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _buildStatusChip(product.status, isGreen: true),
            _buildStatusChip(product.condition, isGreen: false),
            if (product.categoryName != null &&
                product.categoryName!.isNotEmpty)
              _buildStatusChip(product.categoryName!, isGreen: false),
          ],
        ),

        const SizedBox(height: 16),

        // Kartu Area / Titik COD (mengikuti halaman detail website).
        _buildCodCard(context),

        const SizedBox(height: 20),

        // Judul Deskripsi (web: text-sm font-bold)
        Text(
          'Deskripsi',
          style: AppTextStyles.label().copyWith(
            fontWeight: FontWeight.w700,
            color: AppColors.charcoal,
          ),
        ),

        const SizedBox(height: 8),

        // Isi Paragraf Deskripsi dari API.
        Text(
          (product.description != null &&
                  product.description!.trim().isNotEmpty)
              ? product.description!
              : 'Belum ada deskripsi untuk produk ini.',
          style: AppTextStyles.body().copyWith(
            fontSize: 13,
            color: AppColors.neutral700,
            height: 1.55,
          ),
        ),

        const SizedBox(height: 20),

        // Banner transaksi aktif (menunggu COD), mengikuti website: hanya untuk
        // pembeli pada produk yang masih dijual.
        if (activeOrder != null && !isOwner && !_isSold)
          _buildActiveOrderBanner(),

        const SizedBox(height: 24),

        if (_isSold)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
            decoration: BoxDecoration(
              color: AppColors.neutral100,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: AppColors.neutral200),
            ),
            alignment: Alignment.center,
            child: Text(
              'Produk ini sudah tidak dijual.',
              textAlign: TextAlign.center,
              style: AppTextStyles.label().copyWith(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppColors.neutral600,
              ),
            ),
          )
        else if (isOwner) ...[
          // Aksi pemilik produk.
          SizedBox(
            width: double.infinity,
            height: 46,
            child: ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.lime,
                foregroundColor: AppColors.charcoal,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              onPressed: onEditTap,
              icon: const Icon(Icons.edit_outlined, size: 18),
              label: Text(
                'Edit Produk',
                style: AppTextStyles.label().copyWith(
                  fontWeight: FontWeight.w700,
                  fontSize: 14.5,
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            height: 46,
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.errorBase,
                side: const BorderSide(color: AppColors.errorBase),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              onPressed: onDeleteTap,
              icon: const Icon(Icons.delete_outline, size: 18),
              label: Text(
                'Hapus Produk',
                style: AppTextStyles.label().copyWith(
                  fontWeight: FontWeight.w700,
                  fontSize: 14.5,
                  color: AppColors.errorBase,
                ),
              ),
            ),
          ),
        ] else ...[
          // Tombol Lebar Penuh: "Chat Penjual"
          SizedBox(
            width: double.infinity,
            height: 46,
            child: ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.lime,
                foregroundColor: AppColors.charcoal,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              onPressed: onChatTap,
              icon: const Icon(
                Icons.chat_bubble_outline_rounded,
                size: 18,
                color: AppColors.charcoal,
              ),
              label: Text(
                'Chat Penjual',
                style: AppTextStyles.label().copyWith(
                  fontWeight: FontWeight.w700,
                  color: AppColors.charcoal,
                  fontSize: 14.5,
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          // Baris Input Penawaran Harga & Tombol "Tawar Harga"
          Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: 46,
                  child: TextField(
                    controller: offerController,
                    keyboardType: TextInputType.number,
                    style: AppTextStyles.body().copyWith(
                      fontWeight: FontWeight.w600,
                      fontSize: 13.5,
                    ),
                    decoration: InputDecoration(
                      prefixText: 'Rp. ',
                      prefixStyle: AppTextStyles.body().copyWith(
                        fontWeight: FontWeight.w600,
                        color: AppColors.charcoal,
                        fontSize: 13.5,
                      ),
                      filled: true,
                      fillColor: AppColors.surfaceElevated,
                      contentPadding:
                          const EdgeInsets.symmetric(horizontal: 14),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide:
                            const BorderSide(color: AppColors.neutral300),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide:
                            const BorderSide(color: AppColors.neutral300),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: const BorderSide(color: AppColors.charcoal),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              SizedBox(
                height: 46,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.lime,
                    foregroundColor: AppColors.charcoal,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                  ),
                  onPressed: onSubmitOffer,
                  child: Text(
                    'Tawar Harga',
                    style: AppTextStyles.label().copyWith(
                      fontWeight: FontWeight.w700,
                      color: AppColors.charcoal,
                      fontSize: 14,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }

  /// Banner kuning "Tawaran disepakati · Menunggu COD" + tombol Buka Chat.
  Widget _buildActiveOrderBanner() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.warningTint,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.warningBase),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: const BoxDecoration(
              color: AppColors.warningTint,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.schedule_rounded,
              size: 18,
              color: AppColors.warningShade,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Tawaran disepakati · Menunggu COD',
                  style: AppTextStyles.label().copyWith(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                    color: AppColors.warningShade,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  isOwner
                      ? 'Buka chat untuk menyelesaikan transaksi setelah COD.'
                      : 'Sepakati waktu & lokasi COD dengan penjual.',
                  style: AppTextStyles.caption().copyWith(
                    fontSize: 11,
                    height: 1.3,
                    color: AppColors.warningShade,
                  ),
                ),
              ],
            ),
          ),
          if (onOpenChat != null) ...[
            const SizedBox(width: 8),
            Material(
              color: AppColors.warningBase,
              borderRadius: BorderRadius.circular(8),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: onOpenChat,
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                  child: Text(
                    'Buka Chat',
                    style: AppTextStyles.caption().copyWith(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// Kartu "Area / Titik COD" dengan aksi Salin & buka Google Maps.
  Widget _buildCodCard(BuildContext context) {
    final area = product.location.trim();
    final patokan = (product.patokanLokasi ?? '').trim();
    if (area.isEmpty && patokan.isEmpty) return const SizedBox.shrink();

    Future<void> copyLocation() async {
      final text = [area, if (patokan.isNotEmpty) patokan].join(' · ');
      await Clipboard.setData(ClipboardData(text: text));
      if (!context.mounted) return;
      showAppToast(
        context,
        message: 'Lokasi COD disalin.',
        type: AppToastType.success,
      );
    }

    Future<void> openMaps() async {
      final query = [area, if (patokan.isNotEmpty) patokan]
          .where((e) => e.isNotEmpty)
          .join(', ');
      final uri = Uri.parse(
        'https://www.google.com/maps/search/?api=1&query=${Uri.encodeComponent(query)}',
      );
      try {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      } catch (_) {
        if (!context.mounted) return;
        showAppToast(
          context,
          message: 'Tidak dapat membuka Google Maps.',
          type: AppToastType.error,
        );
      }
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surfacePage,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.neutral200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.location_on_outlined,
                size: 18,
                color: AppColors.neutral600,
              ),
              const SizedBox(width: 6),
              Text(
                'Area / Titik COD',
                style: AppTextStyles.label().copyWith(
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                  color: AppColors.charcoal,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (area.isNotEmpty)
            Text(
              area,
              style: AppTextStyles.body().copyWith(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppColors.neutral800,
              ),
            ),
          if (patokan.isNotEmpty) ...[
            if (area.isNotEmpty) const SizedBox(height: 2),
            Text(
              patokan,
              style: AppTextStyles.body().copyWith(
                fontSize: 12.5,
                color: AppColors.neutral600,
              ),
            ),
          ],
          const SizedBox(height: 10),
          Row(
            children: [
              OutlinedButton.icon(
                onPressed: copyLocation,
                icon: const Icon(Icons.copy_rounded, size: 15),
                label: const Text('Salin'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.charcoal,
                  side: const BorderSide(color: AppColors.neutral300),
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  minimumSize: const Size(0, 34),
                  textStyle: AppTextStyles.caption().copyWith(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              OutlinedButton.icon(
                onPressed: openMaps,
                icon: const Icon(Icons.map_outlined, size: 15),
                label: const Text('Maps'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.charcoal,
                  side: const BorderSide(color: AppColors.neutral300),
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  minimumSize: const Size(0, 34),
                  textStyle: AppTextStyles.caption().copyWith(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSellerInfoRow(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(8),
              splashColor: AppColors.charcoal.withAlpha(25),
              highlightColor: AppColors.charcoal.withAlpha(18),
              onTap: () {
                if (product.sellerId != null && product.sellerId!.isNotEmpty) {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => SellerProfilePage(
                        sellerId: product.sellerId!,
                      ),
                    ),
                  );
                } else {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => SellerProfilePage(
                        sellerName: product.sellerName,
                        location: product.location,
                        rating: 4.5,
                      ),
                    ),
                  );
                }
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 19,
                      backgroundColor: AppColors.neutral200,
                      backgroundImage: product.sellerAvatarUrl != null
                          ? appNetworkImageProvider(
                              product.sellerAvatarUrl,
                              context: context,
                              logicalWidth: 38,
                            )
                          : null,
                      child: product.sellerAvatarUrl == null
                          ? const Icon(Icons.person,
                              color: AppColors.textOnDark, size: 22)
                          : null,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Flexible(
                                child: Text(
                                  product.sellerName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTextStyles.label().copyWith(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 14.5,
                                    color: AppColors.charcoal,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              const Icon(
                                Icons.star,
                                color: AppColors.ratingYellow,
                                size: 16,
                              ),
                              const SizedBox(width: 3),
                              Text(
                                sellerReviewsCount > 0
                                    ? sellerRating.toStringAsFixed(1)
                                    : '—',
                                style: AppTextStyles.label().copyWith(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13,
                                  color: AppColors.charcoal,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${product.location} · '
                            '${product.sellerIsOnline ? 'Online' : 'Terakhir dilihat'}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTextStyles.caption().copyWith(
                              color: AppColors.textMuted,
                              fontSize: 11.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        IconButton(
          icon: const Icon(
            Icons.more_vert,
            color: AppColors.textSecondary,
            size: 20,
          ),
          onPressed: onReportTap,
        ),
      ],
    );
  }

  Widget _buildStatusChip(String label, {required bool isGreen}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      decoration: BoxDecoration(
        color: isGreen ? AppColors.lime : AppColors.neutral100,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        label,
        style: AppTextStyles.caption().copyWith(
          fontWeight: isGreen ? FontWeight.w800 : FontWeight.w600,
          fontSize: 12,
          color: AppColors.charcoal,
        ),
      ),
    );
  }
}
