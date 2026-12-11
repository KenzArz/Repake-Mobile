import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../controllers/AuthController.dart';
import '../../controllers/ProfileController.dart';
import '../../controllers/SellerProfileController.dart';
import '../../core/api_exception.dart';
import '../../models/ProductModel.dart';
import '../../repositories/chat_repository.dart';
import '../../repositories/favorite_repository.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_text_styles.dart';
import '../admin/admin_dashboard_screen.dart';
import '../chat/chat_room_screen.dart';
import '../product/product_detail.dart';
import '../product/widgets/product_card.dart';
import 'edit_profile_screen.dart';

/// Halaman Profil Penjual (Seller Profile Page).
/// Menampilkan informasi toko/penjual, rating, statistik, dan barang-barang yang dijual.
class SellerProfilePage extends StatefulWidget {
  const SellerProfilePage({
    super.key,
    this.sellerId,
    this.sellerName = 'Midou_kun',
    this.location = 'Bekasi',
    this.rating = 4.5,
    this.isOwnProfile = false,
  });

  /// ID atau username penjual (dari detail produk) untuk load via API.
  final String? sellerId;
  final String sellerName;
  final String location;
  final double rating;
  final bool isOwnProfile;

  @override
  State<SellerProfilePage> createState() => _SellerProfilePageState();
}

class _SellerProfilePageState extends State<SellerProfilePage> {
  final _sellerController = SellerProfileController();
  bool _isFollowing = false;

  @override
  void initState() {
    super.initState();
    final key = _resolvedSellerKey;
    if (key != null && key.isNotEmpty) {
      _sellerController.load(key);
    }
  }

  /// Kunci API: ID/username dari parameter, atau ID user sendiri.
  String? get _resolvedSellerKey {
    if (widget.sellerId != null && widget.sellerId!.isNotEmpty) {
      return widget.sellerId;
    }
    if (widget.isOwnProfile) {
      final id = ProfileController.instance.currentUser.id;
      return id.isEmpty ? null : id;
    }
    return null;
  }

  @override
  void dispose() {
    _sellerController.dispose();
    super.dispose();
  }

