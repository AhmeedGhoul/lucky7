import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/l10n/l10n.dart';
import 'core/offline/background_sync.dart';
import 'core/offline/network_health.dart';
import 'core/offline/offline_providers.dart';
import 'core/offline/outbox_controller.dart';
import 'core/push/phone_notifications.dart';
import 'core/refresh/refresh_all.dart';
import 'core/router/app_router.dart';
import 'core/theme/app_theme.dart';
import 'core/widgets/board.dart';
import 'core/widgets/lucky7_logo.dart';
import 'features/auth/domain/session.dart';
import 'features/auth/presentation/session_controller.dart';

class FinBardoApp extends ConsumerStatefulWidget {
  const FinBardoApp({super.key});

  @override
  ConsumerState<FinBardoApp> createState() => _FinBardoAppState();
}

class _FinBardoAppState extends ConsumerState<FinBardoApp> {
  /// Back in the foreground (another team member may have changed things): fresh numbers.
  /// V29: if the server was out of reach, ask it again straight away.
  late final _lifecycle = AppLifecycleListener(
    onResume: () {
      if (!ref.read(networkHealthProvider).isOnline) {
        unawaited(ref.read(networkHealthProvider.notifier).checkNow());
      }
      refreshAll(ref);
      // The background task may have sent some changes meanwhile: read the queue again.
      unawaited(ref.read(outboxProvider.notifier).reload());
    },
    // V29: left with changes waiting: send them in the time the phone allows.
    onHide: () {
      if (ref.read(outboxProvider).waiting > 0) {
        unawaited(ref.read(backgroundSyncProvider).onLeave());
      }
    },
  );

  StreamSubscription<String>? _taps;

  @override
  void initState() {
    super.initState();
    _lifecycle; // start listening
    // A tapped phone notification opens its screen (V24).
    _taps = PhoneNotifications.taps.stream.listen(_open);
    final launch = PhoneNotifications.launchRoute;
    if (launch != null) {
      PhoneNotifications.launchRoute = null;
      WidgetsBinding.instance.addPostFrameCallback((_) => _open(launch));
    }
    // V29: when the server answers again, every screen swaps the saved copy for live data.
    ref.listenManual<NetworkHealth>(networkHealthProvider, (prev, next) {
      if (prev != null && !prev.isOnline && next.isOnline) refreshAll(ref);
    });
    // V29: the outbox starts with the session (it sends what waited while the app was closed).
    ref.listenManual(outboxProvider, (_, _) {});
    // V29: old saved answers are dropped (older than 30 days, more than 3000).
    unawaited(_pruneSavedData());
    // Signed in: ask once for permission and start the background check. Signed out: stop.
    ref.listenManual<SessionState>(sessionProvider, (prev, next) {
      if (next is SignedIn && prev is! SignedIn) {
        unawaited(PhoneNotifications.enable());
        unawaited(ref.read(backgroundSyncProvider).start());
      } else if (next is SignedOut && prev is SignedIn) {
        unawaited(PhoneNotifications.disable());
        unawaited(ref.read(backgroundSyncProvider).stop());
      }
    }, fireImmediately: true);
  }

  Future<void> _pruneSavedData() async {
    try {
      await ref.read(responseCacheProvider).prune();
    } catch (_) {
      // The phone's database couldn't be opened: the app works without saved data.
    }
  }

  void _open(String route) => ref.read(routerProvider).go(route);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Decode the logo once, early: the splash, login and Home show it without a flash.
    precacheImage(const AssetImage(Lucky7Logo.asset), context);
  }

  @override
  void dispose() {
    unawaited(_taps?.cancel());
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      onGenerateTitle: (context) => context.l10n.appName,
      debugShowCheckedModeBanner: false,
      // Lucky7: lists stop cleanly at the end (no stretch).
      scrollBehavior: const BoardScrollBehavior(),
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: ThemeMode.system,
      routerConfig: ref.watch(routerProvider),
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      // Respect the system text size up to 200%.
      builder: (context, child) {
        final mq = MediaQuery.of(context);
        return MediaQuery(
          data: mq.copyWith(textScaler: mq.textScaler.clamp(maxScaleFactor: 2)),
          child: child!,
        );
      },
    );
  }
}
