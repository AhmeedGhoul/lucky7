import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:finbardo/core/api/app_exception.dart';
import 'package:finbardo/core/l10n/l10n.dart';
import 'package:finbardo/core/theme/app_theme.dart';
import 'package:finbardo/features/auth/domain/user.dart';
import 'package:finbardo/features/auth/presentation/session_controller.dart';
import 'package:finbardo/features/budget/data/budget_api.dart';
import 'package:finbardo/features/budget/domain/budget.dart';
import 'package:finbardo/features/budget/presentation/budget_import_screen.dart';
import 'package:finbardo/features/transactions/presentation/transaction_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../transactions/fixtures.dart' show vp;

const s1 = 's-2026-1';
const igv = 'a-igv';
const office = 'a-office';

Map<String, dynamic> semesterJson({bool hasBudget = true}) => {
  'semesterId': s1,
  'label': 'Semester 1 2026.27',
  'startDate': '2026-02-01',
  'endDate': '2026-08-31',
  'term': '2026.27',
  'current': true,
  'hasBudget': hasBudget,
  'lines': 4,
  'updatedAt': null,
};

Map<String, String> fig(String p, String s, String a) => {
  'planned': p,
  'plannedToDate': s,
  'actual': a,
};

Map<String, dynamic> reportJson({String? month}) => {
  'month': month,
  'semesterMonths': ['2026-02', '2026-03', '2026-04'],
  'semester': {
    'id': s1,
    'label': 'Semester 1 2026.27',
    'startDate': '2026-02-01',
    'endDate': '2026-08-31',
  },
  'term': '2026.27',
  'sourceFileName': 'Semester 1 budget.xlsx',
  'months': ['2026-02', '2026-03', '2026-04'],
  'elapsedPercent': '43',
  'totals': {
    'revenue': fig('43750.000', '6300.000', '2100.500'),
    'costs': fig('5587.260', '2394.540', '2600.000'),
    'net': fig('38162.740', '3905.460', '-499.500'),
  },
  'accounts': [
    {
      'id': igv,
      'name': 'LC | Direct Revenue: iGV Partner Fee',
      'classification': 'REVENUE',
      ...fig('43750.000', '6300.000', '2100.500'),
      'variance': '-4199.500',
      'execution': '4.8',
      'status': 'BEHIND',
      'monthly': [
        {'month': '2026-02', 'planned': '2100.000', 'actual': '2100.500'},
        {'month': '2026-03', 'planned': '700.000', 'actual': '0.000'},
        {'month': '2026-04', 'planned': '3500.000', 'actual': '0.000'},
      ],
    },
    {
      'id': office,
      'name': 'LC | Overhead Costs: (Office)',
      'classification': 'OVERHEAD',
      ...fig('0.000', '0.000', '2600.000'),
      'variance': '-2600.000',
      'execution': null,
      'status': 'UNPLANNED',
      'monthly': [
        {'month': '2026-02', 'planned': '0.000', 'actual': '2600.000'},
        {'month': '2026-03', 'planned': '0.000', 'actual': '0.000'},
        {'month': '2026-04', 'planned': '0.000', 'actual': '0.000'},
      ],
    },
  ],
  'monthly': [
    {
      'month': '2026-02',
      'plannedRevenue': '2100.000',
      'actualRevenue': '2100.500',
      'plannedCosts': '798.180',
      'actualCosts': '2600.000',
    },
    {
      'month': '2026-03',
      'plannedRevenue': '700.000',
      'actualRevenue': '0.000',
      'plannedCosts': '798.180',
      'actualCosts': '0.000',
    },
    {
      'month': '2026-04',
      'plannedRevenue': '3500.000',
      'actualRevenue': '0.000',
      'plannedCosts': '798.180',
      'actualCosts': '0.000',
    },
  ],
  'advice': [
    {
      'id': 'budget-unplanned-$office',
      'kind': 'BUDGET_UNPLANNED',
      'tone': 'warning',
      'title': 'Spent with no budget: Overhead Costs: (Office)',
      'body': '2600.000 TND spent on an account with nothing planned.',
      'accountId': office,
    },
    {
      'id': 'budget-revenue-low',
      'kind': 'BUDGET_REVENUE_LOW',
      'tone': 'warning',
      'title': 'You did not get the revenue you planned',
      'body': '2100.500 TND received; the plan expected 6300.000 TND by now.',
    },
    {
      'id': 'budget-reached-x',
      'kind': 'BUDGET_REACHED',
      'tone': 'good',
      'title': 'Target reached: oGV Program Fee',
      'body': 'Well done.',
    },
  ],
};

