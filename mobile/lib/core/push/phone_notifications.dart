import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:workmanager/workmanager.dart';

import '../../features/auth/data/token_store.dart';
import '../../features/notifications/notifications.dart';
import '../api/api_client.dart';
import '../config/env.dart';
import '../config/server_address.dart';
import '../offline/background_sync.dart';
import '../router/routes.dart';

/// Phone notifications (VP decision V24, answers Q12): the same server notifications as the
/// bell, shown by the phone itself, as pop-ups and in the notification shade, even when the
/// app is closed. Local notifications only (no Firebase, nothing leaves the LC's server):
/// the app checks `GET /notifications` when it is open and every ~15 minutes in the
/// background (Android WorkManager), and pops up the alerts and warnings it has not shown
/// yet. Tapping one opens the right screen.

/// Pure: the alerts and warnings worth a pop-up that were not announced yet.
/// Info items stay in the bell only (no noise on the lock screen).
List<AppNotification> toAnnounce(
  List<AppNotification> items,
  Set<String> alreadyShown,
) => [
  for (final n in items)
    if ((n.severity == 'alert' || n.severity == 'warning') &&
        !alreadyShown.contains(n.id))
      n,
];

/// A stable small int for a notification id (the phone needs an int; ours are strings).
int phoneIdOf(String id) {
  var h = 0;
  for (final c in id.codeUnits) {
    h = (h * 31 + c) & 0x3fffffff;
  }
  return h;
}

/// What the app needs from phone notifications (a no-op in tests).
abstract class PhoneAlerts {
  Future<void> announce(List<AppNotification> items);
}

class NoPhoneAlerts implements PhoneAlerts {
  const NoPhoneAlerts();
  @override
  Future<void> announce(List<AppNotification> items) async {}
}

class LocalPhoneAlerts implements PhoneAlerts {
  const LocalPhoneAlerts();
  @override
  Future<void> announce(List<AppNotification> items) =>
      PhoneNotifications.announce(items);
}

final phoneAlertsProvider = Provider<PhoneAlerts>(
  (ref) => PhoneNotifications.ready
      ? const LocalPhoneAlerts()
      : const NoPhoneAlerts(),
);

abstract final class PhoneNotifications {
  static final _plugin = FlutterLocalNotificationsPlugin();
  static const _channel = AndroidNotificationChannel(
    'lucky7_alerts',
    'Lucky7 alerts',
    description: 'DM payments, To-Do, approvals and exchange reminders',
    importance: Importance.high,
  );
  static const taskName = 'lucky7.checkNotifications';

  /// True once [init] succeeded on a real phone (false in widget tests).
  static bool ready = false;

  /// Screens to open when a notification is tapped while the app runs.
  static final taps = StreamController<String>.broadcast();

  /// The screen to open when the app was started by tapping a notification.
  static String? launchRoute;

