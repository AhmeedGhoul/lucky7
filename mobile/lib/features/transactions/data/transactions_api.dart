import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart';
import '../../../core/api/page.dart';
import '../../../core/api/providers.dart';
import '../domain/account_node.dart';
import '../domain/daily_groups.dart';
import '../domain/transaction.dart';
import '../domain/transaction_filters.dart';

/// One page of the list plus the backend's Done-only daily totals for the whole filtered range.
class TransactionPage {
  const TransactionPage(
    this.page,
    this.dailyTotals, [
    this.totals,
    this.pending,
  ]);
  final PageResult<Transaction> page;
  final Map<DateTime, DayTotals> dailyTotals;

  /// Done-only totals of the whole filtered range (backend `totals`), if sent.
  final DayTotals? totals;

  /// V12: Pending reminders of the same filter (never part of [totals]).
  final DayTotals? pending;
}

/// Everything the transaction book calls on the backend. Tests replace it with a fake.
class TransactionsApi {
  TransactionsApi(this._dio);
  final Dio _dio;

  /// [includeExchange]: count exchange payments in the totals (V12), sent exactly when the
  /// list shows them as rows ([showsExchangeRows]).
  Future<TransactionPage> list(
    TransactionFilters f, {
    required int page,
    bool includeExchange = false,
  }) => guardApi(() async {
    final res = await _dio.get<Map<String, dynamic>>(
      '/transactions',
      queryParameters: {
        ...f.toQuery(page: page),
        if (includeExchange) 'includeExchange': 'true',
      },
    );
    final data = res.data!;
    return TransactionPage(
      PageResult.fromJson(data, Transaction.fromJson),
      parseDailyTotals(data['dailyTotals'] as List<dynamic>?),
      data['totals'] is Map<String, dynamic>
          ? DayTotals.fromJson(data['totals'] as Map<String, dynamic>)
          : null,
      data['pending'] is Map<String, dynamic>
          ? DayTotals.fromJson(data['pending'] as Map<String, dynamic>)
          : null,
    );
  });

  Future<Transaction> get(String id) => guardApi(() async {
    final res = await _dio.get<Map<String, dynamic>>('/transactions/$id');
    return Transaction.fromJson(res.data!);
  });

  Future<Transaction> create(Map<String, dynamic> body) => guardApi(() async {
    final res = await _dio.post<Map<String, dynamic>>(
      '/transactions',
      data: body,
    );
    return Transaction.fromJson(res.data!);
  });

  Future<Transaction> update(String id, Map<String, dynamic> body) =>
      guardApi(() async {
        final res = await _dio.patch<Map<String, dynamic>>(
          '/transactions/$id',
          data: body,
        );
        return Transaction.fromJson(res.data!);
      });

  /// The reversed record, or (Finance Manager, V17) the record with its waiting request.
  Future<Transaction> reverse(String id, String reason) => guardApi(() async {
    final res = await _dio.post<Map<String, dynamic>>(
      '/transactions/$id/reverse',
      data: {'reason': reason},
    );
    return Transaction.fromJson(res.data!);
  });

  Future<List<AccountNode>> accounts(TxType? type) => guardApi(() async {
    final res = await _dio.get<Map<String, dynamic>>(
      '/chart-of-accounts',
      queryParameters: {
        if (type != null)
          'direction': type == TxType.income ? 'income' : 'expense',
      },
    );
    return (res.data!['items'] as List<dynamic>)
        .map((e) => AccountNode.fromJson(e as Map<String, dynamic>))
        .toList();
  });

  Future<List<PersonRef>> searchPeople(String q, {bool membersOnly = false}) =>
      guardApi(() async {
        final res = await _dio.get<Map<String, dynamic>>(
          '/people',
          queryParameters: {
            if (q.trim().isNotEmpty) 'q': q.trim(),
            if (membersOnly) 'type': 'LC_MEMBER',
            'isActive': 'true',
            'pageSize': 30,
          },
        );
        return (res.data!['items'] as List<dynamic>)
            .map((e) => PersonRef.fromJson(e as Map<String, dynamic>))
            .toList();
      });

  Future<PersonRef> addPerson(String fullName, {required bool member}) =>
      guardApi(() async {
        final res = await _dio.post<Map<String, dynamic>>(
          '/people',
          data: {
            'fullName': fullName.trim(),
            'type': member ? 'LC_MEMBER' : 'OTHER',
          },
        );
        return PersonRef.fromJson(res.data!);
      });

  /// VP Finance only (the backend refuses Finance Managers).
  Future<List<UserRef>> users() => guardApi(() async {
    final res = await _dio.get<List<dynamic>>('/users');
    return res.data!
        .map((e) => UserRef.fromJson(e as Map<String, dynamic>))
        .toList();
  });
}

final transactionsApiProvider = Provider<TransactionsApi>(
  (ref) => TransactionsApi(ref.watch(dioProvider)),
);
