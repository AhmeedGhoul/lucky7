import 'dart:typed_data';

import 'dart:async';

import 'package:dio/dio.dart';
import 'package:finbardo/features/operations/presentation/accepted_screen.dart';
import 'package:finbardo/core/offline/conflicts_api.dart';
import 'package:finbardo/core/offline/conflicts_screen.dart';

import '../features/conflicts_test.dart' show FakeConflictsApi, conflictJson;

import 'package:finbardo/core/offline/outbox.dart';
import 'package:finbardo/core/offline/sync_screen.dart';
import 'package:finbardo/core/offline/connection_banner.dart';
import 'package:finbardo/core/offline/network_health.dart';
import 'package:finbardo/features/attachments/data/attachments_api.dart';
import 'package:finbardo/features/attachments/data/receipt_picker.dart';
import 'package:finbardo/features/attachments/domain/attachment.dart';
import 'package:finbardo/features/attachments/presentation/image_viewer_screen.dart';
import 'package:finbardo/core/config/features.dart';
import 'package:decimal/decimal.dart';
import 'package:finbardo/core/api/providers.dart';
import 'package:finbardo/core/api/server_wake.dart';
import 'package:finbardo/core/config/server_address.dart';
import 'package:finbardo/core/l10n/l10n.dart';
import 'package:finbardo/core/router/app_shell.dart';
import 'package:finbardo/core/widgets/app_navigation_bar.dart';
import 'package:finbardo/features/auth/data/device_lock.dart';
import 'package:finbardo/features/auth/domain/session.dart';
import 'package:finbardo/features/auth/domain/user.dart';
import 'package:finbardo/features/auth/presentation/login_screen.dart';
import 'package:finbardo/features/profile/presentation/credits_screen.dart';
import 'package:finbardo/features/auth/presentation/session_controller.dart';
import 'package:finbardo/features/auth/presentation/splash_screen.dart';
import 'package:finbardo/features/auth/presentation/unlock_screen.dart';
import 'package:finbardo/features/budget/data/budget_api.dart';
import 'package:finbardo/features/budget/presentation/budget_import_screen.dart';
import 'package:finbardo/features/budget/presentation/budget_screen.dart';
import 'package:finbardo/features/export/presentation/export_screen.dart';
import 'package:finbardo/features/dashboard/presentation/dashboard_screen.dart';
import 'package:finbardo/features/profile/presentation/users_screen.dart';
import 'package:finbardo/features/reports/data/reports_api.dart';
import 'package:finbardo/features/reports/domain/pnl.dart';
import 'package:finbardo/features/reports/presentation/pnl_account_screen.dart';
import 'package:finbardo/features/reports/presentation/pnl_screen.dart';
import 'package:finbardo/features/treasury/data/treasury_api.dart';
import 'package:finbardo/features/treasury/domain/operation.dart';
import 'package:finbardo/features/treasury/domain/treasury.dart';
import 'package:finbardo/features/treasury/presentation/location_screen.dart';
import 'package:finbardo/features/treasury/presentation/movement_detail_screen.dart';
import 'package:finbardo/features/treasury/presentation/movement_form_screen.dart';
import 'package:finbardo/features/treasury/presentation/reconciliation_screens.dart';
import 'package:finbardo/features/treasury/presentation/reimbursement_form_screen.dart';
import 'package:finbardo/features/treasury/presentation/treasury_screen.dart';
import 'package:finbardo/features/profile/presentation/profile_screen.dart';
import 'package:finbardo/features/operations/data/operations_api.dart';
import 'package:finbardo/features/operations/presentation/operations_screen.dart';
import 'package:finbardo/features/operations/presentation/participant_screen.dart';
import 'package:finbardo/features/people/data/people_api.dart';
import 'package:finbardo/features/people/presentation/people_screen.dart';
import 'package:finbardo/features/people/presentation/person_profile_screen.dart';
import 'package:finbardo/features/transactions/data/transactions_api.dart';
import 'package:finbardo/features/transactions/domain/daily_groups.dart';
import 'package:finbardo/features/transactions/domain/transaction.dart';
import 'package:finbardo/features/transactions/presentation/transaction_detail_screen.dart';
import 'package:finbardo/features/transactions/presentation/transaction_form_screen.dart';
import 'package:finbardo/features/transactions/presentation/transaction_providers.dart';
import 'package:finbardo/features/transactions/presentation/transactions_screen.dart';
import 'package:finbardo/features/treasury/presentation/treasury_activity_screen.dart';
import 'package:finbardo/features/approvals/data/approvals_api.dart';
import 'package:finbardo/features/approvals/presentation/approvals_screen.dart';
import 'package:finbardo/features/profile/data/users_api.dart';
import 'package:finbardo/features/national_committee/presentation/nc_screen.dart';
import 'package:finbardo/features/notifications/notifications.dart';
import 'package:finbardo/features/statistics/statistics_screen.dart';
import 'package:finbardo/features/todos/presentation/todos_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';

import '../features/attachments/fixtures.dart';
import '../features/budget/fixtures.dart' show FakeBudgetApi, fig;
import '../features/planner/fixtures.dart';
import '../features/operations/fixtures.dart';
import '../features/people/fixtures.dart';
import '../features/reports/fixtures.dart';
import '../features/transactions/fixtures.dart';
import '../features/roles/fixtures.dart';
import '../features/treasury/fixtures.dart';
import 'layout_checks.dart';

/// Realistic data from the demo (long names, member-held funds, reversal).
final draft = Transaction.fromJson(
  txJson(
    id: 'draft',
    status: 'DRAFT',
    amount: '90.000',
    paymentSource: 'BANK_2',
    description: 'Reminder: annual association filing fee',
    account: const {
      'id': 'a-leg',
      'name': 'LC | Overhead Costs: (Legality)',
      'classification': 'OVERHEAD',
    },
  )..['payee'] = null,
);

final done = Transaction.fromJson(
  txJson(
    id: 'done',
    type: 'INCOME',
    status: 'DONE',
    amount: '200.000',
    account: igtaFee,
    paymentSource: 'MEMBER_HELD',
    counterparty: 'AIESEC in Tunisia (National Committee)',
    member: 'Aziz Hammami',
    description: 'iGTa partner fee — software intern placement',
    journal: const [
      {
        'id': 'j1',
        'description': 'Income: LC | Direct Revenue: iGTa Partner Fee',
        'reversesEntryId': null,
        'reversalReason': null,
        'lines': [
          {
            'account': 'Internal | Member-held LC funds',
            'person': 'Aziz Hammami',
            'debit': '200.000',
            'credit': '0.000',
          },
          {
            'account': 'LC | Direct Revenue: iGTa Partner Fee',
            'person': null,
            'debit': '0.000',
            'credit': '200.000',
          },
        ],
      },
    ],
  ),
);

