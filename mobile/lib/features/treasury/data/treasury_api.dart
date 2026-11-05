import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart';
import '../../../core/api/page.dart';
import '../../../core/api/providers.dart';
import '../domain/operation.dart';
import '../domain/treasury.dart';

/// One page of a location's history, plus its balances.
class LocationLedger {
  const LocationLedger({
    required this.page,
    required this.openingBalance,
    required this.closingBalance,
  });
  final PageResult<LedgerLine> page;
  final String openingBalance;
  final String closingBalance;
}

/// Everything the Treasury tab calls on the backend (`backend/src/treasury`). Tests use a fake.
class TreasuryApi {
  TreasuryApi(this._dio);
  final Dio _dio;

  Future<Map<String, dynamic>> _get(String path, [Map<String, dynamic>? q]) =>
      guardApi(() async {
        final res = await _dio.get<Map<String, dynamic>>(
          path,
          queryParameters: q,
        );
        return res.data!;
      });

  Future<Map<String, dynamic>> _post(String path, Object body) =>
      guardApi(() async {
        final res = await _dio.post<Map<String, dynamic>>(path, data: body);
        return res.data!;
      });

  Future<TreasuryBalances> balances() async =>
      TreasuryBalances.fromJson(await _get('/treasury/balances'));

  Future<MemberPositions> memberPositions() async =>
      MemberPositions.fromJson(await _get('/treasury/member-positions'));

  Future<MemberBalances> memberBalances(String personId) async =>
      MemberBalances.fromJson(
        await _get('/treasury/members/$personId/balances'),
      );

  /// History of one location, oldest first. [allTime] = since the start, else this month.
  Future<LocationLedger> history(
    Location location, {
    required bool allTime,
    Object? cursor,
  }) async {
    final j = await _get('/treasury/locations/${location.apiValue}/movements', {
      if (allTime) 'dateFrom': '2000-01-01' else 'period': 'this_month',
      'limit': 50,
      'cursor': ?cursor,
    });
    return LocationLedger(
      page: PageResult.fromJson(j, LedgerLine.fromJson),
      openingBalance: j['openingBalance'] as String,
      closingBalance: j['closingBalance'] as String,
    );
  }

  Future<Movement> movement(String id) async =>
      Movement.fromJson(await _get('/treasury/movements/$id'));

  Future<Movement> submit(OperationDraft d) async =>
      Movement.fromJson(await _post(d.path, d.toBody()));

  Future<void> reverseMovement(String id, String reason) =>
      _post('/treasury/movements/$id/reverse', {'reason': reason});

  Future<PageResult<Reconciliation>> reconciliations({Object? cursor}) async =>
      PageResult.fromJson(
        await _get('/treasury/reconciliations', {
          'limit': 30,
          'cursor': ?cursor,
        }),
        Reconciliation.fromJson,
      );

  Future<Reconciliation> reconciliation(String id) async =>
      Reconciliation.fromJson(await _get('/treasury/reconciliations/$id'));

  Future<Reconciliation> createReconciliation({
    required Location location,
    required String countedBalance,
    required String date,
    String? explanation,
  }) async => Reconciliation.fromJson(
    await _post('/treasury/reconciliations', {
      'location': location.apiValue,
      'countedBalance': countedBalance,
      'date': date,
      if (explanation != null && explanation.trim().isNotEmpty)
        'explanation': explanation.trim(),
    }),
  );

  /// VP only. Posts the Cash Shortage / Theft loss.
  Future<Reconciliation> confirmShortage(String id, String resolution) async =>
      Reconciliation.fromJson(
        await _post('/treasury/reconciliations/$id/confirm-shortage', {
          'resolution': resolution,
        }),
      );

  /// VP only. Closes the check with no loss.
  Future<Reconciliation> resolve(String id, String resolution) async =>
      Reconciliation.fromJson(
        await _post('/treasury/reconciliations/$id/resolve', {
          'resolution': resolution,
        }),
      );
}

final treasuryApiProvider = Provider<TreasuryApi>(
  (ref) => TreasuryApi(ref.watch(dioProvider)),
);
