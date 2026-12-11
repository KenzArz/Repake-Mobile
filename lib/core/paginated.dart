/// Pembungkus hasil listing (product dsb.) yang dipaginasi.
class Paginated<T> {
  const Paginated({
    required this.items,
    required this.meta,
  });

  final List<T> items;
  final Meta meta;

  List<Object?> get props => [items, meta];

  bool get hasMore => meta.currentPage < meta.lastPage;
}

class Meta {
  const Meta({
    required this.currentPage,
    required this.perPage,
    required this.total,
    required this.lastPage,
  });

  final int currentPage;
  final int perPage;
  final int total;
  final int lastPage;

  factory Meta.fromJson(Map<String, dynamic> json) {
    int asInt(String key) {
      final v = json[key];
      return v is num ? v.toInt() : (v is String ? int.tryParse(v) ?? 1 : 1);
    }

    return Meta(
      currentPage: asInt('current_page'),
      perPage: asInt('per_page'),
      total: asInt('total'),
      lastPage: asInt('last_page'),
    );
  }
}