Map<String, dynamic> previewJson({bool existing = false}) => {
  'fileName': 'Semester 1 budget.xlsx',
  'kind': 'xlsx',
  'term': '2026.27',
  'months': ['2026-02', '2026-03'],
  'lines': [
    {
      'accountId': igv,
      'name': 'LC | Direct Revenue: iGV Partner Fee',
      'row': 2,
      'amounts': {'2026-02': '2100.000', '2026-03': '700.000'},
    },
  ],
  'unmatched': [
    {'row': 9, 'name': 'LC | Something unknown'},
  ],
  'ignored': ['LC Revenue'],
  'totals': [
    {
      'month': '2026-02',
      'revenue': '2100.000',
      'costs': '798.180',
      'net': '1301.820',
    },
    {
      'month': '2026-03',
      'revenue': '700.000',
      'costs': '798.180',
      'net': '-98.180',
    },
  ],
  'suggestedSemester': {
    'label': 'Semester 1 2026.27',
    'startDate': '2026-02-01',
    'endDate': '2026-03-31',
  },
  'existingSemester': existing
      ? {
          'id': s1,
          'label': 'Semester 1 2026.27',
          'startDate': '2026-02-01',
          'endDate': '2026-08-31',
          'hasBudget': true,
        }
      : null,
};

/// Answers from memory and records what was asked.
class FakeBudgetApi extends BudgetApi {
  FakeBudgetApi({this.hasBudget = true, this.existing = false, this.saveError})
    : super(Dio());
  final bool hasBudget;
  final bool existing;
  final AppException? saveError;
  final edits = <(String, String, String, String?)>[];
  final previews = <(String, int?)>[];
  final chosenSemesters = <int?>[];
  final saved = <Map<String, dynamic>>[];

  @override
  Future<List<BudgetSemester>> semesters() async => [
    BudgetSemester.fromJson(semesterJson(hasBudget: hasBudget)),
  ];

  final reportMonths = <String?>[];

  @override
  Future<BudgetReport> report(String semesterId, {String? month}) async {
    reportMonths.add(month);
    return BudgetReport.fromJson(reportJson(month: month));
  }

  @override
  Future<BudgetPreview> preview(
    Uint8List bytes,
    String fileName, {
    int? term,
    int? semester,
  }) async {
    previews.add((fileName, term));
    chosenSemesters.add(semester);
    return BudgetPreview.fromJson(previewJson(existing: existing));
  }

  @override
  Future<BudgetReport> save(BudgetPreview preview) async {
    saved.add(preview.toSaveJson());
    if (saveError != null) throw saveError!;
    return BudgetReport.fromJson(reportJson());
  }

  @override
  Future<BudgetReport> edit(
    String semesterId, {
    required String accountId,
    required String month,
    required String amount,
    String? reason,
  }) async {
    edits.add((accountId, month, amount, reason));
    return BudgetReport.fromJson(reportJson());
  }

  @override
  Future<List<BudgetChange>> history(
    String semesterId, {
    String? accountId,
  }) async => [
    BudgetChange.fromJson({
      'account': {'id': office, 'name': 'LC | Overhead Costs: (Office)'},
      'month': '2026-03',
      'oldAmount': '0.000',
      'newAmount': '500.000',
      'reason': 'New printer',
      'source': 'EDIT',
      'changedBy': 'Vera VP',
      'changedAt': '2026-03-02T10:00:00.000Z',
    }),
  ];
}

List<Override> budgetOverrides(FakeBudgetApi api, {User user = vp}) => [
  budgetApiProvider.overrideWithValue(api),
  currentUserProvider.overrideWithValue(user),
  isVpProvider.overrideWithValue(user.isVp),
  clockProvider.overrideWithValue(() => DateTime(2026, 3, 14, 10)),
  budgetFilePickerProvider.overrideWithValue(
    () async => (Uint8List.fromList([1, 2, 3]), 'Semester 1 budget.xlsx'),
  ),
];

/// [child] at "/" in a small router; "/dashboard/budget/import" is the real import screen.
Future<FakeBudgetApi> pumpBudget(
  WidgetTester t,
  Widget child, {
  FakeBudgetApi? api,
  User user = vp,
}) async {
  t.view.physicalSize = const Size(900, 3200);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  final fake = api ?? FakeBudgetApi();
  final router = GoRouter(
    routes: [
      GoRoute(path: '/', builder: (_, _) => child),
      GoRoute(
        path: '/dashboard/budget/import',
        builder: (_, _) => const BudgetImportScreen(),
      ),
    ],
    errorBuilder: (_, s) => Scaffold(body: Text('route: ${s.uri}')),
  );
  addTearDown(router.dispose);
  await t.pumpWidget(
    ProviderScope(
      overrides: budgetOverrides(fake, user: user),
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
  await t.pumpAndSettle();
  return fake;
}
