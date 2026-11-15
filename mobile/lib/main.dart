import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app.dart';
import 'core/config/env.dart';
import 'core/config/server_address.dart';
import 'core/offline/background_sync.dart';
import 'core/push/phone_notifications.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Phone notifications: the plugin; background work (the ~15-minute notification check on
  // Android, V29 sending the outbox on Android and iOS) runs through WorkManager.
  await PhoneNotifications.init();
  await BackgroundTasks.init(lucky7BackgroundDispatcher);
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
