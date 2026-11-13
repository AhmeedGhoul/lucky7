import 'package:decimal/decimal.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart';
import '../../../core/api/page.dart';
import '../../../core/api/providers.dart';
import '../../../core/money/money.dart';
import '../../dashboard/domain/dashboard.dart';
import '../domain/pnl.dart';

/// Reports and dashboard calls (`backend/src/reports`, `backend/src/dashboard`). Tests use a fake.
class ReportsApi {
  ReportsApi(this._dio);
  final Dio _dio;

  Future<T> _get<T>(String path, [Map<String, dynamic>? q]) =>
      guardApi(() async {
        final res = await _dio.get<T>(path, queryParameters: q);
        return res.data as T;
      });

  Future<PnlReport> pnl(PnlPeriod period) async => PnlReport.fromJson(
    await _get<Map<String, dynamic>>('/reports/pnl', period.toQuery()),
  );

  /// `/accounts/<id>` or, for "section-REVENUE", `/sections/REVENUE`.
  static String _drill(String id) => id.startsWith(pnlSectionPrefix)
      ? '/reports/pnl/sections/${id.substring(pnlSectionPrefix.length)}/entries'
      : '/reports/pnl/accounts/$id/entries';

  Future<PageResult<PnlEntry>> entries(
    String accountId,
    PnlPeriod period, {
    Object? cursor,
  }) async => PageResult.fromJson(
    await _get<Map<String, dynamic>>(_drill(accountId), {
      ...period.toQuery(),
      'cursor': ?cursor,
    }),
    PnlEntry.fromJson,
  );

  /// The account's total for [period] (the drill-down returns it with every page).
  Future<Decimal> accountTotal(String accountId, PnlPeriod period) async =>
      Money.parse(
        (await _get<Map<String, dynamic>>(_drill(accountId), {
          ...period.toQuery(),
          'limit': '1',
        }))['total'],
      );

  Future<List<Semester>> semesters() async => [
    for (final s in await _get<List<dynamic>>('/semesters'))
      Semester.fromJson(s as Map<String, dynamic>),
  ];

  Future<Dashboard> dashboard() async =>
      Dashboard.fromJson(await _get<Map<String, dynamic>>('/dashboard'));
}

final reportsApiProvider = Provider<ReportsApi>(
  (ref) => ReportsApi(ref.watch(dioProvider)),
);
