import 'package:flutter/material.dart';

import '../../controllers/NotificationController.dart';
import '../../models/NotificationModel.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_text_styles.dart';

/// Halaman daftar notifikasi pengguna.
class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  final _controller = NotificationController.instance;
  final _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    // Tunda agar notifyListeners tidak terjadi saat fase build (badge
    // TopAppBar di rute sebelumnya juga mendengarkan controller ini).
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _controller.load();
    });
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    if (_scrollController.position.extentAfter < 300) {
      _controller.loadMore();
    }
  }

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
        title: Text('Notifikasi', style: AppTextStyles.h5()),
        actions: [
          ListenableBuilder(
            listenable: _controller,
            builder: (context, _) {
              final hasUnread = _controller.unreadCount > 0;
              return TextButton(
                onPressed: hasUnread ? _markAllRead : null,
                child: Text(
                  'Tandai semua dibaca',
                  style: AppTextStyles.smallLabel().copyWith(
                    fontWeight: FontWeight.w700,
                    color: hasUnread
                        ? AppColors.textPrimary
                        : AppColors.textMuted,
                  ),
                ),
              );
            },
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: SafeArea(
        top: false,
        child: ListenableBuilder(
          listenable: _controller,
          builder: (context, _) => _buildBody(),
        ),
      ),
    );
  }

  Widget _buildBody() {
    if (_controller.status == NotificationListStatus.loading) {
      return const Center(
        child: CircularProgressIndicator(color: AppColors.charcoal),
      );
    }

    if (_controller.status == NotificationListStatus.error) {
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
          return Column(
            children: [
              _notificationTile(items[index]),
              if (index < items.length - 1)
                const Divider(
                  height: 1,
                  indent: 68,
                  color: AppColors.borderDefault,
                ),
            ],
          );
        },
      ),
    );
  }

  Widget _notificationTile(NotificationModel item) {
    final unread = item.isUnread;
    return Material(
      color: unread ? AppColors.lime50 : AppColors.surfacePage,
      child: InkWell(
        onTap: () => _controller.markReadLocally(item.id),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color:
                      unread ? AppColors.lime100 : AppColors.neutral100,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  _iconFor(item),
                  size: 20,
                  color: unread ? AppColors.charcoal : AppColors.neutral600,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Text(
                            item.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: AppTextStyles.label().copyWith(
                              fontWeight:
                                  unread ? FontWeight.w700 : FontWeight.w500,
                            ),
                          ),
                        ),
                        if (unread) ...[
                          const SizedBox(width: 8),
                          Container(
                            width: 8,
                            height: 8,
                            margin: const EdgeInsets.only(top: 6),
                            decoration: const BoxDecoration(
                              color: AppColors.errorBase,
                              shape: BoxShape.circle,
                            ),
                          ),
                        ],
                      ],
                    ),
                    if (item.body.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        item.body,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.caption().copyWith(
                          color: AppColors.textSecondary,
                          height: 1.45,
                        ),
                      ),
                    ],
                    const SizedBox(height: 4),
                    Text(
                      item.timeAgo,
                      style: AppTextStyles.caption().copyWith(
                        color: AppColors.textMuted,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  IconData _iconFor(NotificationModel item) {
    final key = '${item.kind} ${item.type}'.toLowerCase();
    if (key.contains('order') || key.contains('pesanan')) {
      return Icons.receipt_long_outlined;
    }
    if (key.contains('offer') || key.contains('tawar')) {
      return Icons.local_offer_outlined;
    }
    if (key.contains('review') || key.contains('ulasan')) {
      return Icons.star_outline_rounded;
    }
    if (key.contains('chat') ||
        key.contains('message') ||
        key.contains('pesan')) {
      return Icons.chat_bubble_outline_rounded;
    }
    return Icons.notifications_none_rounded;
  }

  Widget _emptyState() {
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
                Icons.notifications_none_rounded,
                size: 44,
                color: AppColors.neutral400,
              ),
            ),
            const SizedBox(height: 20),
            Text('Belum Ada Notifikasi', style: AppTextStyles.h5()),
            const SizedBox(height: 8),
            Text(
              'Kabar terbaru tentang pesanan dan aktivitasmu akan muncul di sini.',
              textAlign: TextAlign.center,
              style: AppTextStyles.body()
                  .copyWith(fontSize: 13, color: AppColors.textSecondary),
            ),
          ],
        ),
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
              _controller.error ?? 'Gagal memuat notifikasi.',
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

  Future<void> _markAllRead() async {
    final success = await _controller.markAllRead();
    if (!mounted) return;

    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          success
              ? 'Semua notifikasi ditandai sudah dibaca.'
              : (_controller.error ?? 'Gagal menandai notifikasi.'),
          style: AppTextStyles.body()
              .copyWith(fontSize: 14, color: AppColors.textOnDark),
        ),
        backgroundColor:
            success ? AppColors.charcoal : AppColors.errorBase,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
    );
    _controller.clearError();
  }
}
