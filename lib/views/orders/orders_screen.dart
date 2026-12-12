import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../controllers/AuthController.dart';
import '../../controllers/OrderController.dart';
import '../../controllers/ProfileController.dart';
import '../../models/OrderModel.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_text_styles.dart';
import '../navigation/main_shell.dart';
import '../widgets/app_network_image.dart';
import '../widgets/app_toast.dart';

/// Halaman daftar pesanan (Pembelian / Penjualan).
class OrdersScreen extends StatefulWidget {
  const OrdersScreen({
    super.key,
    this.initialRole,
    this.initialView,
  });

  /// Hanya dipakai saat halaman dibuka langsung (mis. dari notifikasi):
  /// `OrderController.roleBuying` / `roleSelling`.
  final String? initialRole;

  /// `OrderController.viewActive` / `viewHistory`.
  final String? initialView;

  @override
  State<OrdersScreen> createState() => _OrdersScreenState();
}

class _OrdersScreenState extends State<OrdersScreen> {
  late final OrderController _controller;
  final _scrollController = ScrollController();

  String? get _userId => ProfileController.instance.currentUser.id;

  /// Indeks tab Transaksi di navbar; dipakai untuk memuat ulang daftar setiap
  /// kali tab dibuka (IndexedStack tidak membangun ulang halaman).
  static const int _ordersTabIndex = 3;
  ValueListenable<int>? _tabIndex;

