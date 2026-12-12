import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';

import '../core/api_exception.dart';
import '../models/ChatModel.dart';
import '../models/MessageModel.dart';
import '../models/OfferModel.dart';
import '../repositories/chat_repository.dart';

/// Status pemuatan daftar percakapan.
enum ChatListStatus { loading, ready, error }

/// Controller chat (list + room) berbasis REST API RePake v1.
///
/// - [ChatController.instance] dipakai oleh halaman daftar chat agar state
///   filter/unread tetap hidup saat berpindah tab.
/// - Halaman room membuat instance sendiri supaya timer polling-nya bisa
///   dihentikan tanpa mematikan state daftar.
class ChatController extends ChangeNotifier {
  ChatController({ChatRepository? repository, ChatModel? initialConversation})
      : _repository = repository ?? ChatRepository(),
        _conversation = initialConversation;

  /// Instance bersama untuk daftar chat.
  static final ChatController instance = ChatController();

  /// Interval polling room chat.
  static const Duration pollInterval = Duration(seconds: 3);

  final ChatRepository _repository;
  final Random _random = Random();

  // --- State daftar chat ---
  ChatListStatus _listStatus = ChatListStatus.loading;
  String? _listError;
  List<ChatModel> _conversations = const [];
  String _filter = 'semua';
  int _unreadTotal = 0;

  // --- State room chat ---
  ChatModel? _conversation;
  List<MessageModel> _messages = const [];
  Map<String, dynamic>? _order;
  Map<String, dynamic>? _receipts;
  Map<String, dynamic>? _presence;
  bool _canMarkSold = false;
  bool _roomLoading = false;
  String? _roomError;
  bool _isSending = false;
  String? _lastMessageId;
  String? _currentUserId;

  Timer? _pollTimer;
  bool _polling = false;
  bool _disposed = false;

  // ---------------------------------------------------------------------------
  // GETTERS
  // ---------------------------------------------------------------------------

  ChatListStatus get listStatus => _listStatus;
  String? get listError => _listError;
  List<ChatModel> get conversations => _conversations;
  String get filter => _filter;
  int get unreadTotal => _unreadTotal;

  ChatModel? get conversation => _conversation;
  List<MessageModel> get messages => _messages;
  Map<String, dynamic>? get order => _order;
  Map<String, dynamic>? get receipts => _receipts;
  Map<String, dynamic>? get presence => _presence;
  bool get canMarkSold => _canMarkSold;
  bool get roomLoading => _roomLoading;
  String? get roomError => _roomError;
  bool get isSending => _isSending;
  String? get lastMessageId => _lastMessageId;

  /// Apakah polling sedang aktif.
  bool get isPolling => _pollTimer?.isActive == true;

  /// ID lawan bicara pada room aktif.
  String? get otherUserId {
    final conv = _conversation;
    if (conv == null) return null;
    final me = _currentUserId;
    if (me == null || me.isEmpty) return conv.otherUserId;
    return conv.getOtherUserId(me);
  }

  /// Status online lawan bicara (presence server → fallback `other_user`).
  bool get otherUserOnline {
    final conv = _conversation;
    final presence = _presence;
    final otherId = otherUserId;

    if (presence != null && otherId != null) {
      final direct = presence[otherId];
      if (direct is Map) {
        final flag = direct['online'] ?? direct['is_online'];
        if (flag is bool) return flag;
      }

      final onlineIds = presence['online_user_ids'];
      if (onlineIds is List) {
        return onlineIds.map((e) => e.toString()).contains(otherId);
      }

      final users = presence['users'];
      if (users is List) {
        for (final user in users) {
          if (user is Map && user['id']?.toString() == otherId) {
            return user['online'] == true || user['is_online'] == true;
          }
        }
      }

      final otherPresence = presence['other_user'];
      if (otherPresence is Map) {
        final flag = otherPresence['online'] ?? otherPresence['is_online'];
        if (flag is bool) return flag;
      }

      final isBuyer = _currentUserId != null &&
          conv != null &&
          conv.buyerId == _currentUserId;
      final roleKey = isBuyer ? 'seller_online' : 'buyer_online';
      final roleFlag = presence[roleKey];
      if (roleFlag is bool) return roleFlag;

      final flag = presence['online'] ?? presence['is_online'];
      if (flag is bool) return flag;
    }

    return conv?.otherUserIsOnline ?? false;
  }

  /// Pesan offer terakhir yang masih pending/accepted (untuk product card).
  MessageModel? get activeOffer {
    for (final message in _messages.reversed) {
      final status = message.offerData?.status;
      if (message.messageType == MessageType.offer &&
          (status == OfferStatus.pending || status == OfferStatus.accepted)) {
        return message;
      }
    }
    return null;
  }

