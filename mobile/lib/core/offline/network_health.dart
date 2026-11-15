import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../config/server_address.dart';

/// V29: can the phone reach the server right now?
enum Reachability {
  /// Answers arrive: screens show live data.
  online,

  /// The phone has no network at all (airplane mode, no signal).
  offline,

  /// The phone has a network but the server doesn't answer yet (the free server is waking up,
  /// or it is down). Screens show the saved copy meanwhile.
  serverUnreachable,
}

class NetworkHealth {
  const NetworkHealth(this.reachability, {this.showingSavedSince});

  final Reachability reachability;

  /// The oldest saved answer shown since the connection was lost ("Saved data from 14:05").
  final DateTime? showingSavedSince;

  bool get isOnline => reachability == Reachability.online;
}

/// What the caching adapter tells the monitor after each request.
abstract class ReachabilityReporter {
  Reachability get current;

  /// A real answer came back from the server.
  void reportReachable();

  /// The request failed to reach the server (no network, timeout, 502/503/504).
  void reportUnreachable();

  /// A saved answer from [savedAt] was shown instead of a live one.
  void reportServedSaved(DateTime savedAt);
}

/// Settings of the monitor, replaced in tests.
class NetworkHealthConfig {
  const NetworkHealthConfig({
    this.firstRetry = const Duration(seconds: 3),
    this.maxRetry = const Duration(seconds: 30),
    this.watchConnectivity = true,
  });

  /// After losing the server, ask `/health` again after this long, doubling up to [maxRetry].
  final Duration firstRetry;
  final Duration maxRetry;

  /// Listen to the phone's Wi-Fi / mobile data changes (off in widget tests: no plugin there).
  final bool watchConnectivity;
}

final networkHealthConfigProvider = Provider<NetworkHealthConfig>(
  (ref) => const NetworkHealthConfig(),
);

final networkHealthProvider =
    NotifierProvider<NetworkHealthMonitor, NetworkHealth>(
      NetworkHealthMonitor.new,
    );

/// Keeps [NetworkHealth] up to date. While the server can't be reached it asks `GET /health`
/// with a growing pause (3 s, 6 s, … 30 s) and as soon as the phone's network comes back.
/// When the server answers again the state turns [Reachability.online]; the app then reloads
/// the screens (and, from step 3, sends the outbox).
class NetworkHealthMonitor extends Notifier<NetworkHealth>
    implements ReachabilityReporter {
  Timer? _retry;
  Duration? _nextPause;
  bool _probing = false;
  bool _deviceOffline = false;
  StreamSubscription<List<ConnectivityResult>>? _connectivity;

  @override
  NetworkHealth build() {
    ref.onDispose(() {
      _retry?.cancel();
      unawaited(_connectivity?.cancel());
    });
    if (ref.read(networkHealthConfigProvider).watchConnectivity) {
      _connectivity = Connectivity().onConnectivityChanged.listen(
        _onConnectivity,
        onError: (_) {}, // plugin missing: rely on request results only
      );
    }
    return const NetworkHealth(Reachability.online);
  }

  @override
  Reachability get current => state.reachability;

  void _onConnectivity(List<ConnectivityResult> results) {
    final none =
        results.isEmpty || results.every((r) => r == ConnectivityResult.none);
    _deviceOffline = none;
    if (none) {
      _lose();
    } else if (!state.isOnline) {
      // A network is back: ask the server straight away.
      _nextPause = null;
      unawaited(checkNow());
    }
  }

  @override
  void reportReachable() {
    _retry?.cancel();
    _retry = null;
    _nextPause = null;
    if (!state.isOnline) state = const NetworkHealth(Reachability.online);
  }

  @override
  void reportUnreachable() => _lose();

  @override
  void reportServedSaved(DateTime savedAt) {
    final since = state.showingSavedSince;
    if (since == null || savedAt.isBefore(since)) {
      state = NetworkHealth(state.reachability, showingSavedSince: savedAt);
    }
  }

  void _lose() {
    final r = _deviceOffline
        ? Reachability.offline
        : Reachability.serverUnreachable;
    if (state.reachability != r) {
      state = NetworkHealth(r, showingSavedSince: state.showingSavedSince);
    }
    _schedule();
  }

  void _schedule() {
    if (_retry != null || _probing) return;
    final config = ref.read(networkHealthConfigProvider);
    final pause = _nextPause ?? config.firstRetry;
    _nextPause = pause * 2 > config.maxRetry ? config.maxRetry : pause * 2;
    _retry = Timer(pause, () {
      _retry = null;
      unawaited(checkNow());
    });
  }

  /// Asks the server now (app back in the foreground, "Try again", network back).
  /// Returns true when it answered.
  Future<bool> checkNow() async {
    if (_probing) return false;
    final base = ref.read(serverAddressProvider).effective;
    if (base == null) return false;
    _probing = true;
    bool up;
    try {
      up = await ref.read(serverCheckProvider)(base);
    } catch (_) {
      up = false;
    } finally {
      _probing = false;
    }
    if (!ref.mounted) return up;
    if (up) {
      reportReachable();
    } else {
      _lose();
    }
    return up;
  }
}