final reversed = Transaction.fromJson(
  txJson(
    id: 'rev',
    type: 'INCOME',
    status: 'VOIDED',
    amount: '1200.000',
    account: igtaFee,
    counterparty: 'Dar Zitouna Guesthouse',
    audit: [
      auditJson('transaction.created', to: 'DRAFT', actor: 'Youssef Trabelsi'),
      auditJson(
        'transaction.status_changed',
        from: 'DRAFT',
        to: 'PENDING',
        actor: 'Youssef Trabelsi',
      ),
      auditJson(
        'transaction.status_changed',
        from: 'PENDING',
        to: 'DONE',
        actor: 'Youssef Trabelsi',
      ),
      auditJson(
        'transaction.reversed',
        from: 'DONE',
        to: 'VOIDED',
        reason: 'Entered twice by mistake',
        actor: 'Youssef Trabelsi',
      ),
    ],
  ),
);

final pending = Transaction.fromJson(
  txJson(
    id: 'pend',
    status: 'PENDING',
    amount: '250.000',
    description: 'Reminder: oGV royalty due end of month',
  ),
);

List<Override> get overrides => overridesFor();

/// Receipts with long, real-looking names (camera file names have no spaces).
Attachment matrixAttachment(
  String id, {
  String mime = 'image/jpeg',
  String? name,
  bool canDelete = true,
}) => Attachment.fromJson(
  attachmentJson(
    id: id,
    mimeType: mime,
    fileName:
        name ??
        (mime == 'application/pdf'
            ? 'Facture_Librairie_Al_Kitab_Novembre_2026.pdf'
            : 'IMG_20261108_093015_receipt.jpg'),
    canDelete: canDelete,
  ),
);

FakeAttachmentsApi matrixAttachments() => FakeAttachmentsApi(
  files: {
    const TransactionParent('draft'): [
      matrixAttachment('m1'),
      matrixAttachment('m2', mime: 'application/pdf'),
      matrixAttachment('m3', mime: 'image/png', name: 'screenshot.png'),
    ],
    const TransactionParent('done'): [
      matrixAttachment('d1', canDelete: false),
      matrixAttachment('d2', mime: 'application/pdf', canDelete: false),
    ],
    const ExchangePaymentParent('pay-1'): [
      matrixAttachment('p1', mime: 'application/pdf', canDelete: false),
    ],
  },
);

/// Every upload fails as "too big", so the failed state (message + Retry) is covered.
class FailingAttachmentsApi extends FakeAttachmentsApi {
  FailingAttachmentsApi() : super(files: matrixAttachments().files);
  @override
  Future<Attachment> upload(
    AttachmentParent parent,
    PickedReceipt file, {
    void Function(int sent, int total)? onProgress,
    CancelToken? cancelToken,
  }) async => throw tooBigError;
}

/// Holds every upload at 40%, so the progress state is covered.
class StuckAttachmentsApi extends FakeAttachmentsApi {
  StuckAttachmentsApi() : super(files: matrixAttachments().files);
  @override
  Future<Attachment> upload(
    AttachmentParent parent,
    PickedReceipt file, {
    void Function(int sent, int total)? onProgress,
    CancelToken? cancelToken,
  }) {
    onProgress?.call(40, 100);
    return Completer<Attachment>().future;
  }
}

/// A long participant name on the day of the Done transaction (Operations row in the list).
final matrixExchangeRows = [
  {
    'id': 'xp-1',
    'amount': '12350.500',
    'date': '2026-11-05',
    'method': 'CASH',
    'reversedAt': null,
    'participant': {
      'id': 'x-2',
      'fullName': 'Test Participant Two With A Very Long Family Name',
      'direction': 'ICX',
      'category': 'IGV',
    },
  },
];

/// The shared overrides, with an optional treasury fake and user.
List<Override> overridesFor({
  FakeTreasuryApi? treasury,
  FakeReportsApi? reports,
  User user = vp,
  Features features = const Features(),
  FakeOperationsApi? operations,
  FakeAttachmentsApi? attachments,
  List<Override>? planner,
  FakeBudgetApi? budget,
  ServerCheck? serverCheck,
}) => [
  // V26: the phone has Face ID and the check fails, so Profile shows the quick-unlock
  // switch and the unlock screen shows its longest state (the failure message).
  deviceLockProvider.overrideWithValue(MemoryDeviceLock(succeeds: false)),
  // V29: no Wi-Fi / mobile-data plugin in widget tests.
  networkHealthConfigProvider.overrideWithValue(
    const NetworkHealthConfig(watchConnectivity: false),
  ),
  // V28: the splash's server check answers at once (its slow states have own rows).
  serverCheckProvider.overrideWithValue(serverCheck ?? (_) async => true),
  serverWakeConfigProvider.overrideWithValue(
    const ServerWakeConfig(
      maxWait: Duration.zero,
      pause: Duration.zero,
      messageDelay: Duration.zero,
    ),
  ),
  budgetApiProvider.overrideWithValue(budget ?? FakeBudgetApi()),
  budgetFilePickerProvider.overrideWithValue(
    () async => (Uint8List.fromList([1, 2, 3]), 'Semester 1 budget.xlsx'),
  ),
  attachmentsApiProvider.overrideWithValue(attachments ?? matrixAttachments()),
  receiptPickerProvider.overrideWithValue(
    FakeReceiptPicker(
      result: PickedReceipt(
        name: 'IMG_20261108_101500_taxi_receipt.jpg',
        bytes: jpgBytes,
      ),
    ),
  ),
  featuresProvider.overrideWithValue(features),
  ...planner ?? plannerOverrides(),
  usersApiProvider.overrideWithValue(FakeUsersApi()),
  approvalsApiProvider.overrideWithValue(FakeApprovalsApi()),
  operationsApiProvider.overrideWithValue(
    operations ?? FakeOperationsApi(exchangeRows: matrixExchangeRows),
  ),
  reportsApiProvider.overrideWithValue(reports ?? FakeReportsApi()),
  transactionsApiProvider.overrideWithValue(
    FakeTransactionsApi(
      byId: {
        for (final t in [draft, done, reversed, pending]) t.id: t,
      },
      listItems: [reversed, draft, pending, done],
      // Large, realistic totals so the summary strip and day nets are covered.
      listTotals: {
        done.date: DayTotals(
          income: Decimal.parse('12480.250'),
          expense: Decimal.parse('9875.125'),
          net: Decimal.parse('2605.125'),
        ),
      },
      listPeriodTotals: DayTotals(
        income: Decimal.parse('124800.250'),
        expense: Decimal.parse('98750.125'),
        net: Decimal.parse('26050.125'),
      ),
    ),
  ),
  treasuryApiProvider.overrideWithValue(
    treasury ??
        FakeTreasuryApi(
          // Non-zero suspense and loans so their cards are covered too.
          balances: balancesJson(suspense: '25.000', loans: '1000.000'),
        ),
  ),
  peopleApiProvider.overrideWithValue(FakePeopleApi()),
  currentUserProvider.overrideWithValue(user),
  isVpProvider.overrideWithValue(user.isVp),
  clockProvider.overrideWithValue(() => DateTime(2026, 11, 5, 10)),
  dioProvider.overrideWithValue(
    fakeDio({
      '/people': {
        'items': [
          {
            'id': 'p1',
            'fullName': 'AIESEC in Tunisia (National Committee)',
            'type': 'OTHER',
          },
          {'id': 'p2', 'fullName': 'Amira Ben Salah', 'type': 'LC_MEMBER'},
        ],
        'nextCursor': null,
      },
    }),
  ),
];

