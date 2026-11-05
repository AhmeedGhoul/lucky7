import 'package:flutter/services.dart';

/// Lets the user type only a non-negative amount with at most 3 decimals.
/// Accepts "," as decimal separator (shown as typed; [Money.tryParseInput] normalises it).
class MoneyInputFormatter extends TextInputFormatter {
  static final RegExp _allowed = RegExp(r'^\d{0,11}([.,]\d{0,3})?$');

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    return _allowed.hasMatch(newValue.text) ? newValue : oldValue;
  }
}