  @override
  void initState() {
    super.initState();
    _controller = OrderController();
    _scrollController.addListener(_onScroll);
    AuthController.instance.role.addListener(_onRoleChanged);
    // Tab Transaksi dibangun oleh IndexedStack sejak awal; jangan memanggil
    // API saat masih guest agar tidak memicu 401.
    if (!AuthController.instance.isGuest) {
      final applied = _controller.configure(
        role: widget.initialRole,
        view: widget.initialView,
      );
      if (!applied) _controller.load();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final notifier = MainShellScope.maybeOf(context)?.tabIndex;
    if (notifier != _tabIndex) {
      _tabIndex?.removeListener(_onTabChanged);
      _tabIndex = notifier;
      _tabIndex?.addListener(_onTabChanged);
    }
  }

  /// Muat ulang diam-diam saat tab Transaksi dibuka kembali, mis. setelah
  /// penjual menerima tawaran dari layar chat.
  void _onTabChanged() {
    if (_tabIndex?.value != _ordersTabIndex) return;
    if (AuthController.instance.isGuest) return;
    _controller.refresh();
    OrderController.instance.refresh();
  }

  void _onRoleChanged() {
    if (!mounted) return;
    if (AuthController.instance.isGuest) {
      _controller.reset();
    } else {
      _controller.load();
    }
  }

  @override
  void dispose() {
    _tabIndex?.removeListener(_onTabChanged);
    AuthController.instance.role.removeListener(_onRoleChanged);
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    _controller.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    if (_scrollController.position.extentAfter < 300) {
      _controller.loadMore();
    }
  }

  // ---------------------------------------------------------------------------
  // BUILD
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.surfacePage,
      appBar: AppBar(
        backgroundColor: AppColors.surfaceElevated,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
        iconTheme: const IconThemeData(color: AppColors.textPrimary),
        title: Text('Pesanan', style: AppTextStyles.h5()),
      ),
      body: SafeArea(
        top: false,
        child: ListenableBuilder(
          listenable: _controller,
          builder: (context, _) {
            return Column(
              children: [
                _buildRoleTabs(),
                _buildFilters(),
                Expanded(child: _buildList()),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildRoleTabs() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: AppColors.neutral100,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          children: [
            Expanded(
              child: _roleTab(
                'Pembelian',
                _controller.activeBuyingCount,
                _controller.role == OrderController.roleBuying,
                () => _controller.setRole(OrderController.roleBuying),
              ),
            ),
            Expanded(
              child: _roleTab(
                'Penjualan',
                _controller.activeSellingCount,
                _controller.role == OrderController.roleSelling,
                () => _controller.setRole(OrderController.roleSelling),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _roleTab(
    String label,
    int count,
    bool selected,
    VoidCallback onTap,
  ) {
    final textColor =
        selected ? AppColors.textPrimary : AppColors.textSecondary;
    return Material(
      color: selected ? AppColors.surfaceElevated : Colors.transparent,
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 9),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                label,
                style: AppTextStyles.label().copyWith(
                  color: textColor,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
              if (count > 0) ...[
                const SizedBox(width: 6),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                  decoration: BoxDecoration(
                    color: selected ? AppColors.lime : AppColors.neutral300,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    '$count',
                    style: AppTextStyles.smallLabel().copyWith(
                      fontSize: 10,
                      height: 1.3,
                      fontWeight: FontWeight.w700,
                      color: AppColors.charcoal,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFilters() {
    final showStatus = _controller.view == OrderController.viewHistory;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      child: Row(
        children: [
          _filterChip(
            'Aktif',
            _controller.view == OrderController.viewActive,
            () => _controller.setView(OrderController.viewActive),
          ),
          _filterChip(
            'Riwayat',
            _controller.view == OrderController.viewHistory,
            () => _controller.setView(OrderController.viewHistory),
          ),
          if (showStatus) ...[
            const SizedBox(width: 4),
            Container(width: 1, height: 22, color: AppColors.borderDefault),
            const SizedBox(width: 12),
            _filterChip(
              'Semua',
              _controller.statusFilter == OrderController.statusAll,
              () => _controller.setStatusFilter(OrderController.statusAll),
            ),
            _filterChip(
              'Selesai',
              _controller.statusFilter == OrderController.statusDone,
              () => _controller.setStatusFilter(OrderController.statusDone),
            ),
            _filterChip(
              'Batal',
              _controller.statusFilter == OrderController.statusCancelled,
              () =>
                  _controller.setStatusFilter(OrderController.statusCancelled),
            ),
          ],
        ],
      ),
    );
  }

  Widget _filterChip(String label, bool selected, VoidCallback onTap) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        label: Text(label),
        selected: selected,
        showCheckmark: false,
        onSelected: (_) => onTap(),
        backgroundColor: AppColors.surfaceElevated,
        selectedColor: AppColors.charcoal,
        side: BorderSide(
          color: selected ? AppColors.charcoal : AppColors.borderDefault,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
        ),
        labelStyle: AppTextStyles.smallLabel().copyWith(
          color: selected ? AppColors.textOnDark : AppColors.textSecondary,
          fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
        ),
        visualDensity: VisualDensity.compact,
        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
    );
  }

  Widget _buildList() {
    if (_controller.status == OrderListStatus.loading) {
      return const Center(
        child: CircularProgressIndicator(color: AppColors.charcoal),
      );
    }

    if (_controller.status == OrderListStatus.error) {
      return _errorState();
    }

    if (_controller.items.isEmpty) {
      return RefreshIndicator(
        onRefresh: _controller.refresh,
        color: AppColors.charcoal,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            SizedBox(
              height: MediaQuery.of(context).size.height * 0.5,
              child: _emptyState(),
            ),
          ],
        ),
      );
    }

    final items = _controller.items;
    return RefreshIndicator(
      onRefresh: _controller.refresh,
      color: AppColors.charcoal,
      child: ListView.builder(
        controller: _scrollController,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        itemCount: items.length + (_controller.loadingMore ? 1 : 0),
        itemBuilder: (context, index) {
          if (index >= items.length) {
            return const Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: Center(
                child: SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.4,
                    color: AppColors.charcoal,
                  ),
                ),
              ),
            );
          }
          return _orderCard(items[index]);
        },
      ),
    );
  }

  Widget _errorState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              Icons.cloud_off_outlined,
              size: 48,
              color: AppColors.neutral400,
            ),
            const SizedBox(height: 12),
            Text(
              _controller.error ?? 'Gagal memuat pesanan.',
              textAlign: TextAlign.center,
              style: AppTextStyles.body()
                  .copyWith(fontSize: 14, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 16),
            OutlinedButton(
              onPressed: _controller.load,
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.textPrimary,
                side: const BorderSide(color: AppColors.borderStrong),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              child: const Text('Coba lagi'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _emptyState() {
    final isBuying = _controller.role == OrderController.roleBuying;
    final isHistory = _controller.view == OrderController.viewHistory;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 96,
              height: 96,
              decoration: const BoxDecoration(
                color: AppColors.neutral100,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.receipt_long_outlined,
                size: 44,
                color: AppColors.neutral400,
              ),
            ),
            const SizedBox(height: 20),
            Text(
              isHistory ? 'Belum Ada Riwayat' : 'Belum Ada Pesanan Aktif',
              textAlign: TextAlign.center,
              style: AppTextStyles.h5(),
            ),
            const SizedBox(height: 8),
            Text(
              isBuying
                  ? 'Pesanan yang kamu beli akan muncul di sini.'
                  : 'Pesanan yang kamu jual akan muncul di sini.',
              textAlign: TextAlign.center,
              style: AppTextStyles.body()
                  .copyWith(fontSize: 13, color: AppColors.textSecondary),
            ),
          ],
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // KARTU PESANAN
  // ---------------------------------------------------------------------------

  Widget _orderCard(OrderModel order) {
    final isBuyer = order.isBuyer(_userId);
    final counterpart = isBuyer ? order.seller : order.buyer;
    final actions = _actionButtons(order);
    final negotiated = order.product.price > order.hargaFinal;
    final note = _orderNote(order, isBuyer: isBuyer);

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: AppColors.surfaceElevated,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.borderDefault),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header kartu: lawan transaksi, tanggal, badge status.
            Container(
              padding: const EdgeInsets.only(bottom: 12),
              decoration: const BoxDecoration(
                border: Border(
                  bottom: BorderSide(color: AppColors.neutral100),
                ),
              ),
              child: Row(
                children: [
                  Text(
                    '${order.counterpartLabel(_userId)}:',
                    style: AppTextStyles.caption().copyWith(
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                      color: AppColors.neutral400,
                    ),
                  ),
                  const SizedBox(width: 8),
                  _CounterpartyAvatar(
                    url: counterpart.avatarUrl,
                    name: counterpart.name,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      counterpart.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.label().copyWith(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    '•',
                    style: AppTextStyles.caption()
                        .copyWith(color: AppColors.neutral300),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    order.createdAtLabel,
                    style: AppTextStyles.caption().copyWith(
                      fontSize: 11,
                      color: AppColors.textMuted,
                    ),
                  ),
                  const SizedBox(width: 10),
                  _statusBadge(order),
                ],
              ),
            ),
            const SizedBox(height: 14),

            // Body: thumbnail, judul, harga deal, catatan.
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _thumbnail(order.product.coverImageUrl),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        order.product.title.isEmpty
                            ? 'Produk tidak tersedia'
                            : order.product.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.label().copyWith(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Wrap(
                        spacing: 8,
                        runSpacing: 2,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            'Harga Deal',
                            style: AppTextStyles.caption().copyWith(
                              fontSize: 11,
                              fontWeight: FontWeight.w500,
                              color: AppColors.textMuted,
                            ),
                          ),
                          Text(
                            order.hargaFinalFormatted,
                            style: AppTextStyles.label().copyWith(
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          if (negotiated)
                            Text(
                              _rupiah(order.product.price),
                              style: AppTextStyles.caption().copyWith(
                                fontSize: 12,
                                color: AppColors.neutral400,
                                decoration: TextDecoration.lineThrough,
                              ),
                            ),
                        ],
                      ),
                      if (note != null) ...[
                        const SizedBox(height: 4),
                        Text(
                          note,
                          style: AppTextStyles.caption().copyWith(
                            fontSize: 11,
                            height: 1.35,
                            color: AppColors.textMuted,
                          ),
                        ),
                      ],
                      if (order.isCancelled &&
                          (order.cancelReason?.isNotEmpty ?? false)) ...[
                        const SizedBox(height: 4),
                        Text(
                          'Alasan: ${order.cancelReason}',
                          style: AppTextStyles.caption()
                              .copyWith(color: AppColors.errorShade),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),

            if (actions.isNotEmpty) ...[
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.only(top: 12),
                decoration: const BoxDecoration(
                  border: Border(
                    top: BorderSide(color: AppColors.neutral100),
                  ),
                ),
                child: Align(
                  alignment: Alignment.centerRight,
                  child: Wrap(spacing: 8, runSpacing: 8, children: actions),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  /// Catatan kecil di bawah harga, mengikuti `order-card.blade.php`.
  String? _orderNote(OrderModel order, {required bool isBuyer}) {
    final completedAt = order.completedAt;
    if (order.isCompleted && completedAt != null) {
      final buffer = StringBuffer(
        'Selesai pada ${_formatDateTime(completedAt)} WIB',
      );
      if (order.completionType == 'stock_available') {
        buffer.write(' · stok masih tersedia');
      }
      if (order.completedBy == 'buyer') {
        buffer.write(' · dikonfirmasi pembeli');
      }
      return buffer.toString();
    }
    if (!isBuyer && order.isAgreed) {
      return 'Sudah COD? Konfirmasi "Barang Diterima" agar transaksi selesai '
          'dan bisa diulas.';
    }
    return null;
  }

  /// `12 Des 2026, 14.05` (WIB) untuk catatan penyelesaian.
  String _formatDateTime(DateTime value) {
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'Mei',
      'Jun',
      'Jul',
      'Agu',
      'Sep',
      'Okt',
      'Nov',
      'Des',
    ];
    final local = value.toLocal();
    final month = months[local.month - 1];
    final hour = local.hour.toString().padLeft(2, '0');
    final minute = local.minute.toString().padLeft(2, '0');
    return '${local.day} $month ${local.year}, $hour.$minute';
  }

  /// `Rp 1.150.000` untuk harga asli yang dicoret.
  String _rupiah(int value) {
    final digits = value.toString().replaceAllMapped(
          RegExp(r'\B(?=(\d{3})+(?!\d))'),
          (_) => '.',
        );
    return 'Rp $digits';
  }

  Widget _thumbnail(String? url) {
    return Container(
      width: 64,
      height: 64,
      decoration: BoxDecoration(
        color: AppColors.neutral100,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.neutral200),
      ),
      clipBehavior: Clip.antiAlias,
      child: (url == null || url.isEmpty)
          ? _thumbnailFallback()
          : AppNetworkImage(
              url: url,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => _thumbnailFallback(),
            ),
    );
  }

  Widget _thumbnailFallback() {
    return const Center(
      child: Icon(
        Icons.image_outlined,
        size: 24,
        color: AppColors.neutral400,
      ),
    );
  }

  Widget _statusBadge(OrderModel order) {
    Color background = AppColors.neutral100;
    Color border = AppColors.neutral200;
    Color foreground = AppColors.neutral700;
    Color dot = AppColors.neutral400;
    if (order.isAgreed) {
      background = AppColors.warningTint;
      border = AppColors.warningBase.withValues(alpha: 0.5);
      foreground = AppColors.warningShade;
      dot = AppColors.warningBase;
    } else if (order.isCompleted) {
      background = AppColors.successTint;
      border = AppColors.successBase.withValues(alpha: 0.5);
      foreground = AppColors.successShade;
      dot = AppColors.successBase;
    } else if (order.isCancelled) {
      background = AppColors.errorTint;
      border = AppColors.errorBase.withValues(alpha: 0.5);
      foreground = AppColors.errorShade;
      dot = AppColors.errorBase;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(color: dot, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
          Text(
            order.statusLabel,
            style: AppTextStyles.smallLabel().copyWith(
              fontSize: 11,
              height: 1.4,
              fontWeight: FontWeight.w700,
              color: foreground,
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _actionButtons(OrderModel order) {
    final isBuyer = order.isBuyer(_userId);
    final isSeller = order.isSeller(_userId);
    final buttons = <Widget>[];

    if (order.isAgreed) {
      if (isBuyer) {
        buttons.add(_actionButton(
          'Barang Diterima',
          filled: true,
          onTap: () => _confirmReceipt(order),
        ));
      }
      if (isSeller) {
        buttons.add(_actionButton(
          'Selesaikan',
          filled: true,
          onTap: () => _completeAsSeller(order),
        ));
      }
      buttons.add(_actionButton(
        'Batalkan',
        onTap: () => _cancel(order),
      ));
    } else if (isSeller && order.isCompleted && !order.isStockOut) {
      buttons.add(_actionButton(
        'Tandai Stok Habis',
        onTap: () => _markStockOut(order),
      ));
    }

    // Ulasan tersedia untuk pembeli maupun penjual pada order selesai.
    if (order.isCompleted && !order.hasReviewed) {
      buttons.add(_actionButton(
        'Beri Ulasan',
        onTap: () => _review(order),
      ));
    } else if (order.isCompleted && order.hasReviewed) {
      buttons.add(_reviewedBadge());
    }

    return buttons;
  }

  /// Penanda "Sudah Diulas" (web: chip netral dengan bintang amber).
  Widget _reviewedBadge() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.neutral100,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(
            '★',
            style: TextStyle(fontSize: 12, color: AppColors.ratingYellow),
          ),
          const SizedBox(width: 4),
          Text(
            'Sudah Diulas',
            style: AppTextStyles.smallLabel().copyWith(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _actionButton(
    String label, {
    required VoidCallback onTap,
    bool filled = false,
  }) {
    final text = Text(
      label,
      style: AppTextStyles.smallLabel().copyWith(
        fontWeight: FontWeight.w700,
        color: filled ? AppColors.charcoal : AppColors.textPrimary,
      ),
    );
    final onPressed = _controller.isActing ? null : onTap;

    if (filled) {
      return SizedBox(
        height: 36,
        child: FilledButton(
          onPressed: onPressed,
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.lime,
            foregroundColor: AppColors.charcoal,
            disabledBackgroundColor: AppColors.neutral200,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
            ),
          ),
          child: text,
        ),
      );
    }

    return SizedBox(
      height: 36,
      child: OutlinedButton(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.textPrimary,
          side: const BorderSide(color: AppColors.borderStrong),
          padding: const EdgeInsets.symmetric(horizontal: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
          ),
        ),
        child: text,
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // AKSI + DIALOG
  // ---------------------------------------------------------------------------

  Future<void> _confirmReceipt(OrderModel order) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppColors.surfaceElevated,
        title: Text('Konfirmasi Terima', style: AppTextStyles.h5()),
        content: Text(
          'Tandai pesanan "${order.product.title}" sebagai diterima dan selesai?',
          style: AppTextStyles.body().copyWith(fontSize: 14),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.lime,
              foregroundColor: AppColors.charcoal,
            ),
            child: const Text('Ya, Konfirmasi'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;
    final success = await _controller.confirmReceipt(order);
    if (!mounted) return;
    _showFeedback(success);
  }

  Future<void> _completeAsSeller(OrderModel order) async {
    final type = await showDialog<String>(
      context: context,
      builder: (dialogContext) => SimpleDialog(
        backgroundColor: AppColors.surfaceElevated,
        title: Text('Selesaikan Pesanan', style: AppTextStyles.h5()),
        children: [
          SimpleDialogOption(
            onPressed: () => Navigator.of(dialogContext).pop('stock_out'),
            child: _completionOption(
              Icons.inventory_2_outlined,
              'Stok habis',
              'Barang sudah terjual / tidak tersedia lagi.',
            ),
          ),
          SimpleDialogOption(
            onPressed: () => Navigator.of(dialogContext).pop('stock_available'),
            child: _completionOption(
              Icons.check_circle_outline,
              'Stok tersedia',
              'Barang masih tersedia untuk dijual lagi.',
            ),
          ),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Batal'),
            ),
          ),
        ],
      ),
    );

    if (type == null || !mounted) return;
    final success = await _controller.completeAsSeller(order, type);
    if (!mounted) return;
    _showFeedback(success);
  }

  Widget _completionOption(IconData icon, String title, String subtitle) {
    return Row(
      children: [
        Icon(icon, size: 22, color: AppColors.charcoal),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style:
                    AppTextStyles.label().copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: AppTextStyles.caption()
                    .copyWith(color: AppColors.textSecondary),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _markStockOut(OrderModel order) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppColors.surfaceElevated,
        title: Text('Tandai Stok Habis', style: AppTextStyles.h5()),
        content: Text(
          'Tandai stok "${order.product.title}" sebagai habis?',
          style: AppTextStyles.body().copyWith(fontSize: 14),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.lime,
              foregroundColor: AppColors.charcoal,
            ),
            child: const Text('Ya, Tandai'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;
    final success = await _controller.completeAsSeller(order, 'stock_out');
    if (!mounted) return;
    _showFeedback(success);
  }

  Future<void> _cancel(OrderModel order) async {
    final reason = await showDialog<String>(
      context: context,
      builder: (_) => _CancelOrderDialog(productTitle: order.product.title),
    );

    if (reason == null || !mounted) return;
    final trimmed = reason.trim();
    final success = await _controller.cancel(
      order,
      trimmed.isEmpty ? null : trimmed,
    );
    if (!mounted) return;
    _showFeedback(success);
  }

  Future<void> _review(OrderModel order) async {
    final success = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _ReviewDialog(
        productTitle: order.product.title,
        onSubmit: (rating, komentar) => _controller.submitReview(
          order,
          rating: rating,
          komentar: komentar,
        ),
      ),
    );

    if (!mounted || success == null) return;
    _showFeedback(success);
  }

  void _showFeedback(bool success) {
    // Segarkan instance badge navbar agar jumlah pesanan aktif ikut turun
    // setelah aksi (batalkan/selesaikan/ulas).
    if (success) OrderController.instance.refresh();
    final text = success
        ? (_controller.message ?? 'Berhasil.')
        : (_controller.error ?? 'Gagal memproses pesanan.');

    showAppToast(
      context,
      message: text,
      type: success ? AppToastType.success : AppToastType.error,
    );
    _controller.clearFeedback();
  }
}

/// Dialog pembatalan dengan alasan opsional. Mengembalikan teks alasan
/// (bisa string kosong) saat dikonfirmasi, atau `null` saat dibatalkan.
class _CancelOrderDialog extends StatefulWidget {
  const _CancelOrderDialog({required this.productTitle});

  final String productTitle;

  @override
  State<_CancelOrderDialog> createState() => _CancelOrderDialogState();
}

class _CancelOrderDialogState extends State<_CancelOrderDialog> {
  final _reasonController = TextEditingController();

  @override
  void dispose() {
    _reasonController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      scrollable: true,
      backgroundColor: AppColors.surfaceElevated,
      title: Text('Batalkan Pesanan', style: AppTextStyles.h5()),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Batalkan pesanan "${widget.productTitle}"? Tindakan ini tidak bisa dibatalkan.',
            style: AppTextStyles.body().copyWith(fontSize: 14),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _reasonController,
            maxLines: 3,
            maxLength: 200,
            textInputAction: TextInputAction.done,
            style: AppTextStyles.body().copyWith(fontSize: 14),
            decoration: InputDecoration(
              isDense: true,
              hintText: 'Alasan pembatalan (opsional)',
              hintStyle: AppTextStyles.body()
                  .copyWith(fontSize: 13, color: AppColors.textMuted),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: const BorderSide(color: AppColors.borderDefault),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: const BorderSide(color: AppColors.charcoal),
              ),
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Kembali'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(_reasonController.text),
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.errorBase,
            foregroundColor: AppColors.textOnDark,
          ),
          child: const Text('Batalkan Pesanan'),
        ),
      ],
    );
  }
}

/// Dialog ulasan bintang + komentar opsional.
///
/// Mengembalikan `true` saat ulasan berhasil terkirim, `false` saat gagal,
/// atau `null` saat dibatalkan.
class _ReviewDialog extends StatefulWidget {
  const _ReviewDialog({
    required this.productTitle,
    required this.onSubmit,
  });

  final String productTitle;
  final Future<bool> Function(int rating, String? komentar) onSubmit;

  @override
  State<_ReviewDialog> createState() => _ReviewDialogState();
}

class _ReviewDialogState extends State<_ReviewDialog> {
  final _commentController = TextEditingController();
  int _rating = 5;
  bool _submitting = false;

  @override
  void dispose() {
    _commentController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_submitting || _rating < 1) return;
    setState(() => _submitting = true);

    final komentar = _commentController.text.trim();
    final success = await widget.onSubmit(
      _rating,
      komentar.isEmpty ? null : komentar,
    );

    if (!mounted) return;
    Navigator.of(context).pop(success);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      scrollable: true,
      backgroundColor: AppColors.surfaceElevated,
      title: Text('Beri Ulasan', style: AppTextStyles.h5()),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Bagaimana pengalaman transaksi "${widget.productTitle}"?',
            style: AppTextStyles.body().copyWith(fontSize: 14),
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(5, (index) {
              final star = index + 1;
              final selected = star <= _rating;
              return IconButton(
                onPressed:
                    _submitting ? null : () => setState(() => _rating = star),
                tooltip: '$star bintang',
                visualDensity: VisualDensity.compact,
                icon: Icon(
                  selected ? Icons.star_rounded : Icons.star_border_rounded,
                  size: 32,
                  color:
                      selected ? AppColors.ratingYellow : AppColors.neutral400,
                ),
              );
            }),
          ),
          const SizedBox(height: 4),
          TextField(
            controller: _commentController,
            enabled: !_submitting,
            maxLines: 3,
            maxLength: 500,
            textInputAction: TextInputAction.done,
            style: AppTextStyles.body().copyWith(fontSize: 14),
            decoration: InputDecoration(
              isDense: true,
              hintText: 'Komentar (opsional)',
              hintStyle: AppTextStyles.body()
                  .copyWith(fontSize: 13, color: AppColors.textMuted),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: const BorderSide(color: AppColors.borderDefault),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: const BorderSide(color: AppColors.charcoal),
              ),
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: _submitting ? null : () => Navigator.of(context).pop(),
          child: const Text('Batal'),
        ),
        FilledButton(
          onPressed: (_submitting || _rating < 1) ? null : _submit,
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.lime,
            foregroundColor: AppColors.charcoal,
          ),
          child: _submitting
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: AppColors.charcoal,
                  ),
                )
              : const Text('Kirim'),
        ),
      ],
    );
  }
}

/// Avatar lawan transaksi 24px (web: `avatar size="xs"`) dengan fallback
/// ikon orang bila URL kosong / gagal dimuat.
class _CounterpartyAvatar extends StatelessWidget {
  const _CounterpartyAvatar({required this.url, required this.name});

  final String? url;
  final String name;

  @override
  Widget build(BuildContext context) {
    final imageUrl = url;
    final fallback = Container(
      width: 24,
      height: 24,
      color: AppColors.neutral200,
      child: const Icon(Icons.person, size: 14, color: AppColors.neutral500),
    );

    return Container(
      width: 24,
      height: 24,
      decoration: BoxDecoration(
        color: AppColors.neutral200,
        shape: BoxShape.circle,
        border: Border.all(color: AppColors.neutral200),
      ),
      clipBehavior: Clip.antiAlias,
      child: (imageUrl == null || imageUrl.isEmpty)
          ? fallback
          : AppNetworkImage(
              url: imageUrl,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => fallback,
            ),
    );
  }
}