/// A session that stays in [initial] and never touches storage or the network.
/// V29: a phone outbox with one change in each state, long names and a long refusal.
MemoryOutboxStore matrixOutbox() {
  OutboxEntry e(
    String id,
    String method,
    String entityId,
    OutboxState state, {
    Map<String, dynamic>? preview,
    String? error,
  }) => OutboxEntry(
    id: id,
    userId: vp.id,
    method: method,
    path: method == 'POST' ? '/todos' : '/todos/$entityId',
    entity: 'todo',
    entityId: entityId,
    preview: preview,
    label: method == 'POST'
        ? 'New To-Do: Collect the remaining participation fees from the incoming exchange participants'
        : 'Edit To-Do: Book the room for the general assembly at the faculty',
    createdAt: DateTime(2026, 11, 3, 18, 45),
    state: state,
    error: error,
  );
  return MemoryOutboxStore()
    ..entries.addAll([
      e(
        'm1',
        'POST',
        'local-00000000-0000-4000-8000-000000000001',
        OutboxState.pending,
        preview: todoJson(
          'local-00000000-0000-4000-8000-000000000001',
          'Collect the remaining participation fees from the incoming exchange participants',
          due: '2026-11-06',
        ),
      ),
      e(
        'm2',
        'PATCH',
        't-3',
        OutboxState.refused,
        preview: todoJson('t-3', 'Book the room for the general assembly'),
        error: 'Only VP Finance can change the responsible user of an item that someone else created',
      ),
      OutboxEntry(
        id: 'm3',
        userId: vp.id,
        method: 'PATCH',
        path: '/todos/t-4',
        entity: 'todo',
        entityId: 't-4',
        label:
            'Edit To-Do: Ask the bank for the statement of the second account',
        createdAt: DateTime(2026, 11, 3, 18, 45),
        state: OutboxState.conflict,
        conflictId: 'sc-1',
        conflictWith: {
          'changedBy': {'id': 'u-x', 'fullName': 'Mohamed Amine Ben Abdallah'},
          'changedAt': '2026-11-03T08:00:00.000Z',
        },
      ),
    ]);
}

const matrixLocalTx = 'local-00000000-0000-4000-8000-0000000000aa';

/// V29: a Done expense made offline, a refused edit of the matrix's draft (long reason) and a
/// waiting transfer.
MemoryOutboxStore matrixMoneyOutbox() => MemoryOutboxStore()
  ..entries.addAll([
    OutboxEntry(
      id: 'mo1',
      userId: vp.id,
      method: 'POST',
      path: '/transactions',
      entity: 'transaction',
      entityId: matrixLocalTx,
      preview: txJson(
        id: matrixLocalTx,
        status: 'DONE',
        amount: '12480.250',
        description: 'Catering for the national conference delegates and the local committee team',
      ),
      label: 'New expense: Catering for the national conference delegates, 12480.250 TND',
      createdAt: DateTime(2026, 11, 5, 9, 30),
    ),
    OutboxEntry(
      id: 'mo2',
      userId: vp.id,
      method: 'PATCH',
      path: '/transactions/draft',
      entity: 'transaction',
      entityId: 'draft',
      preview: txJson(id: 'draft', status: 'DONE'),
      label: 'Done expense: Printer paper, 50.000 TND',
      createdAt: DateTime(2026, 11, 5, 9, 31),
      state: OutboxState.refused,
      error: 'Not enough money in UIB: the book shows 10.000 TND, and this needs 50.000 TND',
    ),
    OutboxEntry(
      id: 'mo3',
      userId: vp.id,
      method: 'POST',
      path: '/treasury/transfers',
      entity: 'movement',
      label: 'Transfer 200.000 TND · UIB → Attijari',
      createdAt: DateTime(2026, 11, 5, 9, 32),
    ),
  ]);

/// V29: a connection state that stays put (no timers, no server checks).
class FixedHealth extends NetworkHealthMonitor {
  FixedHealth(this.fixed);
  final NetworkHealth fixed;
  @override
  NetworkHealth build() => fixed;
}

class FakeSession extends SessionController {
  FakeSession(this.initial, {this.unlockResult = UnlockResult.notUnlocked});
  final SessionState initial;

  /// What unlocking answers (V31: noServer shows the "can't reach the server" note).
  final UnlockResult unlockResult;
  @override
  SessionState build() => initial;
  @override
  Future<bool> restore({bool waitForServer = true}) async => true;
  @override
  Future<UnlockResult> unlock(String reason) async => unlockResult;
}

