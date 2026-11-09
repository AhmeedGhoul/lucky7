import 'package:decimal/decimal.dart';
import 'package:dio/dio.dart';
import 'package:finbardo/features/attachments/data/attachments_api.dart';
import 'package:finbardo/features/attachments/domain/attachment.dart';
import 'package:finbardo/core/api/app_exception.dart';
import 'package:finbardo/core/api/page.dart';
import 'package:finbardo/core/l10n/l10n.dart';
import 'package:finbardo/core/theme/app_theme.dart';
import 'package:finbardo/features/auth/domain/user.dart';
import 'package:finbardo/features/auth/presentation/session_controller.dart';
import 'package:finbardo/features/operations/data/operations_api.dart';
import 'package:finbardo/features/operations/domain/operations_filters.dart';
import 'package:finbardo/features/operations/domain/participant.dart';
import 'package:finbardo/features/people/data/people_api.dart';
import 'package:finbardo/features/transactions/data/transactions_api.dart';
import 'package:finbardo/features/transactions/presentation/transaction_providers.dart';
import 'package:finbardo/features/treasury/data/treasury_api.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../attachments/fixtures.dart';
import '../people/fixtures.dart';
import '../transactions/fixtures.dart';
import '../treasury/fixtures.dart';

// Made-up participants only: never real GIS names in tests or screenshots.

Map<String, dynamic> participantJson({
  String id = 'x-1',
  String applicationId = '900001',
  String fullName = 'Test Participant One',
  String direction = 'ICX',
  String? category = 'IGTA',
  String? duration = 'SHORT',
  String? expected = '250.000',
  String paid = '0.000',
  String? status,
  bool needsReview = false,
  List<String> reviewReasons = const [],
  String? personId = 'p-dar',
  bool? contractSigned,
  List<Map<String, dynamic>> payments = const [],
}) {
  final outstanding = expected == null
      ? null
      : (Decimal.parse(expected) - Decimal.parse(paid)).toStringAsFixed(3);
  return {
    'id': id,
    'applicationId': applicationId,
    'fullName': fullName,
    'direction': direction,
    'category': category,
    'duration': duration,
    'gisStatus': 'approved',
    'dateApproved': '2026-11-02T09:00:00.000Z',
    'dateRealized': null,
    'needsReview': needsReview,
    'reviewReasons': reviewReasons,
    'personId': personId,
    'expected': expected,
    'paid': paid,
    'outstanding': outstanding,
    'status':
        status ??
        (expected == null
            ? 'TO_BE_SET'
            : paid == '0.000'
            ? 'UNPAID'
            : paid == expected
            ? 'PAID'
            : 'PARTIAL'),
    'programme': 'GTA',
    'homeLc': 'Some Home LC',
    'homeMc': 'Some Country',
    'hostLc': 'Our LC',
    'opportunityTitle': 'Teaching project in a long-named partner school',
    'slotStart': '2026-12-01',
    'slotEnd': '2027-01-15',
    'collection': {'contractSigned': contractSigned, 'payments': payments},
  };
}

Map<String, dynamic> paymentJson({
  String id = 'pay-1',
  String amount = '100.000',
  String method = 'BANK_1',
  Map<String, dynamic>? collectedBy,
  String? reversedAt,
}) => {
  'id': id,
  'amount': amount,
  'date': '2026-11-03',
  'method': method,
  'collectedByMember': collectedBy,
  'description': null,
  'reversedAt': reversedAt,
  'reversalReason': reversedAt == null ? null : 'Entered twice',
  'attachmentCount': id == 'pay-1' ? 1 : 0,
};

final defaultParticipants = [
  participantJson(),
  participantJson(
    id: 'x-2',
    applicationId: '900002',
    fullName: 'Test Participant Two With A Very Long Family Name',
    category: 'IGV',
    duration: 'LONG',
    expected: null,
    needsReview: true,
    reviewReasons: ['FEE_TO_BE_SET'],
  ),
  participantJson(
    id: 'x-3',
    applicationId: '900003',
    fullName: 'Test Participant Three',
    direction: 'OGX',
    category: 'OGTE',
    duration: 'MID',
    expected: '320.000',
    paid: '100.000',
    payments: [paymentJson()],
  ),
];

class FakeOperationsApi extends OperationsApi {
  FakeOperationsApi({
    List<Map<String, dynamic>>? participants,
    this.syncEnabled = true,
    this.exchangeRows = const [],
    this.reverseError,
  }) : participants = participants ?? defaultParticipants,
       super(Dio());

  final List<Map<String, dynamic>> participants;
  final bool syncEnabled;
  final List<Map<String, dynamic>> exchangeRows;
  final AppException? reverseError;
  final payments = <(String, Map<String, dynamic>)>[];
  final reversals = <(String, String)>[];
  final amountsDue = <(String, String, String)>[];
  final contracts = <(String, bool?)>[];
  int syncs = 0;

  Iterable<Map<String, dynamic>> _match(
    OperationsFilters f, {
    bool dir = true,
  }) => participants.where(
    (p) =>
        (!dir || p['direction'] == f.direction.apiValue) &&
        (f.category == null || p['category'] == f.category!.apiValue) &&
        (f.duration == null || p['duration'] == f.duration!.apiValue) &&
        (f.status == null || p['status'] == f.status!.apiValue) &&
        (!f.needsReview || p['needsReview'] == true) &&
        (f.q.isEmpty ||
            (p['fullName'] as String).toLowerCase().contains(
              f.q.toLowerCase(),
            )),
  );

