import '../core/api_config.dart';
import 'OfferModel.dart';

/// Jenis pesan dalam chat.
enum MessageType {
  text, // Pesan teks biasa
  offer, // Penawaran harga
  image, // Gambar
  system, // Pesan sistem (perubahan status, order, dll.)
}

/// Satu pesan dalam percakapan chat.
class MessageModel {
  const MessageModel({
    required this.id,
    required this.chatId,
    required this.senderId,
    required this.timestamp,
    this.message,
    this.messageType = MessageType.text,
    this.offerData,
    this.imageUrls = const [],
    this.senderName,
    this.senderAvatarUrl,
    this.receiptStatus,
    this.isRead = false,
  });

  final String id;
  final String chatId; // ID conversation yang memiliki pesan ini
  final String senderId; // ID pengirim pesan

  /// Waktu pesan dibuat.
  final DateTime timestamp;

  /// Isi pesan teks (null jika messageType != text).
  final String? message;

  final MessageType messageType;

  /// Data penawaran (hanya ada jika messageType == offer).
  final OfferModel? offerData;

  /// URL gambar (hanya ada jika messageType == image).
  final List<String> imageUrls;

  /// Nama pengirim (dari relasi `sender`), bila tersedia.
  final String? senderName;

  /// Avatar pengirim, bila tersedia.
  final String? senderAvatarUrl;

  /// Status baca dari server (`sent|delivered|read`), bila tersedia.
  final String? receiptStatus;

  /// `true` bila pesan sudah dibaca lawan bicara.
  final bool isRead;

  bool get isSystem => messageType == MessageType.system;
  bool get isOffer => messageType == MessageType.offer;
  bool get isImage => messageType == MessageType.image;

  /// Format waktu relatif "2 jam lalu", "5 menit lalu".
  String get timeAgo {
    final diff = DateTime.now().difference(timestamp);
    if (diff.inMinutes < 1) return 'Baru saja';
    if (diff.inMinutes < 60) return '${diff.inMinutes} menit lalu';
    if (diff.inHours < 24) return '${diff.inHours} jam lalu';
    if (diff.inDays < 7) return '${diff.inDays} hari lalu';
    return '${(diff.inDays / 7).floor()} minggu lalu';
  }

  /// Format waktu untuk chat list "18.20".
  String get timeLabel {
    final hour = timestamp.hour.toString().padLeft(2, '0');
    final minute = timestamp.minute.toString().padLeft(2, '0');
    return '$hour.$minute';
  }

  /// `fromJson` dari `MessageResource` API v1.
  factory MessageModel.fromJson(Map<String, dynamic> json) {
    final rawType = json['type']?.toString().toLowerCase();
    final imageUrls = _stringList(json['image_urls']);

    MessageType type;
    switch (rawType) {
      case 'offer':
        type = MessageType.offer;
        break;
      case 'system':
        type = MessageType.system;
        break;
      case 'image':
        type = MessageType.image;
        break;
      case 'text':
        type = MessageType.text;
        break;
      default:
        // `offers[]` pada respons polling kadang tidak menyertakan `type`.
        if (json['offer_amount'] != null || json['offer_status'] != null) {
          type = MessageType.offer;
        } else {
          type = imageUrls.isNotEmpty ? MessageType.image : MessageType.text;
        }
    }

    // Lampiran gambar menang atas tipe text.
    if (imageUrls.isNotEmpty && type == MessageType.text) {
      type = MessageType.image;
    }

    final rawSender = json['sender'];
    final sender = rawSender is Map<String, dynamic>
        ? rawSender
        : const <String, dynamic>{};

    final body = json['body'];
    final text = body is String && body.trim().isNotEmpty ? body : null;

    OfferModel? offer;
    if (type == MessageType.offer) {
      offer = OfferModel(
        offeredPrice: _toInt(json['offer_amount']),
        status: offerStatusFromString(json['offer_status']?.toString()),
      );
    }

    return MessageModel(
      id: json['id']?.toString() ?? '',
      chatId: json['conversation_id']?.toString() ?? '',
      senderId: json['sender_id']?.toString() ?? '',
      timestamp: _toDate(json['created_at']),
      message: text,
      messageType: type,
      offerData: offer,
      imageUrls: imageUrls,
      senderName: sender['name']?.toString(),
      senderAvatarUrl: _resolveUrl(sender['avatar_url']),
      receiptStatus: json['receipt_status']?.toString(),
      isRead: json['read_at'] != null,
    );
  }

  MessageModel copyWith({
    String? id,
    String? chatId,
    String? senderId,
    String? message,
    MessageType? messageType,
    OfferModel? offerData,
    DateTime? timestamp,
    List<String>? imageUrls,
    String? senderName,
    String? senderAvatarUrl,
    String? receiptStatus,
    bool? isRead,
  }) {
    return MessageModel(
      id: id ?? this.id,
      chatId: chatId ?? this.chatId,
      senderId: senderId ?? this.senderId,
      message: message ?? this.message,
      messageType: messageType ?? this.messageType,
      offerData: offerData ?? this.offerData,
      timestamp: timestamp ?? this.timestamp,
      imageUrls: imageUrls ?? this.imageUrls,
      senderName: senderName ?? this.senderName,
      senderAvatarUrl: senderAvatarUrl ?? this.senderAvatarUrl,
      receiptStatus: receiptStatus ?? this.receiptStatus,
      isRead: isRead ?? this.isRead,
    );
  }

  static List<String> _stringList(dynamic value) {
    if (value is! List) return const [];
    return value
        .map((e) => e?.toString() ?? '')
        .where((e) => e.isNotEmpty)
        .map(ApiConfig.resolveUrl)
        .toList();
  }

  static String? _resolveUrl(dynamic value) {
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

  static DateTime _toDate(dynamic value) {
    if (value is String) {
      return DateTime.tryParse(value)?.toLocal() ?? DateTime.now();
    }
    return DateTime.now();
  }
}
