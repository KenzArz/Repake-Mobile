import '../core/api_config.dart';
import 'OfferModel.dart';
import 'ProductModel.dart';

/// Jenis percakapan berdasarkan peran current user.
/// Digunakan untuk filter "Membeli" dan "Menjual".
enum ConversationType {
  buying, // Current user = pembeli
  selling, // Current user = penjual
}

/// Satu percakapan chat antara 2 user tentang 1 produk.
///
/// Field lama dipertahankan agar widget chat tetap kompatibel; data baru
/// (`other_user`, `latest_offer`, `presence`) diisi dari `ConversationResource`.
class ChatModel {
  const ChatModel({
    required this.id,
    required this.product,
    required this.sellerId,
    required this.sellerName,
    required this.buyerId,
    required this.buyerName,
    this.sellerAvatarUrl,
    this.buyerAvatarUrl,
    this.lastMessage,
    this.lastMessageTime,
    this.unreadCount = 0,
    this.otherUserId,
    this.otherUserName,
    this.otherUserAvatarUrl,
    this.otherUserIsOnline = false,
    this.lastMessageSenderId,
    this.latestOffer,
    this.createdAt,
  });

  final String id;

  /// Produk yang dibicarakan dalam chat ini.
  final ProductModel product;

  /// ID penjual (pemilik produk).
  final String sellerId;
  final String sellerName;
  final String? sellerAvatarUrl;

  /// ID pembeli (yang tertarik beli).
  final String buyerId;
  final String buyerName;
  final String? buyerAvatarUrl;

  /// Preview pesan terakhir untuk chat list.
  final String? lastMessage;
  final DateTime? lastMessageTime;

  /// Jumlah pesan belum dibaca oleh current user.
  final int unreadCount;

  /// Lawan bicara menurut server (`other_user`), bisa null.
  final String? otherUserId;
  final String? otherUserName;
  final String? otherUserAvatarUrl;

  /// Status online lawan bicara (dari `other_user.is_online`).
  final bool otherUserIsOnline;

  /// Pengirim pesan terakhir (untuk prefix "Anda:").
  final String? lastMessageSenderId;

  /// Tawaran terakhir pada percakapan ini (bila ada).
  final OfferModel? latestOffer;

  final DateTime? createdAt;

  /// Tentukan jenis conversation berdasarkan current user ID.
  ConversationType getConversationType(String currentUserId) {
    return currentUserId == buyerId
        ? ConversationType.buying
        : ConversationType.selling;
  }

  /// Dapatkan nama lawan bicara berdasarkan current user ID.
  String getOtherUserName(String currentUserId) {
    final other = otherUserName;
    if (other != null && other.isNotEmpty) return other;
    return currentUserId == buyerId ? sellerName : buyerName;
  }

  /// Dapatkan avatar lawan bicara berdasarkan current user ID.
  String? getOtherUserAvatar(String currentUserId) {
    final other = otherUserAvatarUrl;
    if (other != null && other.isNotEmpty) return other;
    return currentUserId == buyerId ? sellerAvatarUrl : buyerAvatarUrl;
  }

  /// Dapatkan ID lawan bicara berdasarkan current user ID.
  String getOtherUserId(String currentUserId) {
    final other = otherUserId;
    if (other != null && other.isNotEmpty) return other;
    return currentUserId == buyerId ? sellerId : buyerId;
  }

  /// Apakah current user adalah penjual?
  bool isSeller(String currentUserId) {
    if (sellerId.isNotEmpty) return currentUserId == sellerId;
    final other = otherUserId;
    if (other != null && other.isNotEmpty) return currentUserId != other;
    return false;
  }

  /// Format waktu terakhir untuk chat list "18.20".
  String get lastTimeLabel {
    if (lastMessageTime == null) return '';
    final hour = lastMessageTime!.hour.toString().padLeft(2, '0');
    final minute = lastMessageTime!.minute.toString().padLeft(2, '0');
    return '$hour.$minute';
  }

