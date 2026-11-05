import '../../../core/api/app_exception.dart';

/// A D3 "no book overdraft" refusal from the backend (TreasuryGuard), e.g.
/// `Insufficient balance in Petty Cash (book 10.000, requested 25.000)`.
class InsufficientBalance {
  const InsufficientBalance({
    required this.what,
    required this.book,
    required this.requested,
  });

  /// "balance in Petty Cash", "member-held LC funds for Amira", …
  final String what;
  final String book;
  final String requested;

  static final _re = RegExp(
    r'^Insufficient (.+?) \(book (-?[\d.]+), requested (-?[\d.]+)\)$',
  );

  static InsufficientBalance? from(Object error) {
    if (error is! AppException) return null;
    final messages = [?error.serverMessage, ...error.details];
    for (final m in messages) {
      final match = _re.firstMatch(m.trim());
      if (match != null) {
        return InsufficientBalance(
          what: match.group(1)!,
          book: match.group(2)!,
          requested: match.group(3)!,
        );
      }
    }
    return null;
  }
}