  /// Apakah pengguna saat ini boleh mengirim tawaran.
  ///
  /// Mengikuti aturan website (`chat/show.blade.php`): hanya pembeli, produk
  /// masih `dijual`, dan belum ada order yang `disepakati`. Server menolak
  /// permintaan di luar kondisi ini, jadi tombolnya disembunyikan agar tidak
  /// berakhir dengan error 403/409.
  bool get canOffer => offerBlockedReason == null;

  /// Alasan tawaran tidak boleh dikirim, atau `null` bila diizinkan.
  String? get offerBlockedReason {
    final conv = _conversation;
    final me = _currentUserId;
    if (conv == null || me == null || me.isEmpty) {
      return 'Muat ulang percakapan sebelum menawar.';
    }
    if (conv.buyerId != me) {
      return 'Hanya pembeli yang bisa mengirim tawaran.';
    }
    if (conv.product.id.isEmpty ||
        conv.product.status.toLowerCase() != 'dijual') {
      return 'Produk ini sudah tidak dijual.';
    }
    if (_order?['status']?.toString() == 'disepakati') {
      return 'Tawaran sudah disepakati. Selesaikan transaksi terlebih dahulu.';
    }
    return null;
  }

  // ---------------------------------------------------------------------------
  // LIST
  // ---------------------------------------------------------------------------

  /// Muat daftar percakapan dengan filter API
  /// (`semua|membeli|menjual|belum`).
  Future<void> loadList({String filter = 'semua'}) async {
    _filter = filter;
    _listStatus = ChatListStatus.loading;
    _listError = null;
    _notify();

    try {
      final result = await _repository.fetchConversations(filter: filter);
      _conversations = result.items;
      _unreadTotal = result.unreadTotal;
      _listStatus = ChatListStatus.ready;
    } catch (e) {
      _listStatus = ChatListStatus.error;
      _listError = _messageOf(e);
    }
    _notify();
  }

  /// Kosongkan daftar (mis. saat logout).
  void resetList() {
    _conversations = const [];
    _listStatus = ChatListStatus.ready;
    _listError = null;
    _unreadTotal = 0;
    _notify();
  }

  /// Muat ulang daftar dengan filter terakhir (dipakai pull-to-refresh).
  Future<void> refreshList() async {
    try {
      final result = await _repository.fetchConversations(filter: _filter);
      _conversations = result.items;
      _unreadTotal = result.unreadTotal;
      _listStatus = ChatListStatus.ready;
      _listError = null;
    } catch (_) {
      // Biarkan data lama tetap tampil; error ditangani pada load berikutnya.
    }
    _notify();
  }

  /// Ubah filter lalu muat ulang daftar.
  Future<void> setFilter(String filter) {
    if (filter == _filter && _listStatus == ChatListStatus.ready) {
      return refreshList();
    }
    return loadList(filter: filter);
  }

  // ---------------------------------------------------------------------------
  // ROOM
  // ---------------------------------------------------------------------------

  /// Buka room: ambil detail, urutkan pesan, lalu tandai sudah dibaca.
  Future<void> openConversation(String id, {String? currentUserId}) async {
    if (currentUserId != null && currentUserId.isNotEmpty) {
      _currentUserId = currentUserId;
    }

    _roomLoading = true;
    _roomError = null;
    _notify();

    try {
      final detail = await _repository.fetchConversation(id);
      _applyDetail(detail);
      _roomLoading = false;
      _notify();
      await _markRead(id);
    } catch (e) {
      _roomLoading = false;
      _roomError = _messageOf(e);
      _notify();
    }
  }

  /// Muat ulang detail room (setelah aksi offer/terjual).
  Future<void> reloadRoom() async {
    final id = _conversation?.id;
    if (id == null || id.isEmpty) return;
    await _reload(id);
  }

  /// Mulai polling tiap [pollInterval].
  void startPolling() {
    _pollTimer?.cancel();
    _pollTimer = Timer.periodic(pollInterval, (_) => poll());
  }

  /// Hentikan polling.
  void stopPolling() {
    _pollTimer?.cancel();
    _pollTimer = null;
  }

  /// Ambil pesan baru sejak [after] (default: pesan terakhir yang dimiliki).
  Future<void> poll({String? after}) async {
    final id = _conversation?.id;
    if (id == null || id.isEmpty || _polling || _disposed) return;

    _polling = true;
    try {
      final result = await _repository.fetchMessages(
        id,
        after: after ?? _lastMessageId,
      );
      if (_disposed) return;

      var changed = _mergeMessages(result.messages);
      changed = _mergeOfferUpdates(result.offers) || changed;

      if (result.unreadTotal > 0) _unreadTotal = result.unreadTotal;
      if (result.receipts.isNotEmpty) _receipts = result.receipts;
      if (result.presence != null) _presence = result.presence;

      if (changed) _notify();
    } catch (_) {
      // Polling gagal (offline/timeout) diabaikan; coba lagi pada tick berikut.
    } finally {
      _polling = false;
    }
  }

