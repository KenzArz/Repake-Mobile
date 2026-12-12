import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../controllers/AuthController.dart';
import '../../controllers/ChatController.dart';
import '../../controllers/ProfileController.dart';
import '../../models/ChatModel.dart';
import '../../models/OfferModel.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_text_styles.dart';
import '../../utils/navigation_helper.dart';
import '../auth/login_popup.dart';
import '../navigation/main_shell.dart';
import '../navigation/top_appBar.dart';
import '../widgets/app_network_image.dart';
import 'chat_room_screen.dart';

/// Filter untuk daftar chat (dipetakan ke query API).
enum ChatFilter {
  all('Semua Pesan', 'semua'),
  buying('Membeli', 'membeli'),
  selling('Menjual', 'menjual'),
  unread('Belum Terbaca', 'belum');

  const ChatFilter(this.label, this.apiValue);

  final String label;
  final String apiValue;
}

/// Halaman daftar percakapan chat (REST API `/api/v1/chats`).
class ChatListScreen extends StatefulWidget {
  const ChatListScreen({super.key});

  @override
  State<ChatListScreen> createState() => _ChatListScreenState();
}

class _ChatListScreenState extends State<ChatListScreen> {
  final ChatController _controller = ChatController.instance;
  final _scrollController = ScrollController();

  ChatFilter _selectedFilter = ChatFilter.all;

  /// Indeks tab Chat di navbar. Dipakai untuk menyegarkan daftar setiap kali
  /// tab dibuka, karena IndexedStack tidak membangun ulang halaman.
  static const int _chatTabIndex = 4;
  ValueListenable<int>? _tabIndex;

  String get _currentUserId => ProfileController.instance.currentUser.id;