void main() {
  setUpAll(loadAppFonts);

  final screens = <String, Widget>{
    'transaction list': const TransactionsScreen(),
    'detail Draft': const TransactionDetailScreen(id: 'draft'),
    'detail Done': const TransactionDetailScreen(id: 'done'),
    'detail Reversed': const TransactionDetailScreen(id: 'rev'),
    'transaction form': const TransactionForm(),
    // V33: VP Finance corrects a Done transaction.
    'correct transaction (VP Finance)': const TransactionFormScreen(id: 'done'),
    'image viewer': ImageViewerScreen(attachment: matrixAttachment('m1')),
    'People': const PeopleScreen(),
    'person profile (open balances)': const PersonProfileScreen(id: 'p-hamza'),
    'person profile (all settled)': const PersonProfileScreen(id: 'p-dar'),
    'Profile': const ProfileScreen(),
    // V41: the team behind Lucky7.
    'Credits': const CreditsScreen(),
    'Export data': const ExportScreen(),
  };

  for (final MapEntry(key: name, value: screen) in screens.entries) {
    testWidgets(
      '$name: no overflow, no mid-word wrap (all sizes)',
      (tester) => checkAllVariants(tester, name, screen, overrides: overrides),
    );
  }

  // Auth and placeholder screens. Login shows the debug server row with a long LAN address.
  final lanAddress = defaultServerAddressProvider.overrideWithValue(
    Uri.parse('http://192.168.100.200:3000'),
  );
  final auth = <String, (Widget, SessionState)>{
    'Login': (const LoginScreen(), const SignedOut()),
    'Login (session expired banner)': (
      const LoginScreen(),
      const SignedOut(expired: true),
    ),
    'Splash': (const SplashScreen(), const SessionUnknown()),
    'Unlock (quick unlock failed message)': (
      const UnlockScreen(),
      const Locked(),
    ),
  };
  // V31: unlocked, but no server and nothing saved yet: stays here with a note.
  testWidgets(
    'Unlock (no server yet): no overflow, no mid-word wrap (all sizes)',
    (tester) => checkAllVariants(
      tester,
      'Unlock (no server yet)',
      const UnlockScreen(),
      overrides: [
        ...overrides,
        sessionProvider.overrideWith(
          () =>
              FakeSession(const Locked(), unlockResult: UnlockResult.noServer),
        ),
      ],
    ),
  );
  for (final MapEntry(key: name, value: (screen, state)) in auth.entries) {
    testWidgets(
      '$name: no overflow, no mid-word wrap (all sizes)',
      (tester) => checkAllVariants(
        tester,
        name,
        screen,
        overrides: [
          ...overrides,
          lanAddress,
          sessionProvider.overrideWith(() => FakeSession(state)),
        ],
      ),
    );
  }
  // V28: splash while the free online server wakes up, and when it can't be reached.
  for (final MapEntry(key: name, value: check) in <String, ServerCheck>{
    'Splash (waking the server)': (_) => Completer<bool>().future,
    'Splash (server unreachable)': (_) async => false,
  }.entries) {
    testWidgets(
      '$name: no overflow, no mid-word wrap (all sizes)',
      (tester) => checkAllVariants(
        tester,
        name,
        const SplashScreen(),
        overrides: [
          ...overridesFor(serverCheck: check),
          lanAddress,
          sessionProvider.overrideWith(
            () => FakeSession(const SessionUnknown()),
          ),
        ],
      ),
    );
  }
  // V29: the bar above the tabs while the phone shows its saved copy.
  for (final MapEntry(key: name, value: health) in <String, NetworkHealth>{
    'connection bar (offline, saved on another day)': NetworkHealth(
      Reachability.offline,
      showingSavedSince: DateTime(2026, 11, 12, 9, 30),
    ),
    'connection bar (server waking up)': NetworkHealth(
      Reachability.serverUnreachable,
      showingSavedSince: DateTime.now(),
    ),
  }.entries) {
    testWidgets(
      '$name: no overflow, no mid-word wrap (all sizes)',
      (tester) => checkAllVariants(
        tester,
        name,
        const Scaffold(
          body: Column(
            children: [
              Expanded(child: SizedBox()),
              ConnectionBanner(),
            ],
          ),
        ),
        overrides: [
          ...overrides,
          networkHealthProvider.overrideWith(() => FixedHealth(health)),
        ],
      ),
    );
  }
  // Debug-only server address (login row + sheet).
  final signedOut = sessionProvider.overrideWith(
    () => FakeSession(const SignedOut()),
  );
  testWidgets(
    'Login (server address not set): no overflow, no mid-word wrap (all sizes)',
    (tester) => checkAllVariants(
      tester,
      'Login (server address not set)',
      const LoginScreen(),
      overrides: [
        ...overrides,
        signedOut,
        defaultServerAddressProvider.overrideWithValue(null),
      ],
    ),
  );
  for (final MapEntry(key: name, value: saved) in {
    'server-address sheet': null,
    'server-address sheet (custom address saved)': Uri.parse(
      'http://192.168.100.200:3000',
    ),
  }.entries) {
    testWidgets(
      '$name: no overflow, no mid-word wrap (all sizes)',
      (tester) => checkAllVariants(
        tester,
        name,
        const LoginScreen(),
        overrides: [
          ...overrides,
          lanAddress,
          signedOut,
          savedServerAddressProvider.overrideWithValue(saved),
          serverAddressStoreProvider.overrideWithValue(
            MemoryServerAddressStore(),
          ),
        ],
        open: (t) => tapVisible(t, find.byKey(const Key('login.server'))),
      ),
    );
  }
  for (final MapEntry(key: name, value: screen) in {
    'Dashboard': const DashboardScreen(),
    'Treasury': const TreasuryScreen(),
    'Users': const UsersScreen(),
  }.entries) {
    testWidgets(
      '$name: no overflow, no mid-word wrap (all sizes)',
      (tester) => checkAllVariants(tester, name, screen, overrides: overrides),
    );
  }

  // ── P&L and Dashboard (spec §9.1, §14.1) ──
  final reports = <String, (Widget, FakeReportsApi)>{
    'P&L report': (const PnlScreen(), FakeReportsApi()),
    'P&L report (deficit)': (
      const PnlScreen(),
      FakeReportsApi(pnl: pnlJson(deficit: true)),
    ),
    'P&L report (empty)': (
      const PnlScreen(),
      FakeReportsApi(pnl: pnlJson(empty: true)),
    ),
    'P&L account drill-down': (
      PnlAccountScreen(
        accountId: 'a-office',
        args: PnlAccountArgs(
          name: 'Office',
          total: Decimal.parse('2800'),
          period: PnlPeriod.month(DateTime(2026, 11)),
        ),
      ),
      FakeReportsApi(),
    ),
    'P&L section drill-down (all overhead accounts)': (
      PnlAccountScreen(
        accountId: 'section-OVERHEAD',
        args: PnlAccountArgs(
          name: 'Overhead',
          total: Decimal.parse('2800'),
          period: PnlPeriod.month(DateTime(2026, 11)),
        ),
      ),
      FakeReportsApi(),
    ),
    // Opened from a participant: no total passed, the screen loads it.
    'P&L account drill-down (total loaded)': (
      PnlAccountScreen(
        accountId: 'a-igta',
        args: PnlAccountArgs(
          name: 'iGTa Partner Fee',
          period: PnlPeriod.month(DateTime(2026, 11)),
        ),
      ),
      FakeReportsApi(),
    ),
    'Dashboard (all clear, deficit)': (
      const DashboardScreen(),
      FakeReportsApi(
        dashboard: dashboardJson(
          held: 0,
          owed: 0,
          advances: 0,
          recs: 0,
          drafts: 0,
          pending: 0,
          net: '-1250.000',
        ),
      ),
    ),
  };
  for (final MapEntry(key: name, value: (screen, api)) in reports.entries) {
    testWidgets(
      '$name: no overflow, no mid-word wrap (all sizes)',
      (tester) => checkAllVariants(
        tester,
        name,
        screen,
        overrides: overridesFor(reports: api),
      ),
    );
  }

  // ── Treasury (spec §3.2, §5.2–5.4, §6) ──
  final treasury = <String, Widget>{
    'Treasury location (Petty Cash)': const LocationScreen(
      location: Location.pettyCash,
    ),
    for (final k in OperationKind.values)
      if (k != OperationKind.reimbursement)
        'operation form ${k.name}': MovementFormScreen(kind: k),
    'reimbursement form': const ReimbursementFormScreen(),
    // V14: member chosen, so the "amount you pay now" box and the expenses show.
    'reimbursement form (member, amount paid now)':
        const ReimbursementFormScreen(
          member: PersonRef(id: 'p-amira', fullName: 'Amira Ben Salah'),
        ),
    'treasury activity': const TreasuryActivityScreen(),
    'movement detail': const MovementDetailScreen(id: 'mv-transfer'),
    'movement detail (reversed)': const MovementDetailScreen(id: 'mv-reversed'),
    'reconciliation list': const ReconciliationsScreen(),
    'reconciliation form': const ReconciliationFormScreen(
      location: Location.pettyCash,
    ),
    'reconciliation detail (open)': const ReconciliationDetailScreen(
      id: 'rec-1',
    ),
    'reconciliation detail (confirmed)': const ReconciliationDetailScreen(
      id: 'rec-2',
    ),
  };
  for (final MapEntry(key: name, value: screen) in treasury.entries) {
    testWidgets(
      '$name: no overflow, no mid-word wrap (all sizes)',
      (tester) => checkAllVariants(tester, name, screen, overrides: overrides),
    );
  }
  // Finance Manager, location without an opening balance.
  testWidgets(
    'Treasury location (FM, no opening balance): no overflow, no mid-word wrap',
    (tester) => checkAllVariants(
      tester,
      'Treasury location (FM)',
      const LocationScreen(location: Location.pettyCash),
      overrides: overridesFor(
        user: fm,
        treasury: FakeTreasuryApi(
          balances: balancesJson(
            petty: '0.000',
            opening: {'BANK_1': true, 'BANK_2': true, 'PETTY_CASH': false},
          ),
        ),
      ),
    ),
  );
  // V42: a new term: VP Finance chooses how each account starts.
  testWidgets(
    'Treasury (new term, VP): no overflow, no mid-word wrap',
    (tester) => checkAllVariants(
      tester,
      'Treasury (new term, VP)',
      const TreasuryScreen(),
      overrides: overridesFor(treasury: FakeTreasuryApi(newTerm: true)),
    ),
  );
  testWidgets(
    'Treasury (empty): no overflow, no mid-word wrap',
    (tester) => checkAllVariants(
      tester,
      'Treasury (empty)',
      const TreasuryScreen(),
      overrides: overridesFor(
        treasury: FakeTreasuryApi(
          balances: balancesJson(
            bank1: '0.000',
            bank2: '0.000',
            petty: '0.000',
            opening: {'BANK_1': false, 'BANK_2': false, 'PETTY_CASH': false},
          ),
        ),
      ),
    ),
  );
  testWidgets(
    'reconciliation detail (FM): no overflow, no mid-word wrap',
    (tester) => checkAllVariants(
      tester,
      'reconciliation detail (FM)',
      const ReconciliationDetailScreen(id: 'rec-1'),
      overrides: overridesFor(user: fm),
    ),
  );

  // VP decisions V2-V4: the default screens above run with the flags off (the VP's choice).
  // These cover the other states: everything on, and no open advance.
  for (final MapEntry(key: name, value: screen) in {
    'Treasury (all features on)': const TreasuryScreen(),
    'Dashboard (all features on)': const DashboardScreen(),
    'Treasury location (all features on)': const LocationScreen(
      location: Location.bank1,
    ),
    'operation form deposit (all features on)': const MovementFormScreen(
      kind: OperationKind.deposit,
    ),
    'operation form advanceReturn (all features on)': const MovementFormScreen(
      kind: OperationKind.advanceReturn,
    ),
  }.entries) {
    testWidgets(
      '$name: no overflow, no mid-word wrap (all sizes)',
      (tester) => checkAllVariants(
        tester,
        name,
        screen,
        overrides: overridesFor(features: Features.all),
      ),
    );
  }
  testWidgets(
    'Treasury (no open advance): no overflow, no mid-word wrap',
    (tester) => checkAllVariants(
      tester,
      'Treasury (no open advance)',
      const TreasuryScreen(),
      overrides: overridesFor(
        treasury: FakeTreasuryApi(balances: balancesJson(advances: '0.000')),
      ),
    ),
  );

  // Bottom sheets, opened the way people open them.
  Future<void> Function(WidgetTester) tap(String key) =>
      (t) => tapVisible(t, find.byKey(Key(key)));
  Future<void> Function(WidgetTester) type(String key, String text) =>
      (t) async {
        await t.enterText(find.byKey(Key(key)), text);
        await settle(t);
      };
  Future<void> Function(WidgetTester) steps(
    List<Future<void> Function(WidgetTester)> all,
  ) => (t) async {
    for (final step in all) {
      await step(t);
      await settle(t);
    }
  };
  final sheets = <String, (Widget, Future<void> Function(WidgetTester))>{
    'P&L period sheet': (const PnlScreen(), tap('pnl-period')),
    'P&L period sheet (semester)': (
      const PnlScreen(),
      steps([
        tap('pnl-period'),
        (t) => tapVisible(t, find.text('Semester')),
        tap('pnl-semester-s-fall'),
      ]),
    ),
    'P&L period sheet (custom)': (
      const PnlScreen(),
      steps([tap('pnl-period'), (t) => tapVisible(t, find.text('Custom'))]),
    ),
    'P&L groups opened': (
      const PnlScreen(),
      steps([
        tap('pnl-group-revenue-g-direct'),
        tap('pnl-group-contraRevenue-g-direct'),
        tap('pnl-group-OVERHEAD-g-ovh'),
      ]),
    ),
    'filters sheet': (const TransactionsScreen(), tap('open-filters')),
    'receipt picker sheet': (
      const TransactionDetailScreen(id: 'draft'),
      tap('attachments-add'),
    ),
    'remove receipt confirm': (
      const TransactionDetailScreen(id: 'draft'),
      tap('remove-m1'),
    ),
    'transaction form (receipt queued)': (
      const TransactionForm(),
      steps([tap('attachments-add'), tap('pick-camera')]),
    ),
    'sort sheet': (const TransactionsScreen(), tap('open-sort')),
    'reverse sheet': (
      const TransactionDetailScreen(id: 'done'),
      tap('tx-reverse'),
    ),
    // V33: delete (VP Finance: a Done one needs a reason).
    'delete confirm (Draft)': (
      const TransactionDetailScreen(id: 'draft'),
      tap('tx-delete'),
    ),
    'delete sheet (Done, VP Finance)': (
      const TransactionDetailScreen(id: 'done'),
      tap('tx-delete'),
    ),
    'Mark as Done confirm': (
      const TransactionDetailScreen(id: 'pend'),
      tap('tx-mark-done'),
    ),
    'account picker': (const TransactionForm(), tap('tx-account')),
    'person picker': (const TransactionForm(), tap('tx-counterparty')),
    // VP decision V1: UIB / Attijari / Cash, member shown by default, hidden for a bank.
    'payment method menu': (const TransactionForm(), tap('tx-source')),
    'member picker (shown by default)': (
      const TransactionForm(),
      tap('tx-member'),
    ),
    'form with a bank chosen (member hidden)': (
      const TransactionForm(),
      steps([tap('tx-source'), (t) => tapVisible(t, find.text('Attijari'))]),
    ),
    'form with Cash chosen (member optional)': (
      const TransactionForm(),
      steps([tap('tx-source'), (t) => tapVisible(t, find.text('Cash'))]),
    ),
    'member positions sheet': (const TreasuryScreen(), tap('people-held')),
    'location picker': (
      const MovementFormScreen(kind: OperationKind.transfer),
      tap('op-from'),
    ),
    'deposit location picker (banks only)': (
      const MovementFormScreen(kind: OperationKind.deposit),
      tap('op-location'),
    ),
    'withdrawal location picker (banks only)': (
      const MovementFormScreen(kind: OperationKind.withdrawal),
      tap('op-location'),
    ),
    'member with held funds picker': (
      const MovementFormScreen(kind: OperationKind.handover),
      tap('op-member'),
    ),
    'transfer confirm sheet': (
      const MovementFormScreen(kind: OperationKind.transfer),
      steps([
        tap('op-from'),
        tap('pick-BANK_1'),
        tap('op-to'),
        // V14: transfers are UIB <-> Attijari.
        tap('pick-BANK_2'),
        type('op-amount', '1250.500'),
        tap('op-continue'),
      ]),
    ),
    'handover confirm sheet': (
      const MovementFormScreen(kind: OperationKind.handover),
      steps([
        tap('op-member'),
        tap('position-p-aziz'),
        tap('op-to'),
        tap('pick-BANK_2'),
        type('op-amount', '577'),
        tap('op-continue'),
      ]),
    ),
    'reimbursement form (expense ticked)': (
      const ReimbursementFormScreen(),
      steps([tap('op-member'), tap('position-p-amira'), tap('reimb-tx-paper')]),
    ),
    'movement reverse sheet': (
      const MovementDetailScreen(id: 'mv-transfer'),
      tap('mv-reverse'),
    ),
    'add person sheet': (const PeopleScreen(), tap('people-add')),
    'edit person sheet': (
      const PersonProfileScreen(id: 'p-hamza'),
      tap('person-edit'),
    ),
    'confirm shortage sheet': (
      const ReconciliationDetailScreen(id: 'rec-1'),
      tap('rec-confirm-shortage'),
    ),
    'reconciliation shortage (typed)': (
      const ReconciliationFormScreen(location: Location.pettyCash),
      type('rec-counted', '450'),
    ),
  };
  for (final MapEntry(key: name, value: (screen, open)) in sheets.entries) {
    testWidgets(
      '$name: no overflow, no mid-word wrap (all sizes)',
      (tester) => checkAllVariants(
        tester,
        name,
        screen,
        overrides: overrides,
        open: open,
      ),
    );
  }

  // ── Operations (R11) ──
  // V15 / V17: users, approvals, and Home with changes waiting for the VP.
  final roles = <String, (Widget, List<Override>)>{
    'Approvals (VP)': (const ApprovalsScreen(), overrides),
    // V35: the OGX forecast (accepted in GIS, not yet approved), long names, a refund to check.
    'Accepted forecast': (const AcceptedScreen(), overrides),
    'Accepted forecast (left after paying, GIS out of reach)': (
      const AcceptedScreen(),
      overridesFor(
        operations: FakeOperationsApi(
          gisReachable: false,
          acceptedRows: [
            acceptedJson(
              'm1',
              'Mohamed Amine Ben Abdallah El Kefi',
              '2026-11-02T09:00:00.000Z',
              category: 'OGTE',
            ),
          ],
          leftRows: [
            {
              ...acceptedJson(
                'm2',
                'Yasmine Ben Romdhane Trabelsi',
                '2026-09-12T09:00:00.000Z',
              ),
              'leftAcceptedAt': '2026-11-04T09:00:00.000Z',
              'paid': '150.000',
              'needsReview': true,
              'reviewReasons': ['LEFT_ACCEPTED'],
            },
          ],
        ),
      ),
    ),
    // V29: a decision kept on this phone (no buttons, "Waiting to sync").
    'Approvals (decided on this phone)': (
      const ApprovalsScreen(),
      overridesFor(
        planner: plannerOverrides(
          outbox: MemoryOutboxStore()
            ..entries.add(
              OutboxEntry(
                id: 'ma1',
                userId: vp.id,
                method: 'POST',
                path: '/approvals/ap-1/approve',
                entity: 'approval',
                entityId: 'ap-1',
                label: 'Approve: Transfer 25.000 TND UIB → Attijari',
                createdAt: DateTime(2026, 11, 5, 9, 30),
              ),
            ),
        ),
      ),
    ),
    'Approvals (Finance Manager)': (
      const ApprovalsScreen(),
      overridesFor(user: fm),
    ),
    'Home (approvals waiting)': (
      const DashboardScreen(),
      overridesFor(
        reports: FakeReportsApi(
          dashboard: {...dashboardJson(), 'approvalsPending': 12},
        ),
      ),
    ),
  };
  for (final MapEntry(key: name, value: (screen, o)) in roles.entries) {
    testWidgets(
      '$name: no overflow, no mid-word wrap (all sizes)',
      (tester) => checkAllVariants(tester, name, screen, overrides: o),
    );
  }
  // Spec §8, §12, §14.3 and the statistics (2026-11-13).
  final planner = <String, (Widget, List<Override>)>{
    'National Committee year': (const NationalCommitteeScreen(), overrides),
    'National Committee month (VP)': (
      const NcMonthScreen(month: '2026-10'),
      overrides,
    ),
    'National Committee month (FM, waiting)': (
      const NcMonthScreen(month: '2026-10'),
      overridesFor(
        user: fm,
        planner: plannerOverrides(nc: FakeNcApi(waiting: true)),
      ),
    ),
    'National Committee month (viewer)': (
      const NcMonthScreen(month: '2026-10'),
      overridesFor(user: viewer),
    ),
    'To-Do list': (const TodosScreen(), overrides),
    // V29: waiting, refused and conflicting changes, with long titles.
    'To-Do list (changes on this phone)': (
      const TodosScreen(),
      overridesFor(planner: plannerOverrides(outbox: matrixOutbox())),
    ),
    'Changes on this phone': (
      const SyncScreen(),
      overridesFor(planner: plannerOverrides(outbox: matrixOutbox())),
    ),
    'Changes on this phone (all sent)': (const SyncScreen(), overrides),
    // V31: conflicts, as VP Finance (everyone's) and as a Finance Manager (VP decides).
    'Conflicts (VP Finance, waiting)': (
      ConflictsScreen(now: () => DateTime(2026, 11, 15, 18)),
      [
        ...overridesFor(),
        conflictsApiProvider.overrideWithValue(
          FakeConflictsApi([
            conflictJson(
              ownerName: 'Mohamed Amine Ben Abdallah',
              canApply: true,
            ),
            conflictJson(id: 'sc-2', canApply: true),
          ]),
        ),
      ],
    ),
    'Conflicts (Finance Manager, VP decides)': (
      ConflictsScreen(now: () => DateTime(2026, 11, 15, 18)),
      [
        ...overridesFor(user: fm),
        conflictsApiProvider.overrideWithValue(
          FakeConflictsApi([conflictJson(ownerId: fm.id)]),
        ),
      ],
    ),
    'Conflicts (none)': (
      ConflictsScreen(now: () => DateTime(2026, 11, 15, 18)),
      [
        ...overridesFor(),
        conflictsApiProvider.overrideWithValue(FakeConflictsApi(const [])),
      ],
    ),
    // V29 step 4: waiting money changes (never counted), with long texts.
    'transaction list (changes on this phone)': (
      const TransactionsScreen(),
      overridesFor(planner: plannerOverrides(outbox: matrixMoneyOutbox())),
    ),
    'detail (only on this phone)': (
      const TransactionDetailScreen(id: matrixLocalTx),
      overridesFor(planner: plannerOverrides(outbox: matrixMoneyOutbox())),
    ),
    'detail (receipts waiting on this phone)': (
      const TransactionDetailScreen(id: 'draft'),
      overridesFor(
        planner: plannerOverrides(
          outbox: MemoryOutboxStore()
            ..entries.addAll([
              for (final (id, name, mime, state) in [
                (
                  'mr1',
                  'IMG_20261105_093015_taxi_receipt.jpg',
                  'image/jpeg',
                  OutboxState.pending,
                ),
                (
                  'mr2',
                  'Facture_Librairie_Al_Kitab_Novembre_2026.pdf',
                  'application/pdf',
                  OutboxState.refused,
                ),
              ])
                OutboxEntry(
                  id: id,
                  userId: vp.id,
                  method: 'POST',
                  path: '/transactions/draft/attachments',
                  entity: 'attachment',
                  entityId: 'draft',
                  body: {
                    outboxFileKey: {
                      'path': 'mem/$id',
                      'name': name,
                      'mime': mime,
                    },
                  },
                  label: 'Receipt: $name',
                  createdAt: DateTime(2026, 11, 5, 9, 30),
                  state: state,
                  error: state == OutboxState.refused
                      ? 'This file is larger than 10 MB'
                      : null,
                ),
            ]),
        ),
      ),
    ),
    'detail (change refused)': (
      const TransactionDetailScreen(id: 'draft'),
      overridesFor(planner: plannerOverrides(outbox: matrixMoneyOutbox())),
    ),
    'Treasury (changes not counted yet)': (
      const TreasuryScreen(),
      overridesFor(planner: plannerOverrides(outbox: matrixMoneyOutbox())),
    ),
    'Dashboard (Offline badge)': (
      const DashboardScreen(),
      [
        ...overridesFor(),
        networkHealthProvider.overrideWith(
          () => FixedHealth(const NetworkHealth(Reachability.offline)),
        ),
      ],
    ),
    'Dashboard (Waking up badge)': (
      const DashboardScreen(),
      [
        ...overridesFor(),
        networkHealthProvider.overrideWith(
          () =>
              FixedHealth(const NetworkHealth(Reachability.serverUnreachable)),
        ),
      ],
    ),
    'Dashboard (changes not counted yet)': (
      const DashboardScreen(),
      overridesFor(planner: plannerOverrides(outbox: matrixMoneyOutbox())),
    ),
    'outbox bar (needs attention)': (
      const Scaffold(
        body: Column(
          children: [
            Expanded(child: SizedBox()),
            OutboxBar(),
          ],
        ),
      ),
      overridesFor(planner: plannerOverrides(outbox: matrixOutbox())),
    ),
    'To-Do list (empty)': (
      const TodosScreen(),
      overridesFor(planner: plannerOverrides(todos: FakeTodosApi(empty: true))),
    ),
    'Notifications': (const NotificationsScreen(), overrides),
    'Notifications (empty)': (
      const NotificationsScreen(),
      overridesFor(
        planner: plannerOverrides(
          notifications: FakeNotificationsApi(empty: true),
        ),
      ),
    ),
    'Statistics': (const StatisticsScreen(), overrides),
    'Budget': (const BudgetScreen(), overrides),
    'Budget (none yet)': (
      const BudgetScreen(),
      overridesFor(budget: FakeBudgetApi(hasBudget: false)),
    ),
    'Budget import (before a file)': (const BudgetImportScreen(), overrides),
    'Home (budget)': (
      const DashboardScreen(),
      overridesFor(
        reports: FakeReportsApi(
          dashboard: {
            ...dashboardJson(),
            'budget': {
              'semesterId': 's-2026-1',
              'semester': 'Semester 1 2026.27',
              'elapsedPercent': '43',
              'revenue': fig('43750.000', '6300.000', '12100.500'),
              'costs': fig('25587.260', '2394.540', '9600.000'),
              'net': fig('18162.740', '3905.460', '2500.500'),
              'alerts': 1,
              'warnings': 2,
              'topAdvice': null,
            },
          },
        ),
      ),
    ),
    'Home (National Committee and To-Do)': (
      const DashboardScreen(),
      overridesFor(
        reports: FakeReportsApi(
          dashboard: {
            ...dashboardJson(),
            'nationalCommittee': [
              ncMonthJson('2026-09', overdue: true),
              ncMonthJson('2026-10', status: 'PARTIAL', paid: '900.000'),
            ],
            'todos': {'open': 14, 'overdue': 3, 'dueToday': 2},
          },
        ),
      ),
    ),
  };
  for (final MapEntry(key: name, value: (screen, o)) in planner.entries) {
    testWidgets(
      '$name: no overflow, no mid-word wrap (all sizes)',
      (tester) => checkAllVariants(tester, name, screen, overrides: o),
    );
  }
  testWidgets(
    'National Committee payment sheet: no overflow, no mid-word wrap (all sizes)',
    (tester) => checkAllVariants(
      tester,
      'National Committee payment sheet',
      const NcMonthScreen(month: '2026-10'),
      overrides: overrides,
      open: tap('nc-pay'),
    ),
  );
  testWidgets(
    'Budget account sheet: no overflow, no mid-word wrap (all sizes)',
    (tester) => checkAllVariants(
      tester,
      'Budget account sheet',
      const BudgetScreen(),
      overrides: overrides,
      open: tap('budget-account-a-office'),
    ),
  );
  testWidgets(
    'Budget import preview: no overflow, no mid-word wrap (all sizes)',
    (tester) => checkAllVariants(
      tester,
      'Budget import preview',
      const BudgetImportScreen(),
      overrides: overridesFor(budget: FakeBudgetApi(existing: true)),
      open: tap('budget-pick'),
    ),
  );
  testWidgets(
    'To-Do sheet: no overflow, no mid-word wrap (all sizes)',
    (tester) => checkAllVariants(
      tester,
      'To-Do sheet',
      const TodosScreen(),
      overrides: overrides,
      open: tap('todo-add'),
    ),
  );
  testWidgets(
    'user form sheet: no overflow, no mid-word wrap (all sizes)',
    (tester) => checkAllVariants(
      tester,
      'user form sheet',
      const UsersScreen(),
      overrides: overrides,
      open: tap('users-add'),
    ),
  );

  final ops = <String, (Widget, List<Override>)>{
    'Operations list (VP)': (const OperationsScreen(), overrides),
    'Operations list (FM)': (const OperationsScreen(), overridesFor(user: fm)),
    'Operations list (sync off)': (
      const OperationsScreen(),
      overridesFor(operations: FakeOperationsApi(syncEnabled: false)),
    ),
    'Operations list (empty)': (
      const OperationsScreen(),
      overridesFor(operations: FakeOperationsApi(participants: [])),
    ),
    'participant (unpaid)': (const ParticipantScreen(id: 'x-1'), overrides),
    'participant (OGX, slot dates)': (
      const ParticipantScreen(id: 'x-3'),
      overrides,
    ),
    // V9 / V10: a signed contract with its holder, and a payment with a long description.
    'participant (contract holder, payment description)': (
      const ParticipantScreen(id: 'x-8'),
      overridesFor(
        operations: FakeOperationsApi(
          participants: [
            participantJson(
              id: 'x-8',
              paid: '100.000',
              contractSigned: true,
              contractHolder: const {
                'id': 'p-long',
                'fullName': 'Mohamed Amine Ben Abdallah Trabelsi',
              },
              payments: [
                {
                  ...paymentJson(),
                  'description': 'First instalment, paid at the information session in the LC office',
                },
              ],
            ),
          ],
        ),
      ),
    ),
    'participant (OGX re-approved, not reported)': (
      const ParticipantScreen(id: 'x-r'),
      overridesFor(
        operations: FakeOperationsApi(
          participants: [
            participantJson(
              id: 'x-r',
              fullName: 'Test Participant Two With A Very Long Family Name',
              direction: 'OGX',
              category: 'OGV',
              duration: null,
              expected: '200.000',
              reapproved: true,
            ),
          ],
        ),
      ),
    ),
    'participant (OGX unpaid, re-approve button)': (
      const ParticipantScreen(id: 'x-o'),
      overridesFor(
        operations: FakeOperationsApi(
          participants: [
            participantJson(
              id: 'x-o',
              direction: 'OGX',
              category: 'OGV',
              duration: null,
              expected: '200.000',
            ),
          ],
        ),
      ),
    ),
    'participant (to be set, review, FM)': (
      const ParticipantScreen(id: 'x-2'),
      overridesFor(user: fm),
    ),
    'participant (partial, payments)': (
      const ParticipantScreen(id: 'x-9'),
      overridesFor(
        operations: FakeOperationsApi(
          participants: [
            participantJson(
              id: 'x-9',
              fullName: 'Test Participant Two With A Very Long Family Name',
              expected: '12350.500',
              paid: '1100.000',
              payments: [
                paymentJson(
                  amount: '1000.000',
                  method: 'CASH',
                  collectedBy: const {
                    'id': 'p-hamza',
                    'fullName': 'Hamza Gharbi',
                  },
                ),
                paymentJson(
                  id: 'pay-2',
                  amount: '100.000',
                  reversedAt: '2026-11-04T10:00:00.000Z',
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  };
  for (final MapEntry(key: name, value: (screen, o)) in ops.entries) {
    testWidgets(
      '$name: no overflow, no mid-word wrap (all sizes)',
      (tester) => checkAllVariants(tester, name, screen, overrides: o),
    );
  }
  final opsSheets = <String, (Widget, Future<void> Function(WidgetTester))>{
    'operations filters sheet': (
      const OperationsScreen(),
      tap('ops-open-filters'),
    ),
    'record payment sheet (cash)': (
      const ParticipantScreen(id: 'x-1'),
      steps([tap('record-payment'), (t) => tapVisible(t, find.text('Cash'))]),
    ),
    'payment confirm sheet': (
      const ParticipantScreen(id: 'x-1'),
      steps([tap('record-payment'), tap('pay-submit')]),
    ),
    'amount due sheet': (
      const ParticipantScreen(id: 'x-2'),
      tap('set-amount-due'),
    ),
    'reverse payment sheet': (
      const ParticipantScreen(id: 'x-3'),
      tap('reverse-pay-1'),
    ),
    'payment proof sheet': (
      const ParticipantScreen(id: 'x-3'),
      tap('proof-pay-1'),
    ),
    // V11: the GT tab, with its oGTe separator (not a sheet: opened by a tap).
    'Operations list (GT tab, separators)': (
      const OperationsScreen(),
      (t) => tapVisible(t, find.textContaining('oGT')),
    ),
    // V10: who keeps the contract, asked right after "Yes".
    'contract holder picker': (
      const ParticipantScreen(id: 'x-1'),
      (t) => tapVisible(
        t,
        find.descendant(
          of: find.byKey(const Key('contract-signed')),
          matching: find.text('Yes'),
        ),
      ),
    ),
  };
  for (final MapEntry(key: name, value: (screen, open)) in opsSheets.entries) {
    testWidgets(
      '$name: no overflow, no mid-word wrap (all sizes)',
      (tester) => checkAllVariants(
        tester,
        name,
        screen,
        overrides: overrides,
        open: open,
      ),
    );
  }

  // ── Receipts (R3): upload in progress and failed (message + Retry) ──
  final uploads = <String, FakeAttachmentsApi Function()>{
    'receipt upload in progress': StuckAttachmentsApi.new,
    'receipt upload failed': FailingAttachmentsApi.new,
  };
  for (final MapEntry(key: name, value: api) in uploads.entries) {
    testWidgets(
      '$name: no overflow, no mid-word wrap (all sizes)',
      (tester) => checkAllVariants(
        tester,
        name,
        const TransactionDetailScreen(id: 'draft'),
        overrides: overridesFor(attachments: api()),
        open: steps([tap('attachments-add'), tap('pick-camera')]),
      ),
    );
  }

  testWidgets('bottom bar: one-line labels, icons on one line, equal widths', (
    tester,
  ) async {
    for (final v in variants) {
      await pumpVariant(
        tester,
        v,
        Scaffold(
          bottomNavigationBar: Builder(
            builder: (context) => AppNavigationBar(
              destinations: AppShell.destinations(context.l10n),
              selectedIndex: 1,
              onSelected: (_) {},
            ),
          ),
        ),
      );
      expectCleanLayout(tester, v, 'bottom bar');
      final icons = find.byKey(const Key('nav-icon'));
      expect(icons, findsNWidgets(5));
      final ys = {
        for (final e in icons.evaluate())
          tester.getCenter(find.byWidget(e.widget)).dy,
      };
      expect(ys, hasLength(1), reason: 'nav icons misaligned at $v: $ys');
      final widths = {
        for (var i = 0; i < 5; i++)
          tester.getSize(find.byKey(Key('nav-$i'))).width.round(),
      };
      expect(widths, hasLength(1), reason: 'unequal nav items at $v');
      // Short labels; at very large text only the selected one shows.
      expect(find.text('Home'), v.scale >= 1.6 ? findsNothing : findsOneWidget);
      expect(find.text('Transactions'), findsOneWidget);
    }
  });
}
