import 'package:http/http.dart' as http;

import '../core/api_client.dart';
import '../core/api_exception.dart';
import '../models/ChatModel.dart';
import '../models/MessageModel.dart';

/// Hasil `GET /api/v1/chats` (daftar percakapan + total unread).
class ChatListResult {
  const ChatListResult({required this.items, required this.unreadTotal});

  final List<ChatModel> items;
  final int unreadTotal;
}

/// Hasil `GET /api/v1/chats/{id}` (room lengkap).
class ChatDetailData {
  const ChatDetailData({
    required this.conversation,
    required this.messages,
    this.order,
    this.canMarkSold = false,
    this.receipts = const {},
    this.presence,
  });

  final ChatModel conversation;
  final List<MessageModel> messages;
  final Map<String, dynamic>? order;
  final bool canMarkSold;
  final Map<String, dynamic> receipts;
  final Map<String, dynamic>? presence;
}

/// Hasil `GET /api/v1/chats/{id}/messages` (polling).
class ChatPollData {
  const ChatPollData({
    required this.messages,
    this.offers = const [],
    this.receipts = const {},
    this.presence,
    this.unreadTotal = 0,
  });

  final List<MessageModel> messages;
  final List<MessageModel> offers;
  final Map<String, dynamic> receipts;
  final Map<String, dynamic>? presence;
  final int unreadTotal;
}

/// Hasil `POST /api/v1/chats/{id}/read`.
class ChatReadResult {
  const ChatReadResult({required this.receipts, required this.unreadTotal});

  final Map<String, dynamic> receipts;
  final int unreadTotal;
}

/// Repository chat consumer (`/api/v1/chats`).
class ChatRepository {
  ChatRepository({ApiClient? client}) : _client = client ?? ApiClient.shared;

  final ApiClient _client;

  /// `GET /api/v1/chats?filter=semua|membeli|menjual|belum`.
  Future<ChatListResult> fetchConversations({String filter = 'semua'}) async {
    final result = await _client.get(
      '/api/v1/chats',
      query: {'filter': filter},
    );

    final rawList = result.data is List
        ? result.dataList
        : (result.dataMap['conversations'] is List
            ? result.dataMap['conversations'] as List
            : const []);

    final items = rawList
        .whereType<Map<String, dynamic>>()
        .map(ChatModel.fromJson)
        .toList();

    return ChatListResult(
      items: items,
      unreadTotal: _toInt(result.meta?['unread_total']),
    );
  }

  /// `GET /api/v1/chats/{id}` — detail percakapan.
  Future<ChatDetailData> fetchConversation(String id) async {
    final result = await _client.get('/api/v1/chats/$id');
    final data = result.dataMap;

    final rawConversation = data['conversation'];
    final conversation = ChatModel.fromJson(
      rawConversation is Map<String, dynamic> ? rawConversation : data,
    );

    return ChatDetailData(
      conversation: conversation,
      messages: _messages(data['messages']),
      order: _mapOrNull(data['order']),
      canMarkSold: data['can_mark_sold'] == true,
      receipts: _map(data['receipts']),
      presence: _mapOrNull(data['presence']),
    );
  }

  /// `GET /api/v1/chats/{id}/messages?after=<lastId>&visible=true`.
  Future<ChatPollData> fetchMessages(
    String id, {
    String? after,
    bool visible = true,
  }) async {
    final result = await _client.get(
      '/api/v1/chats/$id/messages',
      query: {
        'visible': visible ? 'true' : 'false',
        if (after != null && after.isNotEmpty) 'after': after,
      },
    );

    final data = result.dataMap;
    return ChatPollData(
      messages: _messages(data['messages']),
      offers: _messages(data['offers']),
      receipts: _map(data['receipts']),
      presence: _mapOrNull(data['presence']),
      unreadTotal: _toInt(data['unread_total']),
    );
  }

