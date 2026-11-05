import 'package:flutter/painting.dart';

/// AIESEC brand colors. Widgets never use these directly: they use [AppColors] semantic tokens.
abstract final class Brand {
  static const blue = Color(0xFF037EF3); // primary
  static const darkBlue = Color(0xFF004B93);
  static const green = Color(0xFF00C16E); // accent
  static const ink = Color(0xFF0B1F33); // dark text on accent / light blue
  static const white = Color(0xFFFFFFFF);
}
