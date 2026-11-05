import 'package:decimal/decimal.dart';

/// Money helpers. Money is ALWAYS a [Decimal] (never `double`), in TND with 3 decimals.
/// The API sends and receives money as strings, e.g. "798.180".
abstract final class Money {
  static const int scale = 3;
  static const String currency = 'TND';
  static final Decimal zero = Decimal.zero;

  static final RegExp _apiPattern = RegExp(r'^-?\d+(\.\d{1,3})?$');

  /// Parses an API money string. Throws [FormatException] on anything else
  /// (no numbers, no more than 3 decimals, no exponents).
  static Decimal parse(Object? value) {
    if (value is! String || !_apiPattern.hasMatch(value)) {
      throw FormatException('Not a money string', value);
    }
    return Decimal.parse(value);
  }

  /// Parses what a user typed: accepts "," or "." as the decimal separator, and spaces
  /// as thousands separators. Returns null if it is not a valid non-negative amount.
  static Decimal? tryParseInput(String input) {
    final cleaned = input
        .trim()
        .replaceAll(RegExp(r'[\s ]'), '')
        .replaceAll(',', '.');
    if (!RegExp(r'^\d+(\.\d{0,3})?$').hasMatch(cleaned)) return null;
    return Decimal.parse(cleaned.endsWith('.') ? '${cleaned}0' : cleaned);
  }

  /// "798.180": the exact string the API expects.
  static String toApi(Decimal amount) => amount.toStringAsFixed(scale);

  /// "1 234.500 TND" (or without the currency). Thousands are grouped with a narrow space.
  static String format(
    Decimal amount, {
    bool withCurrency = true,
    bool signed = false,
  }) {
    final negative = amount < Decimal.zero;
    final fixed = amount.abs().toStringAsFixed(scale);
    final parts = fixed.split('.');
    final grouped = parts[0].replaceAllMapped(
      RegExp(r'\B(?=(\d{3})+(?!\d))'),
      (_) => ' ',
    );
    final sign = negative ? '−' : (signed && amount > Decimal.zero ? '+' : '');
    final body = '$sign$grouped.${parts[1]}';
    return withCurrency ? '$body $currency' : body;
  }
}
