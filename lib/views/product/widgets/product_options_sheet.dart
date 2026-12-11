import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../controllers/AuthController.dart';
import '../../../controllers/ProfileController.dart';
import '../../../core/api_exception.dart';
import '../../../models/ProductModel.dart';
import '../../../repositories/product_repository.dart';
import '../../../theme/app_colors.dart';
import '../../../theme/app_text_styles.dart';
import '../../auth/login_popup.dart';
import '../../widgets/app_toast.dart';

/// Sheet opsi produk yang dipakai bersama oleh kartu produk dan halaman detail.
///
/// Mengikuti menu opsi di website: pemilik melihat Edit/Hapus, pengguna lain
/// melihat Laporkan, dan keduanya bisa membagikan tautan produk.
Future<void> showProductOptionsSheet(
  BuildContext context,
  ProductModel product, {
  VoidCallback? onEdit,
  VoidCallback? onDelete,
}) async {
  if (AuthController.instance.isGuest) {
    await showLoginPopup(context);
    return;
  }
  if (!context.mounted) return;

  final currentUserId = ProfileController.instance.currentUser.id;
  final isOwner = product.sellerId != null &&
      product.sellerId!.isNotEmpty &&
      product.sellerId == currentUserId;

  await showModalBottomSheet<void>(
    context: context,
    backgroundColor: AppColors.surfaceElevated,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (sheetContext) {
      return SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 12),
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.neutral300,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 16),
            if (isOwner && onEdit != null)
              ListTile(
                leading: const Icon(
                  Icons.edit_outlined,
                  color: AppColors.charcoal,
                ),
                title: const Text('Edit Produk'),
                onTap: () {
                  Navigator.pop(sheetContext);
                  onEdit();
                },
              ),
            if (isOwner && onDelete != null)
              ListTile(
                leading: const Icon(Icons.delete_outline,
                    color: AppColors.errorBase),
                title: Text(
                  'Hapus Produk',
                  style: AppTextStyles.label().copyWith(
                    color: AppColors.errorBase,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                onTap: () {
                  Navigator.pop(sheetContext);
                  onDelete();
                },
              ),
            if (!isOwner)
              ListTile(
                leading:
                    const Icon(Icons.flag_outlined, color: AppColors.errorBase),
                title: Text(
                  'Laporkan Produk',
                  style: AppTextStyles.label().copyWith(
                    color: AppColors.errorBase,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                onTap: () {
                  Navigator.pop(sheetContext);
                  _showReportDialog(context, product);
                },
              ),
            ListTile(
              leading: const Icon(
                Icons.share_outlined,
                color: AppColors.charcoal,
              ),
              title: const Text('Bagikan Produk'),
              onTap: () async {
                Navigator.pop(sheetContext);
                await _copyProductLink(context, product);
              },
            ),
            const SizedBox(height: 12),
          ],
        ),
      );
    },
  );
}

Future<void> _copyProductLink(
  BuildContext context,
  ProductModel product,
) async {
  final slug = product.slug;
  final path = (slug == null || slug.isEmpty)
      ? '/produk/detail?id=${product.id}'
      : '/produk/$slug?id=${product.id}';
  await Clipboard.setData(
    ClipboardData(text: 'https://repake.dpdns.org$path'),
  );
  if (!context.mounted) return;
  showAppToast(
    context,
    message: 'Tautan "${product.title}" disalin!',
    type: AppToastType.success,
  );
}

void _showReportDialog(BuildContext context, ProductModel product) {
  const reasons = <String, String>{
    'penipuan': 'Penipuan',
    'barang_palsu': 'Barang palsu',
    'konten_tidak_pantas': 'Konten tidak pantas',
    'harga_tidak_wajar': 'Harga tidak wajar',
    'lainnya': 'Lainnya',
  };
  var selected = 'penipuan';
  final detailController = TextEditingController();

  void snack(String message, {AppToastType type = AppToastType.info}) {
    if (!context.mounted) return;
    showAppToast(context, message: message, type: type);
  }

  showDialog<void>(
    context: context,
    builder: (dialogContext) => StatefulBuilder(
      builder: (dialogContext, setDialogState) => AlertDialog(
        title: const Text('Laporkan Produk'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Produk "${product.title.replaceAll('\n', ' ')}" '
                'dari ${product.sellerName}.',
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
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.errorBase,
            ),
            onPressed: () async {
              final detail = detailController.text.trim();
              if (detail.length < 5) {
                snack('Keterangan minimal 5 karakter.',
                    type: AppToastType.warning);
                return;
              }
              Navigator.pop(dialogContext);
              try {
                await ProductRepository().reportProduct(
                  id: product.id,
                  alasan: selected,
                  keterangan: detail,
                );
                snack('Laporan Anda telah dikirim dan sedang ditinjau.',
                    type: AppToastType.success);
              } on ApiException catch (e) {
                snack(e.displayMessage, type: AppToastType.error);
              } catch (_) {
                snack('Gagal mengirim laporan. Coba lagi.',
                    type: AppToastType.error);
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
