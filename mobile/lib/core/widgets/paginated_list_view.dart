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
    this.header,
    this.sliverBuilder,
  });

  final NotifierProvider<PaginatedController<T>, PaginatedState<T>> provider;
  final Widget Function(BuildContext context, T item) itemBuilder;
  final Widget? empty;
  final bool separator;

  /// Extra space around the list, e.g. at the bottom so a FAB never covers the last row.
  final EdgeInsetsGeometry? padding;

  /// Scrolls with the list, above the first row (also shown above the empty/error states).
  final Widget? header;

  /// Builds the loaded items as slivers instead of plain rows (e.g. day groups with
  /// sticky headers). [itemBuilder] is then unused for data.
  final List<Widget> Function(BuildContext context, List<T> items)?
  sliverBuilder;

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

    final header = widget.header;
    // Header above a full-height state; the state scrolls itself when space is short.
    Widget withHeader(Widget child) => header == null
        ? child
        : CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              SliverPadding(
                padding: widget.padding ?? EdgeInsets.zero,
                sliver: SliverToBoxAdapter(child: header),
              ),
              SliverFillRemaining(child: child),
            ],
          );

    final Widget body;
    if (state.loadingFirst && state.items.isEmpty) {
      body = withHeader(const SkeletonList());
    } else if (state.error != null) {
      body = withHeader(
        ErrorState(error: state.error!, onRetry: controller.refresh),
      );
    } else if (state.isEmpty) {
      body = withHeader(widget.empty ?? const EmptyState());
    } else {
      final offset = header == null ? 0 : 1;
      final footer =
          state.loadingMore || state.loadMoreError != null || state.hasMore;
      final footerWidget = !footer
          ? null
          : state.loadMoreError != null
          ? Padding(
              padding: const EdgeInsets.all(Space.md),
              child: AppButton.secondary(
                label: context.l10n.retry,
                onPressed: controller.loadMore,
              ),
            )
          : const Padding(
              padding: EdgeInsets.all(Space.md),
              child: Center(child: CircularProgressIndicator()),
            );
      final slivers = widget.sliverBuilder;
      body = NotificationListener<ScrollNotification>(
        onNotification: _onScroll,
        child: slivers != null
            ? CustomScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                slivers: [
                  SliverPadding(
                    padding: widget.padding ?? EdgeInsets.zero,
                    sliver: SliverMainAxisGroup(
                      slivers: [
                        if (header != null) SliverToBoxAdapter(child: header),
                        ...slivers(context, state.items),
                        if (footerWidget != null)
                          SliverToBoxAdapter(child: footerWidget),
                      ],
                    ),
                  ),
                ],
              )
            : ListView.separated(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: widget.padding,
                itemCount: offset + state.items.length + (footer ? 1 : 0),
                separatorBuilder: (_, i) => widget.separator && i >= offset
                    ? const Divider(height: 1)
                    : const SizedBox.shrink(),
                itemBuilder: (context, index) {
                  if (index < offset) return header!;
                  final i = index - offset;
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
