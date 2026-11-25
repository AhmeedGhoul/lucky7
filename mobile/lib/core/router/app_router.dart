import '../../features/operations/presentation/accepted_screen.dart';
import '../offline/conflicts_screen.dart';
import '../offline/sync_screen.dart';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/approvals/presentation/approvals_screen.dart';
import '../../features/budget/presentation/budget_import_screen.dart';
import '../../features/budget/presentation/budget_screen.dart';
import '../../features/export/presentation/export_screen.dart';

import '../../features/auth/presentation/login_screen.dart';
import '../../features/auth/presentation/session_controller.dart';
import '../../features/auth/presentation/splash_screen.dart';
import '../../features/auth/presentation/unlock_screen.dart';
import '../../features/dashboard/presentation/dashboard_screen.dart';
import '../../features/operations/presentation/operations_screen.dart';
import '../../features/operations/presentation/participant_screen.dart';
import '../../features/national_committee/presentation/nc_screen.dart';
import '../../features/notifications/notifications.dart';
import '../../features/statistics/statistics_screen.dart';
import '../../features/todos/presentation/todos_screen.dart';
import '../../features/profile/presentation/credits_screen.dart';
import '../../features/profile/presentation/profile_screen.dart';
import '../../features/profile/presentation/users_screen.dart';
import '../../features/people/presentation/people_screen.dart';
import '../../features/people/presentation/person_profile_screen.dart';
import '../../features/reports/domain/pnl.dart';
import '../../features/reports/presentation/pnl_account_screen.dart';
import '../../features/reports/presentation/pnl_screen.dart';
import '../../features/transactions/presentation/transaction_detail_screen.dart';
import '../../features/transactions/presentation/transaction_form_screen.dart';
import '../../features/transactions/presentation/transactions_screen.dart';
import '../../features/treasury/presentation/treasury_activity_screen.dart';
import '../../features/treasury/presentation/treasury_screen.dart';
import '../../features/treasury/domain/operation.dart';
import '../../features/treasury/domain/treasury.dart';
import '../../features/treasury/presentation/location_screen.dart';
import '../../features/treasury/presentation/movement_detail_screen.dart';
import '../../features/treasury/presentation/movement_form_screen.dart';
import '../../features/treasury/presentation/reconciliation_screens.dart';
import '../../features/treasury/presentation/reimbursement_form_screen.dart';
import '../config/features.dart';
import 'app_shell.dart';
import 'guards.dart';
import 'routes.dart';
import 'transitions.dart';

final _rootKey = GlobalKey<NavigatorState>(debugLabel: 'root');

