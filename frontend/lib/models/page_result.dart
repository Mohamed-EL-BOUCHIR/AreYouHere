class PageResult<T> {
  final List<T> items;
  final int total;
  final int page;
  final int size;
  final int pages;

  const PageResult({
    required this.items,
    required this.total,
    required this.page,
    required this.size,
    required this.pages,
  });

  bool get hasNext => page < pages;

  factory PageResult.fromJson(
    dynamic json,
    T Function(Map<String, dynamic>) itemParser,
  ) {
    final map = json as Map<String, dynamic>;
    final rawItems = (map['items'] as List<dynamic>? ?? const []);
    return PageResult<T>(
      items: rawItems
          .map((item) => itemParser(item as Map<String, dynamic>))
          .toList(),
      total: (map['total'] as num? ?? 0).toInt(),
      page: (map['page'] as num? ?? 1).toInt(),
      size: (map['size'] as num? ?? 20).toInt(),
      pages: (map['pages'] as num? ?? 0).toInt(),
    );
  }
}
