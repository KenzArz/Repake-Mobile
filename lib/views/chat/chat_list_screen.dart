import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../controllers/AuthController.dart';
import '../../controllers/ChatController.dart';
import '../../controllers/ProfileController.dart';
import '../../models/ChatModel.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_text_styles.dart';
import '../../utils/navigation_helper.dart';
import '../auth/login_popup.dart';
import '../navigation/main_shell.dart';
import '../navigation/top_appBar.dart';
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
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.chat_bubble_outline,
                          size: 48,
                          color: AppColors.neutral400,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          AuthController.instance.isGuest
                              ? 'Masuk untuk mulai chat'
                              : 'Belum ada chat',
                          style: AppTextStyles.h5()
                              .copyWith(color: AppColors.textMuted),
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
              ],
            )
          : ListView.separated(
              controller: _scrollController,
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.only(bottom: 80),
              itemCount: chats.length,
              separatorBuilder: (_, __) => const Divider(
                height: 1,
                indent: 76,
                color: AppColors.borderDefault,
              ),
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
    required this.onChanged,
  });

  final ChatFilter selectedFilter;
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
                  child: Text(filter.label, style: AppTextStyles.body()),
                ),
            ],
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(selectedFilter.label, style: AppTextStyles.h5()),
                const SizedBox(width: 4),
                const Icon(Icons.arrow_drop_down,
                    size: 24, color: AppColors.textPrimary),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Satu item chat di list.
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
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Avatar lawan bicara dengan unread badge
            SizedBox(
              width: 44,
              height: 44,
              child: Stack(
                children: [
                  _Avatar(url: otherAvatar, size: 44),

                  // Unread badge di kanan atas avatar
                  if (hasUnread)
                    Positioned(
                      top: -2,
                      right: -2,
                      child: Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: AppColors.errorBase,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: AppColors.surfacePage,
                            width: 2,
                          ),
                        ),
                        constraints: const BoxConstraints(
                          minWidth: 18,
                          minHeight: 18,
                        ),
                        child: Center(
                          child: Text(
                            '${chat.unreadCount}',
                            style: AppTextStyles.caption().copyWith(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textOnDark,
                              height: 1,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 12),

            // Info chat
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Nama + waktu
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          otherUserName,
                          style: AppTextStyles.label().copyWith(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      Text(
                        chat.lastTimeLabel,
                        style: AppTextStyles.caption()
                            .copyWith(color: AppColors.textSecondary),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),

                  // Nama produk
                  Text(
                    chat.product.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.caption().copyWith(
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),

                  // Preview pesan terakhir
                  if (previewText != null)
                    Text(
                      previewText,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.caption().copyWith(
                        color: hasUnread
                            ? AppColors.textPrimary
                            : AppColors.textSecondary,
                        fontWeight:
                            hasUnread ? FontWeight.w600 : FontWeight.w400,
                      ),
                    ),
                ],
              ),
            ),

            const SizedBox(width: 8),

            // Product thumbnail
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Container(
                width: 48,
                height: 48,
                color: AppColors.neutral200,
                child: (chat.product.primaryImage?.isNotEmpty ?? false)
                    ? Image.network(
                        chat.product.primaryImage!,
                        fit: BoxFit.cover,
                        loadingBuilder: (_, child, loadingProgress) {
                          if (loadingProgress == null) return child;
                          return Center(
                            child: SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                value: loadingProgress.expectedTotalBytes !=
                                        null
                                    ? loadingProgress.cumulativeBytesLoaded /
                                        loadingProgress.expectedTotalBytes!
                                    : null,
                              ),
                            ),
                          );
                        },
                        errorBuilder: (_, __, ___) => const Icon(
                          Icons.image_outlined,
                          size: 24,
                          color: AppColors.neutral400,
                        ),
                      )
                    : const Icon(
                        Icons.image_outlined,
                        size: 24,
                        color: AppColors.neutral400,
                      ),
              ),
            ),
          ],
        ),
      ),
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
        border: Border.all(color: AppColors.borderDefault),
      ),
      child: Icon(
        Icons.person,
        size: size * 0.55,
        color: AppColors.textSecondary,
      ),
    );

    if (url == null || url!.isEmpty) return fallback;

    return ClipOval(
      child: Image.network(
        url!,
        width: size,
        height: size,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => fallback,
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
