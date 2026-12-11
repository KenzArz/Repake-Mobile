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
    int asInt(String key, int fallback) {
      final value = json[key];
      if (value is num) return value.toInt();
      if (value is String) return int.tryParse(value) ?? fallback;
      return fallback;
    }

    final currentPage = asInt('current_page', 1);
    final perPage = asInt('per_page', 20);
    final total = asInt('total', 0);
    final lastPage = asInt(
      'last_page',
      total == 0 ? 1 : ((total + perPage - 1) ~/ perPage),
    );

    return Meta(
      currentPage: currentPage < 1 ? 1 : currentPage,
      perPage: perPage < 1 ? 20 : perPage,
      total: total < 0 ? 0 : total,
      lastPage: lastPage < 1 ? 1 : lastPage,
    );
  }

  /// Meta sintetis untuk endpoint tanpa paginasi.
  factory Meta.singlePage(int total) => Meta(
        currentPage: 1,
        perPage: total < 1 ? 20 : total,
        total: total,
        lastPage: 1,
      );

  bool get hasMore => currentPage < lastPage;
}
