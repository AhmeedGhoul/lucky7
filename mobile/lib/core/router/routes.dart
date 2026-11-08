/// All route paths in one place.
abstract final class Routes {
  static const splash = '/splash';
  static const login = '/login';
  static const dashboard = '/dashboard';
  // The P&L lives under the Dashboard tab (reached from the Dashboard and from More).
  static const pnl = '/dashboard/pnl';
  static String pnlMonth(String month) => '/dashboard/pnl?month=$month';
  static String pnlAccount(String accountId) =>
      '/dashboard/pnl/accounts/$accountId';
  static const transactions = '/transactions';
  static const transactionNew = '/transactions/new';
  static String transaction(String id) => '/transactions/$id';
  static String transactionEdit(String id) => '/transactions/$id/edit';
  static const treasury = '/treasury';
  static String treasuryLocation(String location) =>
      '/treasury/location/$location';
  static String treasuryOperation(String kind) => '/treasury/new/$kind';
  static String movement(String id) => '/treasury/movements/$id';
  static const reconciliations = '/treasury/reconciliations';
  static const reconciliationNew = '/treasury/reconciliations/new';
  static String reconciliation(String id) => '/treasury/reconciliations/$id';
  static const people = '/people';
  static String person(String id) => '/people/$id';
  static const operations = '/operations';
  static String participant(String id) => '/operations/$id';
  // Account, Users, sync status and sign out: opened from the avatar in Home's app bar.
  static const profile = '/profile';
  static const users = '/profile/users';
  static const designSystem = '/profile/design-system';

  /// The old "More" tab: its links now redirect to [profile].
  static const legacyMore = '/more';

  /// Routes only VP Finance may open (the backend enforces it too).
  static const vpOnly = {users};
}