  void _confirmLogout(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            const Icon(Icons.logout_rounded, color: AppColors.errorBase, size: 24),
            const SizedBox(width: 8),
            Text(
              'Konfirmasi Keluar',
              style: AppTextStyles.h5().copyWith(
                fontWeight: FontWeight.bold,
                fontSize: 18,
              ),
            ),
          ],
        ),
        content: Text(
          'Apakah Anda yakin ingin keluar dari akun RePake Anda?',
          style: AppTextStyles.body().copyWith(fontSize: 14.5),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(
              'Batal',
              style: AppTextStyles.label().copyWith(
                color: AppColors.neutral700,
              ),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.errorBase,
              foregroundColor: AppColors.textOnDark,
              elevation: 0,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8)),
            ),
            onPressed: () {
              Navigator.pop(ctx);
              AuthController.instance.logout();
              Navigator.of(context).popUntil((route) => route.isFirst);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: const Text('Anda telah keluar dari akun RePake.'),
                  backgroundColor: AppColors.charcoal,
                  behavior: SnackBarBehavior.floating,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8)),
                ),
              );
            },
            child: const Text('Keluar'),
          ),
        ],
      ),
    );
  }

  /// Data nama/lokasi yang akan ditampilkan (dari API atau widget param).
  String get displayName {
    if (_sellerController.status == SellerStatus.ready) {
      return _sellerController.name;
    }
    if (widget.isOwnProfile) {
      return ProfileController.instance.currentUser.name;
    }
    return widget.sellerName;
  }

  String get displayLocation {
    if (_sellerController.status == SellerStatus.ready) {
      return _sellerController.kota ?? 'Belum diatur';
    }
    if (widget.isOwnProfile) {
      final kota = ProfileController.instance.currentUser.location;
      return kota.isEmpty ? 'Belum diatur' : kota;
    }
    return widget.location;
  }

  String get _onlineSuffix {
    if (_sellerController.status == SellerStatus.ready) {
      return _sellerController.isOnline ? ' • Online' : '';
    }
    return ' • Online 10 menit lalu';
  }

  double get _rating => _sellerController.status == SellerStatus.ready
      ? _sellerController.stats.rating
      : widget.rating;

  int get _reviewsCount => _sellerController.status == SellerStatus.ready
      ? _sellerController.stats.reviewsCount
      : 48;

  String get _bio {
    if (_sellerController.status == SellerStatus.ready) {
      return _sellerController.bio ?? '';
    }
    return ProfileController.instance.currentUser.bio;
  }

  ImageProvider? _getAvatarImage() {
    if (_sellerController.status == SellerStatus.ready &&
        _sellerController.avatarUrl != null) {
      return NetworkImage(_sellerController.avatarUrl!);
    }
    // Fallback ke ProfileController
    final user = ProfileController.instance.currentUser;
    if (user.avatarUrl != null && user.avatarUrl!.isNotEmpty) {
      return NetworkImage(user.avatarUrl!);
    }
    return null;
  }

  /// Produk penjual dari API (kosong selama belum termuat).
  List<ProductModel> get _sellerProducts {
    if (_sellerController.status == SellerStatus.ready) {
      return _sellerController.products;
    }
    return const [];
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([ProfileController.instance, _sellerController]),
      builder: (context, _) {
        if (_sellerController.status == SellerStatus.loading &&
            _sellerProducts.isEmpty) {
          return const Scaffold(
            backgroundColor: AppColors.surfacePage,
            body: Center(child: CircularProgressIndicator(color: AppColors.lime600)),
          );
        }

        if (_sellerController.status == SellerStatus.error &&
            _sellerProducts.isEmpty) {
          return Scaffold(
            backgroundColor: AppColors.surfacePage,
            body: Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      _sellerController.error ?? 'Gagal memuat profil.',
                      textAlign: TextAlign.center,
                      style: AppTextStyles.body(),
                    ),
                    const SizedBox(height: 16),
                    FilledButton(
                      onPressed: () => _sellerController.load(
                        _resolvedSellerKey ?? widget.sellerName,
                      ),
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.lime500,
                        foregroundColor: AppColors.charcoal,
                      ),
                      child: const Text('Coba lagi'),
                    ),
                  ],
                ),
              ),
            ),
          );
        }

        final displayName = this.displayName;
        final displayLocation = this.displayLocation;
        final avatarImage = _getAvatarImage();
        final user = ProfileController.instance.currentUser;

        final isSelf = widget.isOwnProfile ||
            (AuthController.instance.isUser &&
                user.id.isNotEmpty &&
                user.id == _sellerController.id);

        return Scaffold(
          backgroundColor: AppColors.surfacePage,
          appBar: AppBar(
            backgroundColor: AppColors.surfaceElevated,
            elevation: 0.5,
            leading: IconButton(
              icon: const Icon(Icons.arrow_back, color: AppColors.textPrimary),
              onPressed: () => Navigator.pop(context),
            ),
            title: Text(
              displayName,
              style: AppTextStyles.h5().copyWith(
                color: AppColors.textPrimary,
                fontWeight: FontWeight.bold,
                fontSize: 18,
              ),
            ),
            actions: [
              if (isSelf)
                IconButton(
                  icon: const Icon(
                    Icons.edit_outlined,
                    color: AppColors.textPrimary,
                  ),
                  tooltip: 'Edit Profil',
                  onPressed: () async {
                    await Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => const EditProfileScreen(),
                      ),
                    );
                    // TIDAK PERLU setState - ProfileController.notifyListeners() sudah handle rebuild
                  },
                ),
              IconButton(
                icon: const Icon(Icons.share, color: AppColors.textPrimary),
                onPressed: () async {
                  final sellerKey = widget.sellerId ??
                      (_sellerController.id.isNotEmpty
                          ? _sellerController.id
                          : null);
                  if (sellerKey == null || sellerKey.isEmpty) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Tautan profil tidak tersedia.'),
                        behavior: SnackBarBehavior.floating,
                      ),
                    );
                    return;
                  }
                  await Clipboard.setData(
                    ClipboardData(
                      text: 'https://repake.dpdns.org/penjual/$sellerKey',
                    ),
                  );
                  if (!context.mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('Tautan profil $displayName disalin!'),
                      behavior: SnackBarBehavior.floating,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                  );
                },
              ),
            ],
          ),
          body: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Header info penjual
                Container(
                  color: AppColors.surfaceElevated,
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Stack(
                            children: [
                              CircleAvatar(
                                radius: 36,
                                backgroundColor: AppColors.neutral300,
                                backgroundImage: avatarImage,
                                child: avatarImage == null
                                    ? const Icon(
                                        Icons.person,
                                        size: 40,
                                        color: AppColors.textOnDark,
                                      )
                                    : null,
                              ),
                              Positioned(
                                bottom: 2,
                                right: 2,
                                child: Container(
                                  width: 14,
                                  height: 14,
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
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Flexible(
                                      child: Text(
                                        displayName,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: AppTextStyles.h5().copyWith(
                                          fontSize: 18,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    const Icon(
                                      Icons.verified,
                                      color: AppColors.successBase,
                                      size: 18,
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  '📍 $displayLocation$_onlineSuffix',
                                  style: AppTextStyles.caption().copyWith(
                                    color: AppColors.neutral600,
                                    fontSize: 13,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Row(
                                  children: [
                                    const Icon(
                                      Icons.star,
                                      color: AppColors.ratingYellow,
                                      size: 16,
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      '${_rating.toStringAsFixed(1)} '
                                      '($_reviewsCount ulasan)',
                                      style: AppTextStyles.label().copyWith(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 13,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      if (_bio.isNotEmpty) ...[
                        const SizedBox(height: 12),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.neutral50,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: AppColors.neutral100),
                          ),
                          child: Text(
                            _bio,
                            style: AppTextStyles.body().copyWith(
                              fontSize: 12.5,
                              color: AppColors.neutral700,
                              height: 1.4,
                            ),
                          ),
                        ),
                      ],
                      const SizedBox(height: 16),
                      // Tombol Ikuti & Chat ATAU Edit Profil & Keluar
                      if (isSelf)
                        Row(
                          children: [
                            Expanded(
                              flex: 3,
                              child: ElevatedButton.icon(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: AppColors.lime,
                                  foregroundColor: AppColors.textPrimary,
                                  elevation: 0,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 12),
                                ),
                                onPressed: () async {
                                  await Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (context) =>
                                          const EditProfileScreen(),
                                    ),
                                  );
                                  final key = _resolvedSellerKey;
                                  if (key != null && key.isNotEmpty) {
                                    await _sellerController.load(key);
                                  }
                                  if (mounted) setState(() {});
                                },
                                icon: const Icon(Icons.edit_outlined, size: 18),
                                label: Text(
                                  'Edit Profil',
                                  style: AppTextStyles.label().copyWith(
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              flex: 2,
                              child: OutlinedButton.icon(
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: AppColors.errorBase,
                                  side: const BorderSide(
                                      color: AppColors.errorBase, width: 1.2),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 12),
                                ),
                                onPressed: () => _confirmLogout(context),
                                icon:
                                    const Icon(Icons.logout_rounded, size: 18),
                                label: Text(
                                  'Keluar',
                                  style: AppTextStyles.label().copyWith(
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        )
                      else
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton(
                                style: OutlinedButton.styleFrom(
                                  backgroundColor: _isFollowing
                                      ? AppColors.lime.withAlpha(50)
                                      : AppColors.surfaceElevated,
                                  side: BorderSide(
                                    color: _isFollowing
                                        ? AppColors.lime700
                                        : AppColors.neutral400,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 12),
                                ),
                                onPressed: () {
                                  setState(() {
                                    _isFollowing = !_isFollowing;
                                  });
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(_isFollowing
                                          ? 'Mengikuti ${widget.sellerName}'
                                          : 'Berhenti mengikuti ${widget.sellerName}'),
                                      behavior: SnackBarBehavior.floating,
                                      duration: const Duration(seconds: 1),
                                    ),
                                  );
                                },
                                child: Text(
                                  _isFollowing
                                      ? '✓ Mengikuti'
                                      : '+ Ikuti Penjual',
                                  style: AppTextStyles.label().copyWith(
                                    color: AppColors.textPrimary,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: ElevatedButton.icon(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: AppColors.lime,
                                  foregroundColor: AppColors.textPrimary,
                                  elevation: 0,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 12),
                                ),
                                onPressed: () {
                                  _showChatBottomSheet(context);
                                },
                                icon: const Icon(Icons.chat_bubble_outline,
                                    size: 18),
                                label: Text(
                                  'Chat',
                                  style: AppTextStyles.label().copyWith(
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                    ],
                  ),
                ),
                if (isSelf && AuthController.instance.isAdmin)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                    child: SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.charcoal,
                          side: const BorderSide(color: AppColors.neutral400),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                        ),
                        onPressed: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const AdminDashboardScreen(),
                          ),
                        ),
                        icon: const Icon(Icons.dashboard_outlined, size: 18),
                        label: Text(
                          'Dashboard Admin',
                          style: AppTextStyles.label().copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                  ),
                const SizedBox(height: 12),
                // Header Daftar Produk
                Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Semua Produk (${_sellerProducts.length})',
                        style: AppTextStyles.h5().copyWith(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      Text(
                        'Urutkan: Terbaru',
                        style: AppTextStyles.caption().copyWith(
                          fontSize: 12,
                          color: AppColors.neutral600,
                        ),
                      ),
                    ],
                  ),
                ),
                // Grid Produk Penjual (2 Kolom Menggunakan ProductCard Sesuai Desain PDF)
                if (_sellerProducts.isEmpty)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 24,
                        vertical: 36,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceElevated,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppColors.neutral200),
                      ),
                      child: Column(
                        children: [
                          const Icon(
                            Icons.inventory_2_outlined,
                            size: 40,
                            color: AppColors.neutral400,
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'Belum ada produk',
                            style: AppTextStyles.h5().copyWith(
                              fontWeight: FontWeight.bold,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            isSelf
                                ? 'Produk yang kamu jual akan tampil di sini.'
                                : '$displayName belum menjual produk.',
                            textAlign: TextAlign.center,
                            style: AppTextStyles.caption().copyWith(
                              color: AppColors.textMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  )
                else
                  Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Column(
                    children: [
                      for (int i = 0; i < _sellerProducts.length; i += 2) ...[
                        if (i > 0) const SizedBox(height: 12),
                        IntrinsicHeight(
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Expanded(
                                child: _buildProductCard(
                                  context,
                                  _sellerProducts[i],
                                  avatarImage,
                                  displayName,
                                  displayLocation,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: (i + 1 < _sellerProducts.length)
                                    ? _buildProductCard(
                                        context,
                                        _sellerProducts[i + 1],
                                        avatarImage,
                                        displayName,
                                        displayLocation,
                                      )
                                    : const SizedBox.shrink(),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 32),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildProductCard(
    BuildContext context,
    ProductModel item,
    ImageProvider? avatarImage,
    String displayName,
    String displayLocation,
  ) {
    // Sinkronkan nama penjual dan lokasi dengan profil saat ini
    final productWithSeller = item.copyWith(
      sellerName: displayName,
      location: displayLocation,
    );

    return ProductCard(
      product: productWithSeller,
      sellerAvatarImage: avatarImage,
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => ProductDetailPage(
              product: productWithSeller,
            ),
          ),
        );
      },
      onFavoriteTap: () async {
        if (AuthController.instance.isGuest) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Silakan masuk untuk menyimpan favorit.'),
              behavior: SnackBarBehavior.floating,
            ),
          );
          return;
        }

        final wasFavorite = item.isFavorite;
        _sellerController.toggleFavoriteLocal(item.id);
        try {
          final result = await FavoriteRepository().toggle(item.id);
          if (result.isFavorite != !wasFavorite) {
            _sellerController.toggleFavoriteLocal(item.id);
          }
        } on ApiException catch (e) {
          _sellerController.toggleFavoriteLocal(item.id);
          if (!context.mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(e.displayMessage),
              behavior: SnackBarBehavior.floating,
            ),
          );
        } catch (_) {
          _sellerController.toggleFavoriteLocal(item.id);
        }
      },
      onMoreTap: () => _showProductOptions(context, productWithSeller),
    );
  }

  void _showProductOptions(BuildContext context, ProductModel product) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.neutral300,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 12),
              ListTile(
                leading: const Icon(
                  Icons.share_outlined,
                  color: AppColors.textPrimary,
                ),
                title: const Text('Bagikan Produk'),
                onTap: () {
                  Navigator.pop(ctx);
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('Tautan "${product.title}" disalin!'),
                      behavior: SnackBarBehavior.floating,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                  );
                },
              ),
              ListTile(
                leading:
                    const Icon(Icons.flag_outlined, color: AppColors.errorBase),
                title: Text(
                  'Laporkan Produk',
                  style: AppTextStyles.label().copyWith(
                    color: AppColors.errorBase,
                  ),
                ),
                onTap: () {
                  Navigator.pop(ctx);
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Laporan Anda telah dikirim.'),
                      behavior: SnackBarBehavior.floating,
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showChatBottomSheet(BuildContext context) async {
    final products = _sellerProducts;
    if (products.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Penjual belum memiliki produk untuk diobrolkan.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    final product = products.first;
    final msgCtrl = TextEditingController();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(
          left: 16,
          right: 16,
          top: 16,
          bottom: MediaQuery.of(ctx).viewInsets.bottom + 16,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    'Chat dengan $displayName',
                    style: AppTextStyles.label().copyWith(
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.pop(ctx),
                ),
              ],
            ),
            const SizedBox(height: 8),
            TextField(
              controller: msgCtrl,
              decoration: InputDecoration(
                hintText: 'Tulis pesan Anda...',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              maxLines: 3,
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.lime,
                  foregroundColor: AppColors.textPrimary,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                onPressed: () async {
                  final text = msgCtrl.text.trim();
                  final repository = ChatRepository();
                  try {
                    final chat = await repository.startChat(
                      productId: product.id,
                    );
                    if (text.isNotEmpty) {
                      await repository.sendMessage(
                        chat.id,
                        type: 'text',
                        clientId:
                            '${DateTime.now().microsecondsSinceEpoch}-${text.hashCode.abs()}',
                        body: text,
                      );
                    }
                    if (!context.mounted) return;
                    Navigator.pop(ctx);
                    await Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => ChatRoomScreen(
                          chat: chat,
                          currentUserId:
                              ProfileController.instance.currentUser.id,
                        ),
                      ),
                    );
                  } on ApiException catch (e) {
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(e.displayMessage),
                          behavior: SnackBarBehavior.floating,
                        ),
                      );
                    }
                  } catch (_) {
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Gagal membuka chat. Coba lagi.'),
                          behavior: SnackBarBehavior.floating,
                        ),
                      );
                    }
                  }
                },
                child: const Text('Kirim Pesan'),
              ),
            ),
          ],
        ),
      ),
    );
    msgCtrl.dispose();
  }
}
