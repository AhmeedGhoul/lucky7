/// One page of a list. The backend has two shapes:
/// - cursor: `{items, nextCursor}`              (`?limit=&cursor=`)
/// - page:   `{items, page, pageSize, total}`   (`?page=&pageSize=`)
/// Both become a [PageResult] whose [next] is what to pass to fetch the next page (or null).
class PageResult<T> {
  const PageResult({required this.items, required this.next, this.total});

  final List<T> items;
  final Object? next;

  /// Total number of items (page-shaped endpoints only).
  final int? total;

  static PageResult<T> fromJson<T>(
    Map<String, dynamic> json,
    T Function(Map<String, dynamic>) item,
  ) {
    final items = (json['items'] as List<dynamic>)
        .map((e) => item(e as Map<String, dynamic>))
        .toList();
    if (json.containsKey('nextCursor')) {
      return PageResult(items: items, next: json['nextCursor'] as String?);
    }
    final page = json['page'] as int;
    final pageSize = json['pageSize'] as int;
    final total = json['total'] as int;
    return PageResult(
      items: items,
      next: page * pageSize < total ? page + 1 : null,
      total: total,
    );
  }
}