  /// `fromJson` dari `ConversationResource` API v1.
  factory ChatModel.fromJson(Map<String, dynamic> json) {
    final buyer = _map(json['buyer']);
    final seller = _map(json['seller']);
    final other = _map(json['other_user']);
    final last = _map(json['last_message']);

    final buyerName = _string(buyer['name']);
    final sellerName = _string(seller['name']);

    final rawProduct = json['product'];
    final ProductModel product = rawProduct is Map<String, dynamic>
        ? ProductModel.fromJson(rawProduct)
        : ProductModel(
            id: '',
            title: '(Produk dihapus)',
            price: 0,
            sellerName: sellerName,
            location: '',
            createdAt: DateTime.now(),
            condition: '',
            status: 'Tidak tersedia',
          );

    String? preview;
    if (last.isNotEmpty) {
      final body = last['body'];
      final type = _string(last['type']).toLowerCase();
      if (body is String && body.trim().isNotEmpty) {
        preview = body.trim();
      } else if (type == 'offer') {
        preview = 'Menawar ${_rupiah(_toInt(last['offer_amount']))}';
      } else if (type == 'image') {
        preview = '[Gambar]';
      } else if (type == 'system') {
        preview = 'Pesan sistem';
      } else if (last['image_urls'] is List &&
          (last['image_urls'] as List).isNotEmpty) {
        preview = '[Gambar]';
      }
    }

    final rawOffer = json['latest_offer'];

    return ChatModel(
      id: _string(json['id']),
      product: product,
      sellerId: _string(seller['id']),
      sellerName: sellerName,
      sellerAvatarUrl: _url(seller['avatar_url']),
      buyerId: _string(buyer['id']),
      buyerName: buyerName,
      buyerAvatarUrl: _url(buyer['avatar_url']),
      lastMessage: preview,
      lastMessageTime: _date(json['last_message_at']) ??
          _date(last['created_at']) ??
          _date(json['created_at']),
      unreadCount: _toInt(json['unread_count']),
      otherUserId: other.isNotEmpty ? _string(other['id']) : null,
      otherUserName: other.isNotEmpty ? _string(other['name']) : null,
      otherUserAvatarUrl: other.isNotEmpty ? _url(other['avatar_url']) : null,
      otherUserIsOnline: other['is_online'] == true,
      lastMessageSenderId:
          last.isNotEmpty ? _nullableString(last['sender_id']) : null,
      latestOffer: rawOffer is Map<String, dynamic>
          ? OfferModel.fromJson(rawOffer)
          : null,
      createdAt: _date(json['created_at']),
    );
  }

  ChatModel copyWith({
    String? id,
    ProductModel? product,
    String? sellerId,
    String? sellerName,
    String? buyerId,
    String? buyerName,
    String? sellerAvatarUrl,
    String? buyerAvatarUrl,
    String? lastMessage,
    DateTime? lastMessageTime,
    int? unreadCount,
    String? otherUserId,
    String? otherUserName,
    String? otherUserAvatarUrl,
    bool? otherUserIsOnline,
    String? lastMessageSenderId,
    OfferModel? latestOffer,
    DateTime? createdAt,
  }) {
    return ChatModel(
      id: id ?? this.id,
      product: product ?? this.product,
      sellerId: sellerId ?? this.sellerId,
      sellerName: sellerName ?? this.sellerName,
      buyerId: buyerId ?? this.buyerId,
      buyerName: buyerName ?? this.buyerName,
      sellerAvatarUrl: sellerAvatarUrl ?? this.sellerAvatarUrl,
      buyerAvatarUrl: buyerAvatarUrl ?? this.buyerAvatarUrl,
      lastMessage: lastMessage ?? this.lastMessage,
      lastMessageTime: lastMessageTime ?? this.lastMessageTime,
      unreadCount: unreadCount ?? this.unreadCount,
      otherUserId: otherUserId ?? this.otherUserId,
      otherUserName: otherUserName ?? this.otherUserName,
      otherUserAvatarUrl: otherUserAvatarUrl ?? this.otherUserAvatarUrl,
      otherUserIsOnline: otherUserIsOnline ?? this.otherUserIsOnline,
      lastMessageSenderId: lastMessageSenderId ?? this.lastMessageSenderId,
      latestOffer: latestOffer ?? this.latestOffer,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  static Map<String, dynamic> _map(dynamic value) {
    return value is Map<String, dynamic> ? value : const <String, dynamic>{};
  }

  static String _string(dynamic value) => value?.toString() ?? '';

  static String? _nullableString(dynamic value) {
    if (value == null) return null;
    final text = value.toString();
    return text.isEmpty ? null : text;
  }

  static String? _url(dynamic value) {
    if (value is! String || value.isEmpty) return null;
    return ApiConfig.resolveUrl(value);
  }

  static int _toInt(dynamic value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    if (value is String) {
      final cleaned = value.replaceAll(RegExp(r'[^0-9]'), '');
      return int.tryParse(cleaned) ?? 0;
    }
    return 0;
  }

  static DateTime? _date(dynamic value) {
    if (value is String && value.isNotEmpty) {
      return DateTime.tryParse(value)?.toLocal();
    }
    return null;
  }

  static String _rupiah(int amount) {
    final digits = amount.toString().replaceAllMapped(
          RegExp(r'\B(?=(\d{3})+(?!\d))'),
          (_) => '.',
        );
    return 'Rp $digits';
  }
}
