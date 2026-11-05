import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api/paginated.dart';
import '../l10n/l10n.dart';
import '../theme/tokens/dimens.dart';
import 'app_button.dart';
import 'states.dart';

/// A list with the 4 states (skeleton, data, empty, error), pull-to-refresh and infinite scroll.
class PaginatedListView<T> extends ConsumerStatefulWidget {
  const PaginatedListView({
    super.key,
    required this.provider,
    required this.itemBuilder,
    this.empty,
    this.separator = true,
    this.padding,
  });

  final NotifierProvider<PaginatedController<T>, PaginatedState<T>> provider;
  final Widget Function(BuildContext context, T item) itemBuilder;
  final Widget? empty;
  final bool separator;

  /// Extra space around the list, e.g. at the bottom so a FAB never covers the last row.
  final EdgeInsetsGeometry? padding;

  @override
  ConsumerState<PaginatedListView<T>> createState() =>
      _PaginatedListViewState<T>();
}

class _PaginatedListViewState<T> extends ConsumerState<PaginatedListView<T>> {
  bool _onScroll(ScrollNotification n) {
    if (n.metrics.extentAfter < 400) {
      ref.read(widget.provider.notifier).loadMore();
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(widget.provider);
    final controller = ref.read(widget.provider.notifier);

    final Widget body;
    if (state.loadingFirst && state.items.isEmpty) {
      body = const SkeletonList();
    } else if (state.error != null) {
      body = ErrorState(error: state.error!, onRetry: controller.refresh);
    } else if (state.isEmpty) {
      body = widget.empty ?? const EmptyState();
    } else {
      final footer =
          state.loadingMore || state.loadMoreError != null || state.hasMore;
      body = NotificationListener<ScrollNotification>(
        onNotification: _onScroll,
        child: ListView.separated(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: widget.padding,
          itemCount: state.items.length + (footer ? 1 : 0),
          separatorBuilder: (_, _) => widget.separator
              ? const Divider(height: 1)
              : const SizedBox.shrink(),
          itemBuilder: (context, i) {
            if (i < state.items.length) {
              return widget.itemBuilder(context, state.items[i]);
            }
            if (state.loadMoreError != null) {
              return Padding(
                padding: const EdgeInsets.all(Space.md),
                child: AppButton.secondary(
                  label: context.l10n.retry,
                  onPressed: controller.loadMore,
                ),
              );
            }
            return const Padding(
              padding: EdgeInsets.all(Space.md),
              child: Center(child: CircularProgressIndicator()),
            );
          },
        ),
      );
    }
    return RefreshIndicator(onRefresh: controller.refresh, child: body);
  }
}