final routerProvider = Provider<GoRouter>((ref) {
  // Re-run redirects whenever the session changes (login, logout, expired).
  final refresh = ValueNotifier(0);
  ref.listen(sessionProvider, (_, _) => refresh.value++);
  ref.onDispose(refresh.dispose);

  final router = GoRouter(
    navigatorKey: _rootKey,
    initialLocation: Routes.splash,
    refreshListenable: refresh,
    redirect: (context, state) =>
        redirectFor(
          ref.read(sessionProvider),
          state.matchedLocation,
          debugMode: kDebugMode,
        ) ??
        featureRedirect(ref.read(featuresProvider), state.matchedLocation),
    routes: [
      GoRoute(
        path: Routes.splash,
        pageBuilder: (_, s) => fadeThroughPage(s, const SplashScreen()),
      ),
      GoRoute(
        path: Routes.login,
        pageBuilder: (_, s) => fadeThroughPage(s, const LoginScreen()),
      ),
      GoRoute(
        path: Routes.unlock,
        pageBuilder: (_, s) => fadeThroughPage(s, const UnlockScreen()),
      ),
      // Over the shell (no tab): opened from the avatar in Home's app bar.
      GoRoute(
        path: Routes.profile,
        parentNavigatorKey: _rootKey,
        pageBuilder: (_, s) => fadeThroughPage(s, const ProfileScreen()),
        routes: [
          GoRoute(
            path: 'users',
            parentNavigatorKey: _rootKey,
            pageBuilder: (_, s) => fadeThroughPage(s, const UsersScreen()),
          ),
          GoRoute(
            path: 'approvals',
            parentNavigatorKey: _rootKey,
            pageBuilder: (_, s) => fadeThroughPage(s, const ApprovalsScreen()),
          ),
          GoRoute(
            path: 'export',
            parentNavigatorKey: _rootKey,
            pageBuilder: (_, s) => fadeThroughPage(s, const ExportScreen()),
          ),
          GoRoute(
            path: 'outbox',
            parentNavigatorKey: _rootKey,
            pageBuilder: (_, s) => fadeThroughPage(s, const SyncScreen()),
          ),
          GoRoute(
            path: 'conflicts',
            parentNavigatorKey: _rootKey,
            pageBuilder: (_, s) => fadeThroughPage(s, const ConflictsScreen()),
          ),
          GoRoute(
            path: 'credits',
            parentNavigatorKey: _rootKey,
            pageBuilder: (_, s) => fadeThroughPage(s, const CreditsScreen()),
          ),
        ],
      ),
      // Old "More" links; the redirect in guards.dart sends them to /profile.
      GoRoute(
        path: Routes.legacyMore,
        redirect: (_, _) => Routes.profile,
        routes: [
          GoRoute(
            path: ':page',
            redirect: (_, s) => '${Routes.profile}/${s.pathParameters['page']}',
          ),
        ],
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, shell) => AppShell(shell: shell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: Routes.dashboard,
                pageBuilder: (_, s) => tabPage(s, const DashboardScreen()),
                routes: [
                  GoRoute(
                    path: 'todos',
                    pageBuilder: (_, s) => fadeThroughPage(
                      s,
                      TodosScreen(openId: s.uri.queryParameters['open']),
                    ),
                  ),
                  GoRoute(
                    path: 'notifications',
                    pageBuilder: (_, s) =>
                        fadeThroughPage(s, const NotificationsScreen()),
                  ),
                  GoRoute(
                    path: 'statistics',
                    pageBuilder: (_, s) =>
                        fadeThroughPage(s, const StatisticsScreen()),
                  ),
                  GoRoute(
                    path: 'budget',
                    pageBuilder: (_, s) => fadeThroughPage(
                      s,
                      BudgetScreen(
                        initialSemesterId: s.uri.queryParameters['semester'],
                      ),
                    ),
                    routes: [
                      GoRoute(
                        path: 'import',
                        pageBuilder: (_, s) => fadeThroughPage(
                          s,
                          BudgetImportScreen(
                            initialTerm: int.tryParse(
                              s.uri.queryParameters['term'] ?? '',
                            ),
                            initialSemester: int.tryParse(
                              s.uri.queryParameters['semester'] ?? '',
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  GoRoute(
                    path: 'pnl',
                    pageBuilder: (_, s) => fadeThroughPage(
                      s,
                      PnlScreen(
                        // A period passed by another screen (the budget's semester), or a month link.
                        initial: s.extra is PnlPeriod
                            ? s.extra! as PnlPeriod
                            : PnlPeriod.tryMonth(
                                s.uri.queryParameters['month'],
                              ),
                      ),
                    ),
                    routes: [
                      GoRoute(
                        path: 'accounts/:id',
                        // The period and account name come from the P&L; without them
                        // (e.g. a restored deep link) go back to the report.
                        redirect: (_, s) =>
                            s.extra is PnlAccountArgs ? null : Routes.pnl,
                        pageBuilder: (_, s) => fadeThroughPage(
                          s,
                          PnlAccountScreen(
                            accountId: s.pathParameters['id']!,
                            args: s.extra! as PnlAccountArgs,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: Routes.transactions,
                pageBuilder: (_, s) => tabPage(s, const TransactionsScreen()),
                routes: [
                  // Before ':id', so "new" is not read as an id.
                  GoRoute(
                    path: 'new',
                    parentNavigatorKey: _rootKey,
                    pageBuilder: (_, s) => fadeThroughPage(
                      s,
                      TransactionFormScreen(
                        person: s.extra is PersonPrefill
                            ? (s.extra! as PersonPrefill).person.ref
                            : null,
                      ),
                    ),
                  ),
                  GoRoute(
                    path: ':id',
                    pageBuilder: (context, s) => fadeThroughPage(
                      s,
                      TransactionDetailScreen(id: s.pathParameters['id']!),
                    ),
                    routes: [
                      GoRoute(
                        path: 'edit',
                        parentNavigatorKey: _rootKey,
                        pageBuilder: (_, s) => fadeThroughPage(
                          s,
                          TransactionFormScreen(id: s.pathParameters['id']),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: Routes.operations,
                pageBuilder: (_, s) => tabPage(s, const OperationsScreen()),
                routes: [
                  // Before ':id', which would match "national-committee" too.
                  GoRoute(
                    path: 'accepted',
                    pageBuilder: (_, s) =>
                        fadeThroughPage(s, const AcceptedScreen()),
                  ),
                  GoRoute(
                    path: 'national-committee',
                    pageBuilder: (_, s) =>
                        fadeThroughPage(s, const NationalCommitteeScreen()),
                    routes: [
                      GoRoute(
                        path: ':month',
                        pageBuilder: (_, s) => fadeThroughPage(
                          s,
                          NcMonthScreen(month: s.pathParameters['month']!),
                        ),
                      ),
                    ],
                  ),
                  GoRoute(
                    path: ':id',
                    pageBuilder: (_, s) => fadeThroughPage(
                      s,
                      ParticipantScreen(id: s.pathParameters['id']!),
                    ),
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: Routes.treasury,
                pageBuilder: (_, s) => tabPage(s, const TreasuryScreen()),
                routes: [
                  GoRoute(
                    path: 'location/:location',
                    pageBuilder: (_, s) => fadeThroughPage(
                      s,
                      LocationScreen(
                        location:
                            Location.tryApi(s.pathParameters['location']) ??
                            Location.bank1,
                      ),
                    ),
                  ),
                  GoRoute(
                    path: 'new/:kind',
                    parentNavigatorKey: _rootKey,
                    pageBuilder: (_, s) {
                      final kind =
                          OperationKind.tryParse(s.pathParameters['kind']) ??
                          OperationKind.transfer;
                      final location = Location.tryApi(
                        s.uri.queryParameters['location'],
                      );
                      // From a person profile: that person is preselected.
                      final prefill = s.extra is PersonPrefill
                          ? s.extra! as PersonPrefill
                          : null;
                      return fadeThroughPage(
                        s,
                        kind == OperationKind.reimbursement
                            ? ReimbursementFormScreen(
                                member: prefill?.person.ref,
                              )
                            : MovementFormScreen(
                                kind: kind,
                                location: location,
                                person: prefill?.person.ref,
                                personLimit: prefill?.limit,
                              ),
                      );
                    },
                  ),
                  GoRoute(
                    path: 'activity',
                    pageBuilder: (_, s) =>
                        fadeThroughPage(s, const TreasuryActivityScreen()),
                  ),
                  GoRoute(
                    path: 'movements/:id',
                    pageBuilder: (_, s) => fadeThroughPage(
                      s,
                      MovementDetailScreen(id: s.pathParameters['id']!),
                    ),
                  ),
                  GoRoute(
                    path: 'reconciliations',
                    pageBuilder: (_, s) =>
                        fadeThroughPage(s, const ReconciliationsScreen()),
                    routes: [
                      // Before ':id', so "new" is not read as an id.
                      GoRoute(
                        path: 'new',
                        parentNavigatorKey: _rootKey,
                        pageBuilder: (_, s) => fadeThroughPage(
                          s,
                          ReconciliationFormScreen(
                            location: Location.tryApi(
                              s.uri.queryParameters['location'],
                            ),
                          ),
                        ),
                      ),
                      GoRoute(
                        path: ':id',
                        pageBuilder: (_, s) => fadeThroughPage(
                          s,
                          ReconciliationDetailScreen(
                            id: s.pathParameters['id']!,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: Routes.people,
                pageBuilder: (_, s) => tabPage(s, const PeopleScreen()),
                routes: [
                  GoRoute(
                    path: ':id',
                    pageBuilder: (context, s) => fadeThroughPage(
                      s,
                      PersonProfileScreen(id: s.pathParameters['id']!),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
});
