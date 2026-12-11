import '../core/api_config.dart';

/// Ringkasan pengguna (pembeli/penjual) pada sebuah pesanan.
class OrderParticipant {
  const OrderParticipant({
    required this.id,
    required this.name,
    this.avatarUrl,
  });

  final String id;
  final String name;
  final String? avatarUrl;

  factory OrderParticipant.fromJson(Map<String, dynamic> json) {
    final rawAvatar = json['avatar_url'];
    return OrderParticipant(
      id: json['id']?.toString() ?? '',
      name: (json['name'] as String?) ?? '',
      avatarUrl: rawAvatar is String && rawAvatar.isNotEmpty
          ? ApiConfig.resolveUrl(rawAvatar)
          : null,
    );
  }

  static const empty = OrderParticipant(id: '', name: '');
}

/// Ringkasan produk yang diperjualbelikan dalam pesanan.
class OrderProductSummary {
  const OrderProductSummary({
    required this.id,
    required this.title,
    required this.slug,
    required this.price,
    required this.status,
    this.coverImageUrl,
  });

  final String id;
  final String title;
  final String slug;
  final int price;
  final String status;
  final String? coverImageUrl;

  factory OrderProductSummary.fromJson(Map<String, dynamic> json) {
    final cover = json['cover_image_url'];
    return OrderProductSummary(
      id: json['id']?.toString() ?? '',
      title: (json['judul'] as String?) ?? '',
      slug: (json['slug'] as String?) ?? '',
      price: OrderModel._toInt(json['harga']),
      status: (json['status'] as String?) ?? '',
      coverImageUrl: cover is String && cover.isNotEmpty
          ? ApiConfig.resolveUrl(cover)
          : null,
    );
  }
}

/// Satu pesanan (`OrderResource`) dari `GET /api/v1/orders`.
class OrderModel {
  const OrderModel({
    required this.id,
    required this.status,
    required this.statusLabel,
    required this.hargaFinal,
    required this.hargaFinalFormatted,
    required this.buyer,
    required this.seller,
    required this.product,
    required this.createdAt,
    this.conversationId,
    this.completionType,
    this.completedBy,
    this.cancelledBy,
    this.cancelReason,
    this.hasReviewed = false,
    this.completedAt,
  });

  final String id;
  final String? conversationId;

  /// `disepakati` | `selesai` | `batal`.
  final String status;
  final String statusLabel;

  /// `stock_out` | `stock_available` (diisi penjual saat menyelesaikan).
  final String? completionType;
  final String? completedBy;
  final String? cancelledBy;
  final String? cancelReason;
  final int hargaFinal;
  final String hargaFinalFormatted;
  final bool hasReviewed;
  final OrderParticipant buyer;
  final OrderParticipant seller;
  final OrderProductSummary product;
  final DateTime? completedAt;
  final DateTime createdAt;

  bool get isAgreed => status == 'disepakati';
  bool get isCompleted => status == 'selesai';
  bool get isCancelled => status == 'batal';

  /// Penjual sudah menandai stok barang habis.
  bool get isStockOut => completionType == 'stock_out';

  /// Label jenis penyelesaian untuk ditampilkan (null bila belum ada).
  String? get completionLabel {
    switch (completionType) {
      case 'stock_out':
        return 'Stok habis';
      case 'stock_available':
        return 'Stok tersedia';
      default:
        return null;
    }
  }

  /// `true` bila [userId] adalah pembeli pesanan ini.
  bool isBuyer(String? userId) =>
      userId != null && userId.isNotEmpty && buyer.id == userId;

  /// `true` bila [userId] adalah penjual pesanan ini.
  bool isSeller(String? userId) =>
      userId != null && userId.isNotEmpty && seller.id == userId;

  /// Nama lawan transaksi untuk [userId] (fallback ke penjual).
  String counterpartName(String? userId) =>
      isBuyer(userId) ? seller.name : buyer.name;

  /// Label peran lawan transaksi untuk [userId].
  String counterpartLabel(String? userId) =>
      isBuyer(userId) ? 'Penjual' : 'Pembeli';

  /// `12 Des 2026`.
  String get createdAtLabel {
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
    final day = createdAt.day;
    final monthIndex = createdAt.month >= 1 && createdAt.month <= 12
        ? createdAt.month - 1
        : 0;
    final month = months[monthIndex];
    return '$day $month ${createdAt.year}';
  }

  factory OrderModel.fromJson(Map<String, dynamic> json) {
    final rawBuyer = json['buyer'];
    final rawSeller = json['seller'];
    final rawProduct = json['product'];

    final buyer = rawBuyer is Map<String, dynamic>
        ? OrderParticipant.fromJson(rawBuyer)
        : OrderParticipant.empty;
    final seller = rawSeller is Map<String, dynamic>
        ? OrderParticipant.fromJson(rawSeller)
        : OrderParticipant.empty;
    final product = rawProduct is Map<String, dynamic>
        ? OrderProductSummary.fromJson(rawProduct)
        : const OrderProductSummary(
            id: '',
            title: '',
            slug: '',
            price: 0,
            status: '',
          );

    final hargaFinal = _toInt(json['harga_final']);
    final rawFormatted = json['harga_final_formatted'];
    final status = (json['status'] as String?) ?? '';

    return OrderModel(
      id: json['id']?.toString() ?? '',
      conversationId: json['conversation_id']?.toString(),
      status: status,
      statusLabel: (json['status_label'] as String?) ?? _statusLabel(status),
      completionType: json['completion_type'] as String?,
      completedBy: json['completed_by']?.toString(),
      cancelledBy: json['cancelled_by']?.toString(),
      cancelReason: json['cancel_reason'] as String?,
      hargaFinal: hargaFinal,
      hargaFinalFormatted: rawFormatted is String && rawFormatted.isNotEmpty
          ? rawFormatted
          : _formatRupiah(hargaFinal),
      hasReviewed: json['has_reviewed'] == true,
      buyer: buyer,
      seller: seller,
      product: product,
      completedAt: _toDate(json['completed_at']),
      createdAt: _toDate(json['created_at']) ?? DateTime.now(),
    );
  }

  static String _statusLabel(String status) {
    switch (status) {
      case 'disepakati':
        return 'Disepakati';
      case 'selesai':
        return 'Selesai';
      case 'batal':
        return 'Dibatalkan';
      default:
        return status.isEmpty ? 'Pesanan' : status;
    }
  }

  static String _formatRupiah(int value) {
    final digits = value.toString().replaceAllMapped(
          RegExp(r'\B(?=(\d{3})+(?!\d))'),
          (_) => '.',
        );
    return 'Rp $digits';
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

  static DateTime? _toDate(dynamic value) {
    if (value is String && value.isNotEmpty) {
      return DateTime.tryParse(value);
    }
    return null;
  }
}
