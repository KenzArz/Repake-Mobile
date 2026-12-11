import '../core/api_client.dart';
import '../core/paginated.dart';
import '../models/OrderModel.dart';

/// Hasil `GET /api/v1/orders` (daftar pesanan + meta).
class OrderListing {
  const OrderListing({
    required this.items,
    required this.meta,
    this.view = 'aktif',
    this.activeBuyingCount = 0,
    this.activeSellingCount = 0,
  });

  final List<OrderModel> items;
  final Meta meta;

  /// View yang di-echo server (`aktif` | `riwayat`).
  final String view;

  /// Jumlah pesanan aktif sebagai pembeli (badge tab Pembelian).
  final int activeBuyingCount;

  /// Jumlah pesanan aktif sebagai penjual (badge tab Penjualan).
  final int activeSellingCount;

  factory OrderListing.fromResult(ApiResult result) {
    final items = result.dataList
        .whereType<Map<String, dynamic>>()
        .map(OrderModel.fromJson)
        .toList();

    final rawMeta = result.meta;
    final meta = rawMeta != null && rawMeta.containsKey('current_page')
        ? Meta.fromJson(rawMeta)
        : Meta.singlePage(items.length);

    return OrderListing(
      items: items,
      meta: meta,
      view: (rawMeta?['view'] as String?) ?? 'aktif',
      activeBuyingCount: _toInt(rawMeta?['active_buying_count']),
      activeSellingCount: _toInt(rawMeta?['active_selling_count']),
    );
  }

  static int _toInt(dynamic value) {
    if (value is num) return value.toInt();
    if (value is String) return int.tryParse(value) ?? 0;
    return 0;
  }
}

/// Repository pesanan (`/api/v1/orders`).
class OrderRepository {
  OrderRepository({ApiClient? client}) : _client = client ?? ApiClient.shared;

  final ApiClient _client;

  /// `GET /api/v1/orders?role=...&view=...&status=...&page=...`.
  ///
  /// [role]: `pembelian` | `penjualan`.
  /// [view]: `aktif` | `riwayat`.
  /// [status]: `semua` | `selesai` | `batal`.
  Future<OrderListing> fetchOrders({
    String role = 'pembelian',
    String view = 'aktif',
    String status = 'semua',
    int page = 1,
  }) async {
    final result = await _client.get(
      '/api/v1/orders',
      query: {
        'role': role,
        'view': view,
        'status': status,
        'page': '$page',
      },
    );
    return OrderListing.fromResult(result);
  }

  /// `PATCH /api/v1/orders/{id}/status`.
  ///
  /// - Pembeli menyelesaikan: `status=selesai` tanpa `completionType`.
  /// - Penjual menyelesaikan: `status=selesai` + `completionType` wajib.
  /// - Batal: `status=batal` + `cancelReason` opsional.
  Future<OrderModel?> updateStatus(
    String id, {
    required String status,
    String? completionType,
    String? cancelReason,
  }) async {
    final reason = cancelReason?.trim();
    final result = await _client.patch(
      '/api/v1/orders/$id/status',
      body: {
        'status': status,
        if (completionType != null && completionType.isNotEmpty)
          'completion_type': completionType,
        if (reason != null && reason.isNotEmpty) 'cancel_reason': reason,
      },
    );

    final data = result.dataMap;
    final rawOrder = data['order'];
    if (rawOrder is Map<String, dynamic>) {
      return OrderModel.fromJson(rawOrder);
    }
    if (data.isNotEmpty) {
      return OrderModel.fromJson(data);
    }
    return null;
  }
}
