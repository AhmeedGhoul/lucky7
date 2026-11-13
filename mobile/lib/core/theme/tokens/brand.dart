import 'package:flutter/painting.dart';

/// Lucky7 brand colors: an original board-game look (paper board, game red, ink outlines,
/// money mint, gold coins). Widgets never use these directly: they use [AppColors] tokens.
abstract final class Brand {
  /// Game red: large text, icons, the logo red.
  static const red = Color(0xFFE31B23);

  /// Deeper red: filled buttons with small white text.
  static const deepRed = Color(0xFFC8102E);

  /// Outline ink: card borders, hard "board tile" shadows.
  static const ink = Color(0xFF16130F);

  /// The board: warm paper behind everything.
  static const paper = Color(0xFFF7F2E7);
  static const ivory = Color(0xFFFFFDF8);

  /// Money-note mint (decorative accents, never behind white text).
  static const mint = Color(0xFFA8DDBF);

  /// Coin gold (decorative only: confetti, coins).
  static const gold = Color(0xFFF2B705);
  static const white = Color(0xFFFFFFFF);
}