  /// `POST /api/v1/chats/{id}/messages` (multipart).
  Future<MessageModel> sendMessage(
    String chatId, {
    required String type,
    required String clientId,
    String? body,
    int? offerAmount,
    List<String> imagePaths = const [],
  }) async {
    final fields = <String, String>{
      'type': type,
      'client_id': clientId,
      if (offerAmount != null) 'offer_amount': '$offerAmount',
    };
    final trimmedBody = body?.trim() ?? '';
    if (trimmedBody.isNotEmpty) fields['body'] = trimmedBody;

    final result = await _client.multipart(
      '/api/v1/chats/$chatId/messages',
      fields: fields,
      files: {
        if (imagePaths.isNotEmpty)
          'images[]': [
            for (final path in imagePaths)
              await http.MultipartFile.fromPath('images[]', path),
          ],
      },
    );

    return _messageFrom(result);
  }

  /// `POST /api/v1/chats/{id}/read`.
  Future<ChatReadResult> markRead(String chatId) async {
    final result = await _client.post('/api/v1/chats/$chatId/read');
    final data = result.dataMap;
    return ChatReadResult(
      receipts: _map(data['receipts']),
      unreadTotal: _toInt(data['unread_total']),
    );
  }

  /// `POST /api/v1/chats` — mulai percakapan baru.
  Future<ChatModel> startChat({
    required String productId,
    int? offerAmount,
  }) async {
    final result = await _client.post(
      '/api/v1/chats',
      body: {
        'product_id': productId,
        if (offerAmount != null) 'offer_amount': offerAmount,
      },
    );

    final data = result.dataMap;
    final raw = data['conversation'];
    return ChatModel.fromJson(
      raw is Map<String, dynamic> ? raw : data,
    );
  }

  /// `PUT /api/v1/chats/{id}/messages/{messageId}/offer`.
  Future<void> updateOffer(
    String chatId,
    String messageId,
    int offerAmount,
  ) async {
    await _client.put(
      '/api/v1/chats/$chatId/messages/$messageId/offer',
      body: {'offer_amount': offerAmount},
    );
  }

  /// `POST /api/v1/chats/{id}/messages/{messageId}/cancel`.
  Future<void> cancelOffer(String chatId, String messageId) async {
    await _client.post(
      '/api/v1/chats/$chatId/messages/$messageId/cancel',
    );
  }

  /// `POST /api/v1/chats/{id}/messages/{messageId}/accept`.
  Future<void> acceptOffer(String chatId, String messageId) async {
    await _client.post(
      '/api/v1/chats/$chatId/messages/$messageId/accept',
    );
  }

  /// `POST /api/v1/chats/{id}/messages/{messageId}/reject`.
  Future<void> rejectOffer(String chatId, String messageId) async {
    await _client.post(
      '/api/v1/chats/$chatId/messages/$messageId/reject',
    );
  }

  /// `POST /api/v1/chats/{id}/sold` (opsional).
  Future<void> markSold(
    String chatId, {
    String completionType = 'stock_out',
  }) async {
    await _client.post(
      '/api/v1/chats/$chatId/sold',
      body: {'completion_type': completionType},
    );
  }

  /// `DELETE /api/v1/chats/messages/{messageId}`.
  Future<void> deleteMessage(String messageId) async {
    await _client.delete('/api/v1/chats/messages/$messageId');
  }

  // ---------------------------------------------------------------------------
  // PARSING HELPERS
  // ---------------------------------------------------------------------------

  MessageModel _messageFrom(ApiResult result) {
    dynamic raw = result.data;
    if (raw is Map<String, dynamic>) {
      final nested = raw['message'];
      if (nested is Map<String, dynamic>) raw = nested;
    }
    if (raw is Map<String, dynamic>) {
      return MessageModel.fromJson(raw);
    }
    throw const ApiException('Respons pesan dari server tidak valid.');
  }

  List<MessageModel> _messages(dynamic raw) {
    if (raw is! List) return const [];
    return raw
        .whereType<Map<String, dynamic>>()
        .map(MessageModel.fromJson)
        .toList();
  }

  Map<String, dynamic> _map(dynamic raw) {
    return raw is Map<String, dynamic> ? raw : const <String, dynamic>{};
  }

  Map<String, dynamic>? _mapOrNull(dynamic raw) {
    if (raw is Map<String, dynamic> && raw.isNotEmpty) return raw;
    return null;
  }

  int _toInt(dynamic value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    if (value is String) return int.tryParse(value) ?? 0;
    return 0;
  }
}
