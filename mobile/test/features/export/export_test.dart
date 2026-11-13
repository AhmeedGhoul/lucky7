import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:finbardo/core/l10n/l10n.dart';
import 'package:finbardo/core/theme/app_theme.dart';
import 'package:finbardo/features/export/data/export_api.dart';
import 'package:finbardo/features/export/domain/export_request.dart';
import 'package:finbardo/features/export/presentation/export_screen.dart';
import 'package:finbardo/features/transactions/presentation/transaction_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// Records what was asked; never touches the network or the share sheet.
class FakeExportApi extends ExportApi {
  FakeExportApi() : super(Dio());
  final requests = <ExportRequest>[];
  final shared = <(String, String)>[];

  @override
  Future<(Uint8List, String)> download(ExportRequest r) async {
    requests.add(r);
    return (Uint8List.fromList([1, 2, 3]), 'Lucky7-export.xlsx');
  }

  @override
  Future<void> share(Uint8List bytes, String fileName, String subject) async =>
      shared.add((fileName, subject));
}

Future<FakeExportApi> pumpExport(WidgetTester t) async {
  t.view.physicalSize = const Size(900, 2600);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  final api = FakeExportApi();
  await t.pumpWidget(
    ProviderScope(
      overrides: [
        exportApiProvider.overrideWithValue(api),
        clockProvider.overrideWithValue(() => DateTime(2026, 11, 13, 10)),
      ],
      child: MaterialApp(
        theme: AppTheme.light(),
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        home: const ExportScreen(),
      ),
    ),
  );
  await t.pumpAndSettle();
  return api;
}

Future<void> tapKey(WidgetTester t, String key) async {
  await t.ensureVisible(find.byKey(Key(key)));
  await t.tap(find.byKey(Key(key)));
  await t.pumpAndSettle();
}

void main() {
  group('ExportRequest (pure)', () {
    final today = DateTime(2026, 11, 13);

    test('quick periods', () {
      expect(ExportRequest.rangeOf(ExportPeriod.thisMonth, today), (
        DateTime(2026, 11),
        DateTime(2026, 11, 13),
      ));
      expect(ExportRequest.rangeOf(ExportPeriod.lastMonth, today), (
        DateTime(2026, 10),
        DateTime(2026, 10, 31),
      ));
      expect(ExportRequest.rangeOf(ExportPeriod.lastYear, today), (
        DateTime(2025),
        DateTime(2025, 12, 31),
      ));
      // January: last month is December of the year before.
      expect(
        ExportRequest.rangeOf(ExportPeriod.lastMonth, DateTime(2027, 1, 5)),
        (DateTime(2026, 12), DateTime(2026, 12, 31)),
      );
    });

    test('query: dates always; sections and filters only when chosen', () {
      final r = ExportRequest.initial(today);
      expect(r.toQuery(), {'dateFrom': '2026-11-01', 'dateTo': '2026-11-13'});
      final f = r.copyWith(
        sections: {ExportSection.transactions, ExportSection.pnl},
        type: () => 'EXPENSE',
        location: () => 'BANK_2',
        person: () => ('p-1', 'Demo Person'),
      );
      expect(f.toQuery(), {
        'dateFrom': '2026-11-01',
        'dateTo': '2026-11-13',
        'sections': 'transactions,pnl',
        'type': 'EXPENSE',
        'location': 'BANK_2',
        'personId': 'p-1',
      });
      expect(f.filterCount, 3);
      expect(f.copyWith(person: () => null).personId, isNull);
    });
  });

  group('Export screen', () {
    testWidgets('everything for this month: one tap, then the share sheet', (
      t,
    ) async {
      final api = await pumpExport(t);
      await tapKey(t, 'export-send');
      expect(api.requests.single.toQuery(), {
        'dateFrom': '2026-11-01',
        'dateTo': '2026-11-13',
      });
      expect(api.shared.single.$2, 'Lucky7 export, 1 Nov 2026 to 13 Nov 2026');
      expect(find.text('Excel file ready'), findsOneWidget);
    });

    testWidgets('last month, chosen sections and a filter', (t) async {
      final api = await pumpExport(t);
      await tapKey(t, 'export-period-lastMonth');
      await tapKey(t, 'export-everything');
      await tapKey(t, 'export-sec-pnl');
      await tapKey(t, 'export-sec-summary'); // untick
      await tapKey(t, 'export-type');
      await t.tap(find.text('Income').last);
      await t.pumpAndSettle();
      await tapKey(t, 'export-send');
      expect(api.requests.single.toQuery(), {
        'dateFrom': '2026-10-01',
        'dateTo': '2026-10-31',
        'sections': 'transactions,pnl',
        'type': 'INCOME',
      });
      expect(find.text('Filters · 1 on'), findsOneWidget);
    });
  });
}
