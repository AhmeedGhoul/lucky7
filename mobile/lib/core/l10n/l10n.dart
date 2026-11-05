import 'package:flutter/widgets.dart';

import 'gen/app_localizations.dart';

export 'gen/app_localizations.dart';

extension L10nContext on BuildContext {
  /// All user-facing text: `context.l10n.signIn`. Strings live in lib/core/l10n/app_en.arb.
  AppLocalizations get l10n => AppLocalizations.of(this);
}