  @override
  void initState() {
    super.initState();
    AuthController.instance.role.addListener(_onRoleChanged);
    // Tunda pemuatan ke setelah frame pertama: ChatController dipakai bersama
    // oleh badge navbar, sehingga notifyListeners() saat build akan memicu
    // "setState() called during build" pada ListenableBuilder di atasnya.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (AuthController.instance.isGuest) {
        _controller.resetList();
      } else {
        _controller.loadList(filter: _selectedFilter.apiValue);
      }
    });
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

  /// Segarkan daftar percakapan saat tab Chat dibuka kembali (mis. setelah
  /// chat baru dibuat dari halaman detail produk).
  void _onTabChanged() {
    if (_tabIndex?.value != _chatTabIndex) return;
    if (AuthController.instance.isGuest) return;
    _controller.refreshList();
  }

  void _onRoleChanged() {
    if (AuthController.instance.isGuest) {
      _controller.resetList();
    } else {
      _controller.loadList(filter: _selectedFilter.apiValue);
    }
  }

  @override
  void dispose() {
    _tabIndex?.removeListener(_onTabChanged);
    AuthController.instance.role.removeListener(_onRoleChanged);
    _scrollController.dispose();
    super.dispose();
  }

  void _onFilterChanged(ChatFilter filter) {
    if (filter == _selectedFilter) return;
    setState(() => _selectedFilter = filter);
    _controller.loadList(filter: filter.apiValue);
  }

  void _retry() {
    _controller.loadList(filter: _selectedFilter.apiValue);
  }

  void _openChatRoom(ChatModel chat) {
    Navigator.of(context)
        .push(
      MaterialPageRoute(
        builder: (_) => ChatRoomScreen(
          chat: chat,
          currentUserId: _currentUserId,
        ),
      ),
    )
        .then((_) {
      if (mounted) _controller.refreshList();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            // Top AppBar tanpa search (hanya logo + profile)
            TopAppBar(
              scrollController: _scrollController,
              showSearch: false,
              onProfileTap: () => NavigationHelper.toProfile(context),
            ),

            // Filter dropdown
            _FilterDropdown(
              selectedFilter: _selectedFilter,
              unreadTotal: _controller.conversations
                  .fold(0, (sum, chat) => sum + chat.unreadCount),
              onChanged: _onFilterChanged,
            ),

            // Chat list
            Expanded(
              child: AnimatedBuilder(
                animation: _controller,
                builder: (context, _) => _buildBody(),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBody() {
    final status = _controller.listStatus;
    final chats = _controller.conversations;

    if (status == ChatListStatus.loading) {
      return const Center(
        child: CircularProgressIndicator(color: AppColors.lime700),
      );
    }

    if (status == ChatListStatus.error) {
      return _ErrorState(
        message: _controller.listError ?? 'Gagal memuat daftar chat.',
        onRetry: _retry,
      );
    }

    return RefreshIndicator(
      color: AppColors.lime700,
      onRefresh: _controller.refreshList,
      child: chats.isEmpty
          ? ListView(
              controller: _scrollController,
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.only(bottom: 80),
              children: [
                SizedBox(
                  height: 320,
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            AuthController.instance.isGuest
                                ? 'Masuk untuk mulai chat'
                                : 'Belum Ada Percakapan',
                            textAlign: TextAlign.center,
                            style: AppTextStyles.label().copyWith(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Mulai chat dari halaman detail barang.',
                            textAlign: TextAlign.center,
                            style: AppTextStyles.body().copyWith(
                              fontSize: 13,
                              color: AppColors.textMuted,
                            ),
                          ),
                          if (AuthController.instance.isGuest) ...[
                            const SizedBox(height: 16),
                            FilledButton(
                              style: FilledButton.styleFrom(
                                backgroundColor: AppColors.lime,
                                foregroundColor: AppColors.charcoal,
                              ),
                              onPressed: () => showLoginPopup(
                                context,
                                onSuccess: () => _controller.loadList(
                                  filter: _selectedFilter.apiValue,
                                ),
                              ),
                              child: const Text('Masuk ke RePake'),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            )
          : ListView.builder(
              controller: _scrollController,
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(8, 0, 8, 80),
              itemCount: chats.length,
              itemBuilder: (context, i) {
                final chat = chats[i];
                return _ChatListTile(
                  chat: chat,
                  currentUserId: _currentUserId,
                  onTap: () => _openChatRoom(chat),
                );
              },
            ),
    );
  }
}

/// Dropdown filter chat.
class _FilterDropdown extends StatelessWidget {
  const _FilterDropdown({
    required this.selectedFilter,
    required this.unreadTotal,
    required this.onChanged,
  });

  final ChatFilter selectedFilter;

  /// Jumlah pesan belum dibaca seluruh percakapan (badge di samping judul).
  final int unreadTotal;
  final ValueChanged<ChatFilter> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: Row(
        children: [
          PopupMenuButton<ChatFilter>(
            initialValue: selectedFilter,
            onSelected: onChanged,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            offset: const Offset(0, 4),
            itemBuilder: (_) => [
              for (final filter in ChatFilter.values)
                PopupMenuItem(
                  value: filter,
                  child: Text(
                    filter.label,
                    style: AppTextStyles.label().copyWith(
                      fontSize: 15,
                      fontWeight: filter == selectedFilter
                          ? FontWeight.w700
                          : FontWeight.w400,
                      color: filter == selectedFilter
                          ? AppColors.textPrimary
                          : AppColors.neutral700,
                    ),
                  ),
                ),
            ],
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Web: text-[20px] font-extrabold dengan chevron 16.
                Text(
                  selectedFilter.label,
                  style: AppTextStyles.h5().copyWith(
                    fontSize: 20,
                    height: 1.2,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(width: 4),
                if (unreadTotal > 0) ...[
                  _UnreadBadge(count: unreadTotal),
                  const SizedBox(width: 4),
                ],
                const Icon(Icons.arrow_drop_down,
                    size: 20, color: AppColors.textPrimary),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Satu item chat di list, mengikuti `chat/partials/sidebar.blade.php`:
/// avatar 32, nama 15 bold, judul produk 14 bold (2 baris), preview 13,
/// waktu 12, dan badge belum dibaca kecil di samping waktu.
class _ChatListTile extends StatelessWidget {
  const _ChatListTile({
    required this.chat,
    required this.currentUserId,
    required this.onTap,
  });

  final ChatModel chat;
  final String currentUserId;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final otherUserName = chat.getOtherUserName(currentUserId);
    final otherAvatar = chat.getOtherUserAvatar(currentUserId);
    final hasUnread = chat.unreadCount > 0;

    final preview = chat.lastMessage;
    final fromMe = chat.lastMessageSenderId != null &&
        chat.lastMessageSenderId == currentUserId;
    final previewText = preview == null
        ? null
        : fromMe
            ? 'Anda: $preview'
            : preview;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: _Avatar(url: otherAvatar, size: 32),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Nama + waktu + jumlah belum dibaca
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          otherUserName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTextStyles.label().copyWith(
                            fontSize: 15,
                            height: 1.2,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ),
                      if (hasUnread) ...[
                        const SizedBox(width: 6),
                        _UnreadBadge(count: chat.unreadCount),
                      ],
                      if (chat.lastTimeLabel.isNotEmpty) ...[
                        const SizedBox(width: 6),
                        Text(
                          chat.lastTimeLabel,
                          style: AppTextStyles.caption().copyWith(
                            fontSize: 12,
                            height: 1.2,
                            color: AppColors.textMuted,
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 2),

                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Judul produk (web: text-sm font-bold, 2 baris)
                            Text(
                              chat.product.title,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: AppTextStyles.label().copyWith(
                                fontSize: 14,
                                height: 1.3,
                                fontWeight: FontWeight.w700,
                                color: AppColors.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 4),

                            // Preview pesan terakhir (web: text-[13px])
                            if (previewText != null)
                              Text(
                                previewText,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTextStyles.caption().copyWith(
                                  fontSize: 13,
                                  height: 1.35,
                                  color: AppColors.textMuted,
                                ),
                              ),
                          ],
                        ),
                      ),
                      if (chat.latestOffer != null) ...[
                        const SizedBox(width: 8),
                        _OfferBadge(offer: chat.latestOffer!),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Badge jumlah pesan belum dibaca (h-4 min-w-4, bg error, teks 10).
class _UnreadBadge extends StatelessWidget {
  const _UnreadBadge({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 16,
      constraints: const BoxConstraints(minWidth: 16),
      padding: const EdgeInsets.symmetric(horizontal: 4),
      alignment: Alignment.center,
      decoration: const BoxDecoration(
        color: AppColors.errorBase,
        borderRadius: BorderRadius.all(Radius.circular(999)),
      ),
      child: Text(
        '$count',
        style: AppTextStyles.caption().copyWith(
          fontSize: 10,
          height: 1,
          fontWeight: FontWeight.w700,
          color: AppColors.textOnDark,
        ),
      ),
    );
  }
}

/// Penanda status tawaran terakhir (lingkaran 24px, ikon putih).
class _OfferBadge extends StatelessWidget {
  const _OfferBadge({required this.offer});

  final OfferModel offer;

  @override
  Widget build(BuildContext context) {
    late final Color color;
    late final IconData icon;
    switch (offer.status) {
      case OfferStatus.pending:
        color = AppColors.warningBase;
        icon = Icons.schedule_rounded;
      case OfferStatus.accepted:
        color = AppColors.successBase;
        icon = Icons.check_rounded;
      case OfferStatus.rejected:
        color = AppColors.errorBase;
        icon = Icons.close_rounded;
      case OfferStatus.cancelled:
        color = AppColors.neutral400;
        icon = Icons.remove_rounded;
    }

    return Container(
      width: 24,
      height: 24,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      child: Icon(icon, size: 14, color: AppColors.textOnDark),
    );
  }
}

/// Avatar bulat dengan fallback ikon.
class _Avatar extends StatelessWidget {
  const _Avatar({required this.url, required this.size});

  final String? url;
  final double size;

  @override
  Widget build(BuildContext context) {
    final fallback = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: AppColors.neutral300,
        shape: BoxShape.circle,
      ),
      child: Icon(
        Icons.person,
        size: size * 0.55,
        color: AppColors.textSecondary,
      ),
    );

    if (url == null || url!.isEmpty) return fallback;

    return ClipOval(
      child: SizedBox(
        width: size,
        height: size,
        child: AppNetworkImage(
          url: url!,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => fallback,
        ),
      ),
    );
  }
}

/// Tampilan error + tombol coba lagi.
class _ErrorState extends StatelessWidget {
  const _ErrorState({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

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
              onPressed: onRetry,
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