  /// Kirim pesan teks.
  Future<bool> sendText(String body) async {
    final id = _conversation?.id;
    final text = body.trim();
    if (id == null || id.isEmpty || text.isEmpty) return false;
    return _send(() => _repository.sendMessage(
          id,
          type: 'text',
          body: text,
          clientId: _clientId(),
        ));
  }

  /// Kirim satu atau beberapa gambar, dengan teks kolom input sebagai
  /// caption (opsional).
  ///
  /// Server menyimpan gambar sebagai pesan bertipe `text` dengan `images[]`;
  /// `MessageResource` mengembalikan `image_urls` sehingga mobile
  /// menampilkannya sebagai bubble gambar.
  Future<bool> sendImages(List<String> paths, {String? caption}) async {
    final id = _conversation?.id;
    if (id == null || id.isEmpty || paths.isEmpty) return false;

    final text = caption?.trim() ?? '';
    return _send(() => _repository.sendMessage(
          id,
          type: 'text',
          body: text.isEmpty ? null : text,
          imagePaths: paths,
          clientId: _clientId(),
        ));
  }

  /// Kirim penawaran harga.
  Future<bool> sendOffer(int amount) async {
    final id = _conversation?.id;
    if (id == null || id.isEmpty || amount <= 0) return false;
    return _send(() => _repository.sendMessage(
          id,
          type: 'offer',
          offerAmount: amount,
          clientId: _clientId(),
        ));
  }

  /// Penjual menerima tawaran.
  Future<bool> acceptOffer(String messageId) {
    final id = _conversation?.id;
    if (id == null || id.isEmpty) return Future.value(false);
    return _runAction(() => _repository.acceptOffer(id, messageId));
  }

  /// Penjual menolak tawaran.
  Future<bool> rejectOffer(String messageId) {
    final id = _conversation?.id;
    if (id == null || id.isEmpty) return Future.value(false);
    return _runAction(() => _repository.rejectOffer(id, messageId));
  }

  /// Pembeli membatalkan tawaran.
  Future<bool> cancelOffer(String messageId) {
    final id = _conversation?.id;
    if (id == null || id.isEmpty) return Future.value(false);
    return _runAction(() => _repository.cancelOffer(id, messageId));
  }

  /// Pembeli mengubah nominal tawaran.
  Future<bool> updateOffer(String messageId, int amount) {
    final id = _conversation?.id;
    if (id == null || id.isEmpty || amount <= 0) return Future.value(false);
    return _runAction(() => _repository.updateOffer(id, messageId, amount));
  }

  /// Tandai produk terjual (hanya bila server mengizinkan).
  Future<bool> markSold({String completionType = 'stock_out'}) {
    final id = _conversation?.id;
    if (id == null || id.isEmpty || !_canMarkSold) return Future.value(false);
    return _runAction(
      () => _repository.markSold(id, completionType: completionType),
    );
  }

  /// Hapus pesan (opsional, bila server mengizinkan).
  Future<bool> deleteMessage(String messageId) {
    return _runAction(() async {
      await _repository.deleteMessage(messageId);
      _messages =
          _messages.where((message) => message.id != messageId).toList();
      _updateLastMessageId();
    });
  }

  // ---------------------------------------------------------------------------
  // INTERNAL
  // ---------------------------------------------------------------------------

  void _applyDetail(ChatDetailData detail) {
    _conversation = detail.conversation;
    _messages = [...detail.messages]..sort(_compareMessages);
    _order = detail.order;
    _canMarkSold = detail.canMarkSold;
    _receipts = detail.receipts;
    _presence = detail.presence;
    _updateLastMessageId();
  }

  Future<void> _reload(String id) async {
    try {
      final detail = await _repository.fetchConversation(id);
      _applyDetail(detail);
      _notify();
    } catch (_) {
      // Data lama dipertahankan; error aksi sudah dilaporkan pemanggil.
    }
  }

  Future<void> _markRead(String id) async {
    try {
      final result = await _repository.markRead(id);
      _receipts = result.receipts;
      _unreadTotal = result.unreadTotal;
      final conv = _conversation;
      if (conv != null) {
        _conversation = conv.copyWith(unreadCount: 0);
      }
      _notify();
    } catch (_) {
      // Gagal menandai baca tidak boleh mengganggu tampilan room.
    }
  }

  Future<bool> _send(Future<MessageModel> Function() action) async {
    if (_isSending || _disposed) return false;

    _isSending = true;
    _roomError = null;
    _notify();

    try {
      final message = await action();
      _appendMessage(message);
      _isSending = false;
      _notify();
      return true;
    } catch (e) {
      _isSending = false;
      _roomError = _messageOf(e);
      _notify();
      return false;
    }
  }

