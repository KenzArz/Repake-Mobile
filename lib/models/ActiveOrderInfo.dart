/// Order aktif (menunggu COD) untuk produk ini, dari `active_order`.
class ActiveOrderInfo {
  const ActiveOrderInfo({
    required this.id,
    this.conversationId,
    this.status = 'disepakati',
    this.statusLabel = 'Menunggu COD',
    this.hargaFinal = 0,
  });

  final String id;
  final String? conversationId;
  final String status;
  final String statusLabel;
  final int hargaFinal;

  factory ActiveOrderInfo.fromJson(Map<String, dynamic> json) {
    int asInt(dynamic value) {
      if (value is num) return value.toInt();
      if (value is String) return int.tryParse(value) ?? 0;
      return 0;
    }

    final conversation = json['conversation_id'];
    return ActiveOrderInfo(
      id: json['id']?.toString() ?? '',
      conversationId: conversation?.toString(),
      status: (json['status'] as String?) ?? 'disepakati',
      statusLabel: (json['status_label'] as String?) ?? 'Menunggu COD',
      hargaFinal: asInt(json['harga_final']),
    );
  }
}
