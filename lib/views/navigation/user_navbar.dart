import 'package:flutter/material.dart';

import '../../controllers/AuthController.dart';
import '../../controllers/ChatController.dart';
import '../../controllers/OrderController.dart';
import '../../theme/app_colors.dart';
import '../auth/login_popup.dart';
import '../chat/chat_list_screen.dart';
import '../favorite/favorite_screen.dart';
import '../home/home_screen.dart';
import '../orders/orders_screen.dart';
import '../product/add_product_screen.dart';
import 'main_shell.dart';

/// Navbar untuk Mahasiswa / Guest.
///
/// Urutannya mengikuti website: Home · Favorite · Jual · Transaksi · Chat.
/// Guest hanya bisa membuka Home; tab lain memunculkan pop-up "Masuk ke RePake".
class UserNavbar extends StatefulWidget {
  const UserNavbar({super.key});

  @override
  State<UserNavbar> createState() => _UserNavbarState();
}

class _UserNavbarState extends State<UserNavbar> {
  @override
  void initState() {
    super.initState();
    AuthController.instance.role.addListener(_onRoleChanged);
    // Muat jumlah pesanan aktif untuk badge Transaksi setelah frame pertama
    // agar tidak memicu rebuild saat proses build berlangsung.
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadBadges());
  }

  @override
  void dispose() {
    AuthController.instance.role.removeListener(_onRoleChanged);
    super.dispose();
  }

  void _loadBadges() {
    if (!mounted) return;
    if (AuthController.instance.isGuest) {
      OrderController.instance.reset();
    } else {
      OrderController.instance.load();
    }
  }

  void _onRoleChanged() {
    if (!mounted) return;
    _loadBadges();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([
        ChatController.instance,
        OrderController.instance,
        AuthController.instance.role,
      ]),
      builder: (context, _) {
        final isGuest = AuthController.instance.isGuest;
        final unreadChat = isGuest ? 0 : ChatController.instance.unreadTotal;
        final activeOrders = isGuest
            ? 0
            : OrderController.instance.activeBuyingCount +
                OrderController.instance.activeSellingCount;

        return MainShell(
          // Menu di navbar bawah (urutannya harus sama dengan `pages`).
          items: [
            const NavItemData(
              label: 'Home',
              icon: Icons.home_outlined,
              selectedIcon: Icons.home_rounded,
            ),
            const NavItemData(
              label: 'Favorite',
              icon: Icons.favorite_border,
              selectedIcon: Icons.favorite,
            ),
            const NavItemData(
              label: 'Jual',
              icon: Icons.add_circle_outline_rounded,
              selectedIcon: Icons.add_circle_rounded,
            ),
            NavItemData(
              label: 'Transaksi',
              icon: Icons.receipt_long_outlined,
              selectedIcon: Icons.receipt_long_rounded,
              badgeCount: activeOrders,
              badgeColor: AppColors.lime,
              badgeTextColor: AppColors.charcoal,
            ),
            NavItemData(
              label: 'Chat',
              icon: Icons.chat_bubble_outline_rounded,
              selectedIcon: Icons.chat_bubble_rounded,
              badgeCount: unreadChat,
            ),
          ],
          // Halaman untuk tiap menu.
          pages: const [
            HomeScreen(),
            FavoriteScreen(),
            AddProductScreen(),
            OrdersScreen(),
            ChatListScreen(),
          ],
          // Validasi hak akses guest vs user.
          onBeforeChange: (targetIndex) {
            if (targetIndex > 0 && AuthController.instance.isGuest) {
              showLoginPopup(context);
              return false;
            }
            return true;
          },
        );
      },
    );
  }
}