  Future<bool> _runAction(Future<void> Function() action) async {
    final id = _conversation?.id;
    if (id == null || id.isEmpty || _isSending || _disposed) return false;

    _isSending = true;
    _roomError = null;
    _notify();

    try {
      await action();
      await _reload(id);
      _isSending = false;
      _notify();
      return true;
    } catch (e) {
      _isSending = false;
      _roomError = _messageOf(e);
      _notify();
      return false;
    }
  }

  void _appendMessage(MessageModel message) {
    if (message.id.isEmpty) return;
    if (_messages.any((existing) => existing.id == message.id)) return;

    _messages = [..._messages, message]..sort(_compareMessages);
    _updateLastMessageId();

    final conv = _conversation;
    if (conv != null) {
      _conversation = conv.copyWith(
        lastMessage: _previewOf(message),
        lastMessageTime: message.timestamp,
        lastMessageSenderId: message.senderId,
      );
    }
  }

  /// Gabungkan pesan masuk; `true` bila ada perubahan.
  bool _mergeMessages(List<MessageModel> incoming) {
    if (incoming.isEmpty) return false;

    final byId = <String, MessageModel>{
      for (final message in _messages)
        if (message.id.isNotEmpty) message.id: message,
    };

    var changed = false;
    for (final message in incoming) {
      if (message.id.isEmpty) continue;
      byId[message.id] = message;
      changed = true;
    }

    if (!changed) return false;

    _messages = byId.values.toList()..sort(_compareMessages);
    _updateLastMessageId();
    return true;
  }

  void _updateLastMessageId() {
    if (_messages.isEmpty) {
      _lastMessageId = null;
      return;
    }

    // `after` pada polling memakai ID terbesar (bukan urutan timestamp),
    // supaya pesan yang datang terlambat tetap ikut terambil.
    int? max;
    String? maxId;
    for (final message in _messages) {
      if (message.id.isEmpty) continue;
      final parsed = int.tryParse(message.id);
      if (parsed == null) continue;
      if (max == null || parsed > max) {
        max = parsed;
        maxId = message.id;
      }
    }

    _lastMessageId = maxId ?? _messages.last.id;
  }

  /// Perbarui status offer pada pesan yang sudah ada (tanpa menambah pesan
  /// baru), karena endpoint polling mengirim `offers[]` terpisah.
  bool _mergeOfferUpdates(List<MessageModel> offers) {
    if (offers.isEmpty || _messages.isEmpty) return false;

    final byId = <String, MessageModel>{
      for (final message in _messages)
        if (message.id.isNotEmpty) message.id: message,
    };

    var changed = false;
    for (final offer in offers) {
      if (offer.id.isEmpty) continue;
      final existing = byId[offer.id];
      if (existing == null) continue;

      final incoming = offer.offerData;
      if (incoming == null) continue;
      if (existing.offerData?.status == incoming.status &&
          existing.offerData?.offeredPrice == incoming.offeredPrice) {
        continue;
      }

      // Pertahankan sender/timestamp asli; hanya status offer yang berubah.
      byId[offer.id] = existing.copyWith(offerData: incoming);
      changed = true;
    }

    if (!changed) return false;

    _messages = byId.values.toList()..sort(_compareMessages);
    return true;
  }

  int _compareMessages(MessageModel a, MessageModel b) {
    final byTime = a.timestamp.compareTo(b.timestamp);
    if (byTime != 0) return byTime;
    final aId = int.tryParse(a.id);
    final bId = int.tryParse(b.id);
    if (aId != null && bId != null) return aId.compareTo(bId);
    return a.id.compareTo(b.id);
  }

  String? _previewOf(MessageModel message) {
    if (message.message != null && message.message!.trim().isNotEmpty) {
      return message.message!.trim();
    }
    switch (message.messageType) {
      case MessageType.offer:
        return 'Menawar ${message.offerData?.priceLabel ?? ''}'.trim();
      case MessageType.image:
        return '[Gambar]';
      case MessageType.system:
        return 'Pesan sistem';
      case MessageType.text:
        return null;
    }
  }

  /// `client_id` unik 8–64 karakter `[A-Za-z0-9_-]` untuk idempotensi.
  String _clientId() {
    final stamp = DateTime.now().microsecondsSinceEpoch;
    final salt = _random.nextInt(1 << 32);
    return '$stamp-$salt';
  }

  String _messageOf(Object error) {
    return error is ApiException ? error.displayMessage : error.toString();
  }

  void _notify() {
    if (_disposed) return;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    stopPolling();
    super.dispose();
  }
}
