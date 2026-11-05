import 'package:flutter/material.dart';

import 'tokens/colors.dart';

extension ThemeContext on BuildContext {
  AppColors get colors => Theme.of(this).extension<AppColors>()!;
  TextTheme get text => Theme.of(this).textTheme;

  /// True when the user turned on "remove animations" / reduce motion.
  bool get reduceMotion => MediaQuery.disableAnimationsOf(this);
}
