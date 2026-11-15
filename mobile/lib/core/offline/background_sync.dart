import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:workmanager/workmanager.dart';

import '../../features/auth/data/token_store.dart';
import '../api/providers.dart';
import 'local_database.dart';
import 'network_health.dart';
import 'outbox.dart';
import 'outbox_controller.dart';

/// V29: sending the outbox when the app is not on screen.
///
/// - **Android:** a WorkManager job that runs as soon as the phone has a network, even with the
///   app closed or the phone restarted; retried with a growing pause while the server is out of
///   reach. The ~15-minute notification check also sends what waits.
/// - **iOS:** apps can't run whenever they like. When the app is left with changes waiting it
///   asks iOS for the extra time iOS gives (about 30 seconds) and uses it to send; iOS background
///   refresh (`lucky7.outboxRefresh`) sends more when iOS allows it (never after the app was
///   swiped away). Otherwise the outbox is sent the next time the app opens.
abstract final class BackgroundTasks {
  /// One-off: "send the outbox now / as soon as there is a network".
  static const sendOutbox = 'lucky7.sendOutbox';

  /// iOS background refresh identifier (also in Info.plist and AppDelegate.swift).
  static const outboxRefresh = 'lucky7.outboxRefresh';

  /// True once WorkManager is set up (false in tests, on the web and on desktop).
  static bool ready = false;

  static Future<void> init(Function dispatcher) async {
    if (kIsWeb || !(Platform.isAndroid || Platform.isIOS)) return;
    try {
      await Workmanager().initialize(dispatcher);
      ready = true;
    } catch (e) {
      debugPrint('[background] init failed: $e');
    }
  }
}

/// What the app asks of background sending (a no-op in tests).
abstract class BackgroundSync {
  /// Changes are waiting: send them as soon as the phone has a network (Android, even with the
  /// app closed). iOS: nothing (the app sends while it is open).
  Future<void> whenOnline();

  /// The app is being left with changes waiting: use the time the phone allows.
  Future<void> onLeave();

  /// Signed in: background refresh on (iOS).
  Future<void> start();

  /// Signed out: nothing more runs in the background.
  Future<void> stop();
}

class NoBackgroundSync implements BackgroundSync {
  const NoBackgroundSync();
  @override
  Future<void> whenOnline() async {}
  @override
  Future<void> onLeave() async {}
  @override
  Future<void> start() async {}
  @override
  Future<void> stop() async {}
}

class WorkmanagerBackgroundSync implements BackgroundSync {
  const WorkmanagerBackgroundSync();

  Future<void> _guard(Future<void> Function() f) async {
    try {
      await f();
    } catch (e) {
      debugPrint('[background] $e');
    }
  }

  Future<void> _androidJob() => Workmanager().registerOneOffTask(
    BackgroundTasks.sendOutbox,
    BackgroundTasks.sendOutbox,
    constraints: Constraints(networkType: NetworkType.connected),
    existingWorkPolicy: ExistingWorkPolicy.keep,
    backoffPolicy: BackoffPolicy.exponential,
    backoffPolicyDelay: const Duration(seconds: 30),
  );

  @override
  Future<void> whenOnline() => _guard(() async {
    if (Platform.isAndroid) await _androidJob();
  });

  @override
  Future<void> onLeave() => _guard(() async {
    if (Platform.isAndroid) {
      await _androidJob();
    } else if (Platform.isIOS) {
      // iOS: runs now, in the extra time iOS gives an app that was just left.
      await Workmanager().registerOneOffTask(
        BackgroundTasks.sendOutbox,
        BackgroundTasks.sendOutbox,
      );
    }
  });

  @override
  Future<void> start() => _guard(() async {
    if (Platform.isIOS) {
      await Workmanager().registerPeriodicTask(
        BackgroundTasks.outboxRefresh,
        BackgroundTasks.outboxRefresh,
        frequency: const Duration(minutes: 15),
      );
    }
  });

  @override
  Future<void> stop() => _guard(() async {
    if (Platform.isAndroid) {
      await Workmanager().cancelByUniqueName(BackgroundTasks.sendOutbox);
    } else if (Platform.isIOS) {
      await Workmanager().cancelByUniqueName(BackgroundTasks.outboxRefresh);
    }
  });
}

final backgroundSyncProvider = Provider<BackgroundSync>(
  (ref) => BackgroundTasks.ready
      ? const WorkmanagerBackgroundSync()
      : const NoBackgroundSync(),
);

/// In the background (its own isolate, no screen): sends the waiting changes of the user who was
/// signed in on this phone, with their stored session. Returns false when the server could not
/// be reached (Android then tries again later), true otherwise.
///
/// Safe next to the open app: every change has its own Idempotency-Key, so if both send the same
/// one, the server saves it once and answers both.
///
/// [onNewAttention] (V31): called with the number of changes that need a decision when sending made
/// that number grow (a refusal or a conflict found while the app was closed).
Future<bool> sendOutboxInBackground({
  required Uri base,
  OutboxStore? store,
  TokenStore? tokens,
  List<Override> overrides = const [],
  Future<void> Function(int needAttention)? onNewAttention,
}) async {
  final outbox = store ?? SqliteOutboxStore(LocalDatabase.open);
  final owner = await outbox.owner();
  final session = tokens ?? SecureTokenStore();
  if (owner == null || await session.read() == null) return true;
  if ((await outbox.all(owner)).isEmpty) return true;
  final c = ProviderContainer(
    overrides: [
      apiBaseUrlProvider.overrideWithValue(base),
      tokenStoreProvider.overrideWithValue(session),
      outboxUserIdProvider.overrideWithValue(owner),
      outboxStoreProvider.overrideWithValue(outbox),
      networkHealthConfigProvider.overrideWithValue(
        const NetworkHealthConfig(watchConnectivity: false),
      ),
      ...overrides,
    ],
  );
  try {
    final controller = c.read(outboxProvider.notifier);
    await controller.loaded;
    final before = c.read(outboxProvider).needAttention;
    await controller.kick();
    final after = c.read(outboxProvider).needAttention;
    if (after > before) await onNewAttention?.call(after);
    return c.read(networkHealthProvider).isOnline;
  } finally {
    c.dispose();
  }
}
