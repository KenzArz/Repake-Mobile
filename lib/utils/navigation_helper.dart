import 'package:flutter/material.dart';

import '../controllers/AuthController.dart';
import '../controllers/ProfileController.dart';
import '../models/ChatModel.dart';
import '../models/ProductModel.dart';
import '../views/auth/login_popup.dart';
import '../views/chat/chat_room_screen.dart';
import '../views/product/product_detail.dart';
import '../views/search/product_list_screen.dart';

/// Centralized navigation helper untuk menghindari code duplication.
/// Single source of truth untuk semua navigasi dalam app.
class NavigationHelper {
  NavigationHelper._(); // Private constructor untuk prevent instantiation

  /// Navigate ke halaman daftar produk (filter per slug kategori / kata kunci).
  static Future<void> toProductList(
    BuildContext context, {
    String? initialCategorySlug,
    String? initialQuery,
  }) {
    return Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (context) => ProductListScreen(
          initialCategorySlug: initialCategorySlug,
          initialQuery: initialQuery,
        ),
      ),
    );
  }

  /// Navigate ke profile page (seller atau user profile)
  ///
  /// Digunakan oleh:
  /// - TopAppBar onProfileTap
  /// - Product card seller tap
  /// - Chat user avatar tap
  ///
  /// Jika user adalah guest, akan menampilkan login popup terlebih dahulu.
  static Future<void> toProfile(BuildContext context, {String? userId}) {
    // Cek apakah user adalah guest
    if (AuthController.instance.isGuest) {
      // Tampilkan login popup dari temanmu
      return showLoginPopup(context).then((success) {
        // Jika login berhasil, buka profile
        if (success == true && context.mounted) {
          return Navigator.push<void>(
            context,
            MaterialPageRoute(
              builder: (context) => const SellerProfilePage(isOwnProfile: true),
            ),
          );
        }
      });
    }

    // User sudah login, langsung buka profile
    // TODO: Jika userId provided, load specific user profile
    return Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (context) => SellerProfilePage(
          sellerId: userId,
          isOwnProfile: userId == null,
        ),
      ),
    );
  }

  /// Navigate ke product detail page
  static Future<void> toProductDetail(
    BuildContext context,
    ProductModel product,
  ) {
    return Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (context) => ProductDetailPage(product: product),
      ),
    );
  }

  /// Buka ruang chat dari sebuah percakapan yang sudah ada.
  ///
  /// Dipakai banner order aktif di detail produk. Data lengkap tetap dimuat
  /// ulang oleh `ChatController.openConversation` memakai [conversationId].
  static Future<void> toChatRoom(
    BuildContext context, {
    required String conversationId,
    required ProductModel product,
  }) {
    if (AuthController.instance.isGuest) {
      return showLoginPopup(context);
    }
    final chat = ChatModel(
      id: conversationId,
      product: product,
      sellerId: product.sellerId ?? '',
      sellerName: product.sellerName,
      buyerId: '',
      buyerName: '',
    );
    return Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (context) => ChatRoomScreen(
          chat: chat,
          currentUserId: ProfileController.instance.currentUser.id,
        ),
      ),
    );
  }

  /// Navigate back (safe wrapper dengan check)
  static void back(BuildContext context, {dynamic result}) {
    if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop(result);
    }
  }

  /// Push replacement (replace current route)
  static Future<void> toReplacement(
    BuildContext context,
    Widget page,
  ) {
    return Navigator.pushReplacement<void, void>(
      context,
      MaterialPageRoute(builder: (context) => page),
    );
  }
}