  static Future<void> init() async {
    if (kIsWeb || !(Platform.isAndroid || Platform.isIOS)) return;
    try {
      await _plugin.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('@mipmap/ic_launcher'),
          iOS: DarwinInitializationSettings(
            requestAlertPermission: false,
            requestBadgePermission: false,
            requestSoundPermission: false,
          ),
        ),
        onDidReceiveNotificationResponse: (r) {
          final route = r.payload;
          if (route != null && route.isNotEmpty) taps.add(route);
        },
      );
      await _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >()
          ?.createNotificationChannel(_channel);
      final launch = await _plugin.getNotificationAppLaunchDetails();
      if (launch?.didNotificationLaunchApp ?? false) {
        launchRoute = launch!.notificationResponse?.payload;
      }
      ready = true;
    } catch (e) {
      debugPrint('[notifications] init failed: $e');
    }
  }

  /// Asks for permission (Android 13+ / iOS) and starts the background check.
  static Future<void> enable() async {
    if (!ready) return;
    await _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >()
        ?.requestNotificationsPermission();
    await _plugin
        .resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin
        >()
        ?.requestPermissions(alert: true, badge: true, sound: true);
    if (Platform.isAndroid) {
      await Workmanager().registerPeriodicTask(
        taskName,
        taskName,
        frequency: const Duration(minutes: 15),
        constraints: Constraints(networkType: NetworkType.connected),
        existingWorkPolicy: ExistingPeriodicWorkPolicy.keep,
      );
    }
  }

  /// Signed out: no background checks, nothing on the lock screen.
  static Future<void> disable() async {
    if (!ready) return;
    if (Platform.isAndroid) await Workmanager().cancelByUniqueName(taskName);
    await _plugin.cancelAll();
    await _saveShown({});
  }

  /// V31: found while the app was closed: a change made on this phone was refused or clashed with
  /// a newer version. Tapping it opens "Changes on this phone". (Runs where no translations are
  /// loaded: the texts match `bgAttentionTitle` / `bgAttentionBody` in app_en.arb.)
  static Future<void> announceSyncAttention(int count) async {
    if (!ready || count <= 0) return;
    await _plugin.show(
      id: phoneIdOf('sync-attention'),
      title: 'Lucky7: a change needs your decision',
      body: count == 1
          ? '1 change made on this phone could not be saved as it was. Open the app to review.'
          : '$count changes made on this phone could not be saved as they were. Open the app to review.',
      payload: Routes.outbox,
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          _channel.id,
          _channel.name,
          channelDescription: _channel.description,
          importance: Importance.high,
          priority: Priority.high,
          color: const Color(0xFFC8102E),
        ),
        iOS: const DarwinNotificationDetails(),
      ),
    );
  }

  /// Pops up what is new; remembers what is still current, so a fixed problem that comes
  /// back later is announced again.
  static Future<void> announce(List<AppNotification> items) async {
    if (!ready) return;
    final shown = await _loadShown();
    for (final n in toAnnounce(items, shown)) {
      await _plugin.show(
        id: phoneIdOf(n.id),
        title: n.title,
        body: n.body,
        payload: n.route,
        notificationDetails: NotificationDetails(
          android: AndroidNotificationDetails(
            _channel.id,
            _channel.name,
            channelDescription: _channel.description,
            importance: Importance.high,
            priority: n.severity == 'alert' ? Priority.max : Priority.high,
            styleInformation: BigTextStyleInformation(n.body),
            color: const Color(0xFFC8102E),
          ),
          iOS: const DarwinNotificationDetails(),
        ),
      );
    }
    await _saveShown({for (final n in items) n.id});
  }

  static Future<File> _file() async => File(
    '${(await getApplicationSupportDirectory()).path}/shown_notifications.json',
  );

  static Future<Set<String>> _loadShown() async {
    try {
      final f = await _file();
      if (!f.existsSync()) return {};
      return {
        for (final v in jsonDecode(await f.readAsString()) as List) v as String,
      };
    } catch (_) {
      return {};
    }
  }

  static Future<void> _saveShown(Set<String> ids) async {
    try {
      await (await _file()).writeAsString(jsonEncode(ids.toList()));
    } catch (_) {}
  }
}

/// Background work (WorkManager runs it in its own isolate): the ~15-minute notification check
/// (Android), and V29 sending the outbox (Android when a network is back; iOS in the time iOS
/// gives after the app is left, and in background refresh).
@pragma('vm:entry-point')
void lucky7BackgroundDispatcher() {
  Workmanager().executeTask((task, input) async {
    WidgetsFlutterBinding.ensureInitialized();
    final base =
        (kDebugMode
            ? await loadSavedServerAddress(SecureServerAddressStore())
            : null) ??
        Env.defaultApiBaseUrl();
    if (base == null) return true;
    var sent = true;
    try {
      sent = await sendOutboxInBackground(
        base: base,
        onNewAttention: (count) async {
          await PhoneNotifications.init();
          await PhoneNotifications.announceSyncAttention(count);
        },
      );
    } catch (e) {
      debugPrint('[outbox] background send failed: $e');
    }
    if (task == BackgroundTasks.sendOutbox ||
        task == BackgroundTasks.outboxRefresh) {
      return sent; // false: Android tries again when it can
    }
    try {
      await PhoneNotifications.init();
      final tokens = SecureTokenStore();
      if (await tokens.read() == null) return true;
      final dio = createApiClient(
        baseUrl: base,
        tokens: tokens,
        onSessionExpired: () {},
      );
      final list = await NotificationsApi(dio).list();
      await PhoneNotifications.announce(list.items);
    } catch (e) {
      debugPrint('[notifications] background check failed: $e');
    }
    return true; // never retried in a loop: the next period tries again
  });
}
