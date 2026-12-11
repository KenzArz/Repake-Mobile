/// Status penawaran harga dalam chat.
enum OfferStatus {
  pending, // Menunggu respon penjual
  accepted, // Penjual menerima tawaran
  rejected, // Penjual menolak tawaran
  cancelled; // Pembeli membatalkan tawaran
}

/// Membaca status offer dari payload API (`pending|accepted|rejected|cancelled`).
OfferStatus offerStatusFromString(String? raw) {
  switch ((raw ?? '').toLowerCase()) {
    case 'accepted':
      return OfferStatus.accepted;
    case 'rejected':
      return OfferStatus.rejected;
    case 'cancelled':
    case 'canceled':
      return OfferStatus.cancelled;
    case 'pending':
    default:
      return OfferStatus.pending;
  }
}

/// Data penawaran harga yang dikirim pembeli ke penjual.
class OfferModel {
  const OfferModel({
    required this.offeredPrice,
    this.status = OfferStatus.pending,
  });

  /// Harga yang ditawarkan pembeli (dalam Rupiah).
  final int offeredPrice;

  /// Status tawaran: pending, accepted, rejected, cancelled.
  final OfferStatus status;

  /// Format harga ke "Rp 600.000".
  String get priceLabel {
    final digits = offeredPrice.toString().replaceAllMapped(
          RegExp(r'\B(?=(\d{3})+(?!\d))'),
          (_) => '.',
        );
    return 'Rp $digits';
  }

  /// Label status untuk UI.
  String get statusLabel {
    switch (status) {
      case OfferStatus.pending:
        return 'Ditawar';
      case OfferStatus.accepted:
        return 'Disetujui';
      case OfferStatus.rejected:
        return 'Ditolak';
      case OfferStatus.cancelled:
        return 'Dibatalkan';
    }
  }

  /// `true` bila tawaran masih bisa diubah/dibatalkan/direspons.
  bool get isPending => status == OfferStatus.pending;

  factory OfferModel.fromJson(Map<String, dynamic> json) {
    return OfferModel(
      offeredPrice: _toInt(json['offer_amount'] ?? json['harga']),
      status: offerStatusFromString(
        (json['offer_status'] ?? json['status'])?.toString(),
      ),
    );
  }

  OfferModel copyWith({int? offeredPrice, OfferStatus? status}) {
    return OfferModel(
      offeredPrice: offeredPrice ?? this.offeredPrice,
      status: status ?? this.status,
    );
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
}
