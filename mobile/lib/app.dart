import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/l10n/l10n.dart';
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
  late final _lifecycle = AppLifecycleListener(onResume: () => refreshAll(ref));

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
    // Signed in: ask once for permission and start the background check. Signed out: stop.
    ref.listenManual<SessionState>(sessionProvider, (prev, next) {
      if (next is SignedIn && prev is! SignedIn) {
        unawaited(PhoneNotifications.enable());
      } else if (next is SignedOut && prev is SignedIn) {
        unawaited(PhoneNotifications.disable());
      }
    }, fireImmediately: true);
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
