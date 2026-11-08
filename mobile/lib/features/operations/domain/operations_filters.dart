import 'participant.dart';

/// The Operations list filters. The segment (OGX/ICX) is always set.
class OperationsFilters {
  const OperationsFilters({
    this.direction = ExchangeDirection.ogx,
    this.category,
    this.duration,
    this.status,
    this.needsReview = false,
    this.q = '',
  });

  final ExchangeDirection direction;
  final ExchangeCategory? category;
  final ExchangeDuration? duration;
  final PaymentStatus? status;

  /// Only participants that need a review.
  final bool needsReview;
  final String q;

  /// Filters of the sheet that are on (not the segment or the search).
  int get activeCount => [
    category,
    duration,
    status,
    needsReview ? true : null,
  ].where((v) => v != null).length;

  /// Query parameters for GET /exchange/participants. [withDirection] false for the counts.
  Map<String, Object> query({bool withDirection = true}) => {
    if (withDirection) 'direction': direction.apiValue,
    if (category != null) 'category': category!.apiValue,
    if (duration != null) 'duration': duration!.apiValue,
    if (status != null) 'paymentStatus': status!.apiValue,
    if (needsReview) 'needsReview': 'true',
    if (q.trim().isNotEmpty) 'search': q.trim(),
  };

  OperationsFilters copyWith({ExchangeDirection? direction, String? q}) =>
      OperationsFilters(
        direction: direction ?? this.direction,
        // A category belongs to one segment: drop it when the segment changes.
        category: direction == null || direction == this.direction
            ? category
            : null,
        duration: duration,
        status: status,
        needsReview: needsReview,
        q: q ?? this.q,
      );

  /// From the filters sheet: replaces the four sheet filters.
  OperationsFilters withSheet({
    ExchangeCategory? category,
    ExchangeDuration? duration,
    PaymentStatus? status,
    bool needsReview = false,
  }) => OperationsFilters(
    direction: direction,
    category: category,
    duration: duration,
    status: status,
    needsReview: needsReview,
    q: q,
  );
}
