import 'package:decimal/decimal.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart';
import '../../../core/api/page.dart';
import '../../../core/api/providers.dart';
import '../domain/operation.dart';
import '../../../core/money/money.dart';
import '../domain/treasury.dart';
import '../presentation/term_opening_card.dart' show TermStatus;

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

  /// V42: the current term and how each location starts it.
  Future<TermStatus> term() async =>
      TermStatus.fromJson(await _get('/treasury/term'));

  /// V42: VP Finance keeps a location's balance for the new term, or sets a new starting value.
  Future<void> decideTermOpening(
    Location location,
    String mode,
    Decimal? amount,
  ) async {
    await _post('/treasury/term-openings', {
      'location': location.apiValue,
      'mode': mode,
      if (amount != null) 'amount': Money.toApi(amount),
    });
  }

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
      // V41: newest first, like a bank app.
      'order': 'desc',
      'limit': 50,
      'cursor': ?cursor,
    });
    return LocationLedger(
      page: PageResult.fromJson(j, LedgerLine.fromJson),
      openingBalance: j['openingBalance'] as String,
      closingBalance: j['closingBalance'] as String,
    );
  }

  /// V14: every treasury operation, newest first (the activity log).
  Future<PageResult<Movement>> activity({Object? cursor}) async =>
      PageResult.fromJson(
        await _get('/treasury/movements', {'limit': 50, 'cursor': ?cursor}),
        Movement.fromJson,
      );

  Future<Movement> movement(String id) async =>
      Movement.fromJson(await _get('/treasury/movements/$id'));

  /// The recorded movement, or null when (Finance Manager, V17) it was sent to VP Finance.
  Future<Movement?> submit(OperationDraft d) async =>
      _movementOrNull(await _post(d.path, d.toBody()));

  /// True when it was reversed now; false when (Finance Manager, V17) it waits for VP Finance.
  Future<bool> reverseMovement(String id, String reason) async =>
      (await _post('/treasury/movements/$id/reverse', {
        'reason': reason,
      }))['approval'] ==
      null;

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

Movement? _movementOrNull(Map<String, dynamic> j) =>
    j['approval'] != null ? null : Movement.fromJson(j);
