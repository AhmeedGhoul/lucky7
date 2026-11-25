/// All route paths in one place.
abstract final class Routes {
  static const splash = '/splash';
  static const login = '/login';

  /// V26: Face ID / fingerprint / passcode before a stored session is used.
  static const unlock = '/unlock';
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

  /// V14: every treasury operation, newest first.
  static const treasuryActivity = '/treasury/activity';
  static const reconciliations = '/treasury/reconciliations';
  static const reconciliationNew = '/treasury/reconciliations/new';
  static String reconciliation(String id) => '/treasury/reconciliations/$id';
  static const people = '/people';
  static String person(String id) => '/people/$id';
  static const operations = '/operations';
  static String participant(String id) => '/operations/$id';

  /// V35: OGX accepted in GIS, not yet approved (the forecast).
  static const operationsAccepted = '/operations/accepted';

  /// Spec §8: what the LC owes the National Committee, month by month.
  static const nationalCommittee = '/operations/national-committee';
  static String nationalCommitteeMonth(String month) =>
      '/operations/national-committee/$month';

  /// Spec §12 To-Do list, §14.3 notifications and the statistics: under the Home tab.
  static const todos = '/dashboard/todos';
  static String todo(String id) => '/dashboard/todos?open=$id';
  static const notifications = '/dashboard/notifications';
  static const statistics = '/dashboard/statistics';

  /// Spec §10: the semester budget against the P&L, and its import.
  static const budget = '/dashboard/budget';
  static const budgetImport = '/dashboard/budget/import';
  // Account, Users, sync status and sign out: opened from the avatar in Home's app bar.
  static const profile = '/profile';
  static const users = '/profile/users';

  /// V17: changes waiting for VP Finance (a Finance Manager sees their own).
  static const approvals = '/profile/approvals';

  /// V29: the changes kept on this phone, waiting for the server.
  static const outbox = '/profile/outbox';

  /// V31: offline edits that clashed with a newer version (VP Finance: everyone's).
  static const conflicts = '/profile/conflicts';

  /// V41: the team behind Lucky7.
  static const credits = '/profile/credits';

  /// Export data to an Excel file, shared by email.
  static const export = '/profile/export';

  /// The old "More" tab: its links now redirect to [profile].
  static const legacyMore = '/more';

  /// Forms that change data: a Viewer is sent away from them (V15).
  static bool isWriteForm(String location) =>
      location == transactionNew ||
      (location.startsWith('$transactions/') && location.endsWith('/edit')) ||
      location.startsWith('$treasury/new/') ||
      location == reconciliationNew;

  /// Routes only VP Finance may open (the backend enforces it too).
  static const vpOnly = {users};
}
