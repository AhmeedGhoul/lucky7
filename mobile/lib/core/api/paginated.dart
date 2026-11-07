import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'error_mapper.dart';
import 'page.dart';

/// Fetches one page. [next] is null for the first page, otherwise the previous page's `next`
/// (a cursor string or a page number, depending on the endpoint).
typedef PageFetcher<T> = Future<PageResult<T>> Function(Ref ref, Object? next);

class PaginatedState<T> {
  const PaginatedState({
    this.items = const [],
    this.next,
    this.hasMore = true,
    this.loadingFirst = true,
    this.loadingMore = false,
    this.error,
    this.loadMoreError,
    this.total,
  });

  final List<T> items;

  /// Total count from the backend, when the endpoint sends it.
  final int? total;
  final Object? next;
  final bool hasMore;
  final bool loadingFirst;
  final bool loadingMore;

  /// First page failed (full-screen error state).
  final Object? error;

  /// A later page failed (inline retry at the bottom; the loaded items stay).
  final Object? loadMoreError;

  bool get isEmpty => !loadingFirst && error == null && items.isEmpty;

  PaginatedState<T> copyWith({
    List<T>? items,
    Object? next,
    bool? hasMore,
    bool? loadingFirst,
    bool? loadingMore,
    Object? error,
    Object? loadMoreError,
    bool clearErrors = false,
  }) => PaginatedState(
    items: items ?? this.items,
    next: next ?? this.next,
    hasMore: hasMore ?? this.hasMore,
    loadingFirst: loadingFirst ?? this.loadingFirst,
    loadingMore: loadingMore ?? this.loadingMore,
    error: clearErrors ? null : (error ?? this.error),
    loadMoreError: clearErrors ? null : (loadMoreError ?? this.loadMoreError),
    total: total,
  );
}

/// Reusable list controller: first load, pull-to-refresh, infinite scroll, errors.
///
///   `final peopleList = paginatedProvider<Person>((ref, next) => ref.read(peopleApi).list(page: next));`
class PaginatedController<T> extends Notifier<PaginatedState<T>> {
  PaginatedController(this._fetch);
  final PageFetcher<T> _fetch;
  int _generation = 0; // ignores answers from a load that a refresh replaced

  @override
  PaginatedState<T> build() {
    Future.microtask(refresh);
    return PaginatedState<T>();
  }

  Future<void> refresh() async {
    final gen = ++_generation;
    if (state.items.isEmpty) state = PaginatedState<T>();
    try {
      final page = await _fetch(ref, null);
      if (gen != _generation) return;
      state = PaginatedState<T>(
        items: page.items,
        next: page.next,
        hasMore: page.next != null,
        loadingFirst: false,
        total: page.total,
      );
    } catch (e) {
      if (gen != _generation) return;
      state = state.items.isEmpty
          ? PaginatedState<T>(
              loadingFirst: false,
              error: mapError(e),
              hasMore: false,
            )
          : state.copyWith(loadingFirst: false, loadMoreError: mapError(e));
    }
  }

  Future<void> loadMore() async {
    if (state.loadingFirst ||
        state.loadingMore ||
        !state.hasMore ||
        state.error != null) {
      return;
    }
    final gen = _generation;
    state = state.copyWith(loadingMore: true, clearErrors: true);
    try {
      final page = await _fetch(ref, state.next);
      if (gen != _generation) return;
      state = PaginatedState<T>(
        items: [...state.items, ...page.items],
        next: page.next,
        hasMore: page.next != null,
        loadingFirst: false,
        total: page.total,
      );
    } catch (e) {
      if (gen != _generation) return;
      state = state.copyWith(loadingMore: false, loadMoreError: mapError(e));
    }
  }
}

NotifierProvider<PaginatedController<T>, PaginatedState<T>>
paginatedProvider<T>(PageFetcher<T> fetch) =>
    NotifierProvider.autoDispose<PaginatedController<T>, PaginatedState<T>>(
      () => PaginatedController<T>(fetch),
    );