  @override
  Future<PageResult<ParticipantListItem>> list(
    OperationsFilters f, {
    Object? page,
  }) async {
    final rows = _match(f).map(ParticipantListItem.fromJson).toList();
    return PageResult(items: rows, next: null, total: rows.length);
  }

  @override
  Future<ParticipantsSummary> summary(OperationsFilters f) async {
    final rows = _match(f).toList();
    String sum(String k) => rows
        .map((r) => Decimal.parse((r[k] as String?) ?? '0'))
        .fold(Decimal.zero, (a, b) => a + b)
        .toStringAsFixed(3);
    final all = _match(f, dir: false);
    return ParticipantsSummary.fromJson({
      'summary': {
        'expected': sum('expected'),
        'paid': sum('paid'),
        'outstanding': sum('outstanding'),
      },
      'counts': {
        'OGX': all.where((p) => p['direction'] == 'OGX').length,
        'ICX': all.where((p) => p['direction'] == 'ICX').length,
      },
    });
  }

  @override
  Future<List<ParticipantListItem>> forPerson(String personId) async => [
    for (final p in participants)
      if (p['personId'] == personId) ParticipantListItem.fromJson(p),
  ];

  @override
  Future<ParticipantDetail> get(String id) async =>
      ParticipantDetail.fromJson(participants.firstWhere((p) => p['id'] == id));

  @override
  Future<ParticipantDetail> recordPayment(String id, PaymentInput input) async {
    payments.add((id, input.toJson()));
    return get(id);
  }

  @override
  Future<void> reversePayment(String paymentId, String reason) async {
    reversals.add((paymentId, reason));
    if (reverseError != null) throw reverseError!;
  }

  @override
  Future<void> setAmountDue(String id, String amount, String reason) async =>
      amountsDue.add((id, amount, reason));

  @override
  Future<void> setContractSigned(String id, bool? signed) async =>
      contracts.add((id, signed));

  @override
  Future<SyncStatus> syncStatus() async => SyncStatus.fromJson({
    'syncEnabled': syncEnabled,
    'items': [
      {
        'stream': 'ICX',
        'status': 'SUCCESS',
        'startedAt': '2026-11-05T07:30:00.000Z',
        'inserted': 3,
        'updated': 1,
        'flagged': 1,
      },
    ],
  });

  @override
  Future<void> syncNow() async => syncs++;

  /// An exchange payment row for the Transactions list.
  static ExchangeTxRow row(String id, String date) => ExchangeTxRow.fromJson({
    'id': id,
    'amount': '50.000',
    'date': date,
    'method': 'CASH',
    'reversedAt': null,
    'participant': {
      'id': 'x-1',
      'fullName': 'Test Participant One',
      'direction': 'ICX',
      'category': 'IGTA',
    },
  });

  @override
  Future<List<ExchangeTxRow>> paymentsBetween(
    DateTime from,
    DateTime to,
  ) async => [for (final r in exchangeRows) ExchangeTxRow.fromJson(r)];
}

/// The Operations providers, with fakes for everything the screens touch.
List<Override> operationsOverrides(
  FakeOperationsApi api, {
  User user = fm,
  FakeTransactionsApi? transactions,
}) => [
  operationsApiProvider.overrideWithValue(api),
  peopleApiProvider.overrideWithValue(FakePeopleApi()),
  treasuryApiProvider.overrideWithValue(FakeTreasuryApi()),
  transactionsApiProvider.overrideWithValue(
    transactions ?? FakeTransactionsApi(),
  ),
  currentUserProvider.overrideWithValue(user),
  isVpProvider.overrideWithValue(user.isVp),
  clockProvider.overrideWithValue(() => DateTime(2026, 11, 5, 10)),
  attachmentsApiProvider.overrideWithValue(
    FakeAttachmentsApi(
      files: {
        const ExchangePaymentParent('pay-1'): [
          Attachment.fromJson(
            attachmentJson(
              id: 'pp-1',
              fileName: 'bank-transfer-confirmation-november.pdf',
              mimeType: 'application/pdf',
              canDelete: false,
            ),
          ),
        ],
      },
    ),
  ),
];

/// Pumps [child] at "/" in a minimal router; other routes print "route: /x".
Future<FakeOperationsApi> pumpOps(
  WidgetTester tester,
  Widget child, {
  FakeOperationsApi? api,
  User user = fm,
}) async {
  tester.view.physicalSize = const Size(900, 4000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final fake = api ?? FakeOperationsApi();
  final router = GoRouter(
    routes: [GoRoute(path: '/', builder: (_, _) => child)],
    errorBuilder: (_, s) => Scaffold(body: Text('route: ${s.uri}')),
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    ProviderScope(
      overrides: operationsOverrides(fake, user: user),
      child: MaterialApp.router(
        theme: AppTheme.light(),
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        routerConfig: router,
      ),
    ),
  );
  await tester.pumpAndSettle();
  return fake;
}
