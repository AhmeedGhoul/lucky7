import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../config/server_address.dart';

/// V28: the online server (Render free plan) sleeps after 15 minutes without
/// requests and needs about a minute to wake up. Normal API calls give up after
/// 10–20 s, so the app first waits for `GET /health` before using the session.
class ServerWakeConfig {
  const ServerWakeConfig({
    this.maxWait = const Duration(seconds: 90),
    this.pause = const Duration(seconds: 3),
    this.messageDelay = const Duration(seconds: 2),
  });

  /// Give up after this long (no internet, server really down).
  final Duration maxWait;

  /// Between two health checks (each check itself times out after 5 s).
  final Duration pause;

  /// The "Waking up the server…" text appears only if the server is slow.
  final Duration messageDelay;
}

final serverWakeConfigProvider = Provider<ServerWakeConfig>(
  (ref) => const ServerWakeConfig(),
);

/// Asks [check] until the server answers, or [ServerWakeConfig.maxWait] has
/// passed. Returns true when the server is up. [now] is for tests.
Future<bool> wakeServer({
  required ServerCheck check,
  required Uri base,
  required ServerWakeConfig config,
  DateTime Function() now = DateTime.now,
}) async {
  final deadline = now().add(config.maxWait);
  while (true) {
    if (await check(base)) return true;
    if (!now().isBefore(deadline)) return false;
    await Future<void>.delayed(config.pause);
  }
}
