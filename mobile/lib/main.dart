import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:workmanager/workmanager.dart';

import 'app.dart';
import 'core/config/env.dart';
import 'core/config/server_address.dart';
import 'core/push/phone_notifications.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Phone notifications: the plugin, then the ~15-minute background check (Android).
  await PhoneNotifications.init();
  if (PhoneNotifications.ready &&
      defaultTargetPlatform == TargetPlatform.android) {
    await Workmanager().initialize(lucky7BackgroundDispatcher);
  }
  if (!kDebugMode) {
    Env.requireApiBaseUrl(); // fail fast with a clear message if --dart-define is missing
    runApp(const ProviderScope(child: FinBardoApp()));
    return;
  }
  // Debug builds: --dart-define is optional; an address saved on the login screen wins.
  Env.defaultApiBaseUrl(); // still fails fast on a malformed value
  final saved = await loadSavedServerAddress(SecureServerAddressStore());
  runApp(
    ProviderScope(
      overrides: [savedServerAddressProvider.overrideWithValue(saved)],
      child: const FinBardoApp(),
    ),
  );
}
