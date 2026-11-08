import '../../features/auth/domain/session.dart';
import 'routes.dart';

/// Where to send the user instead of [location], or null to stay. Pure: easy to test.
String? redirectFor(
  SessionState session,
  String location, {
  required bool debugMode,
}) {
  final atSplash = location == Routes.splash;
  final atLogin = location == Routes.login;

  switch (session) {
    case SessionUnknown():
      return atSplash ? null : Routes.splash;
    case SignedOut():
      return atLogin ? null : Routes.login;
    case SignedIn(:final user):
      if (atLogin || atSplash) return Routes.dashboard;
      // The "More" tab became the profile screen: /more/users → /profile/users.
      if (location == Routes.legacyMore ||
          location.startsWith('${Routes.legacyMore}/')) {
        return Routes.profile + location.substring(Routes.legacyMore.length);
      }
      final vpOnly = Routes.vpOnly.any(
        (r) => location == r || location.startsWith('$r/'),
      );
      if (vpOnly && !user.isVp) return Routes.dashboard;
      if (location.startsWith(Routes.designSystem) && !debugMode) {
        return Routes.profile;
      }
      return null;
  }
}
