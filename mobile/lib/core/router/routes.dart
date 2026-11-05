/// All route paths in one place.
abstract final class Routes {
  static const splash = '/splash';
  static const login = '/login';
  static const dashboard = '/dashboard';
  static const transactions = '/transactions';
  static String transaction(String id) => '/transactions/$id';
  static const treasury = '/treasury';
  static const people = '/people';
  static String person(String id) => '/people/$id';
  static const more = '/more';
  static const users = '/more/users';
  static const designSystem = '/more/design-system';

  /// Routes only VP Finance may open (the backend enforces it too).
  static const vpOnly = {users};
}
