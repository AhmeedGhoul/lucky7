import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart';
import '../../../core/api/page.dart';
import '../../../core/api/providers.dart';
import '../../transactions/domain/dates.dart';
import '../domain/operations_filters.dart';
import '../domain/participant.dart';

/// What the app sends to record a payment (VP §8). Money as a decimal string.
class PaymentInput {
  const PaymentInput({
    required this.amount,
    required this.date,
    required this.method,
    this.collectedByMemberId,
    this.description,
  });
  final String amount;
  final DateTime date;
  final ExchangePaymentMethod method;

  /// Only with cash; the backend refuses it for banks.
  final String? collectedByMemberId;

  /// Optional free text (V9).
  final String? description;

  Map<String, dynamic> toJson() => {
    'amount': amount,
    'date': toApiDate(date),
    'method': method.apiValue,
    if (method == ExchangePaymentMethod.cash && collectedByMemberId != null)
      'collectedByMemberId': collectedByMemberId,
    if (description != null && description!.trim().isNotEmpty)
      'description': description!.trim(),
  };
}

/// Everything the Operations tab calls (`backend/src/exchange`). Tests use a fake.
class OperationsApi {
  OperationsApi(this._dio);
  final Dio _dio;

  Future<PageResult<ParticipantListItem>> list(
    OperationsFilters f, {
    Object? page,
  }) => guardApi(() async {
    final res = await _dio.get<Map<String, dynamic>>(
      '/exchange/participants',
      queryParameters: {...f.query(), 'page': page ?? 1, 'pageSize': 30},
    );
    return PageResult.fromJson(res.data!, ParticipantListItem.fromJson);
  });

  /// Totals of the filtered list (all pages) and the OGX/ICX counts.
  Future<ParticipantsSummary> summary(OperationsFilters f) =>
      guardApi(() async {
        final res = await _dio.get<Map<String, dynamic>>(
          '/exchange/participants',
          queryParameters: {...f.query(), 'page': 1, 'pageSize': 1},
        );
        return ParticipantsSummary.fromJson(res.data!);
      });

  /// Participants linked to a person (People profile).
  Future<List<ParticipantListItem>> forPerson(String personId) => guardApi(
    () async {
      final res = await _dio.get<Map<String, dynamic>>(
        '/exchange/participants',
        queryParameters: {'personId': personId, 'pageSize': 100},
      );
      return PageResult.fromJson(res.data!, ParticipantListItem.fromJson).items;
    },
  );

  /// V35: the OGX forecast as the server has it (no GIS call).
  Future<AcceptedForecast> accepted() => guardApi(() async {
    final res = await _dio.get<Map<String, dynamic>>('/exchange/accepted');
    return AcceptedForecast.fromJson(res.data!);
  });

  /// V35: asks GIS for the accepted list now (reused within 2 minutes), then answers the forecast.
  Future<AcceptedForecast> refreshAccepted() => guardApi(() async {
    final res = await _dio.post<Map<String, dynamic>>(
      '/exchange/accepted/refresh',
    );
    return AcceptedForecast.fromJson(res.data!);
  });

  Future<ParticipantDetail> get(String id) => guardApi(() async {
    final res = await _dio.get<Map<String, dynamic>>(
      '/exchange/participants/$id',
    );
    return ParticipantDetail.fromJson(res.data!);
  });

  Future<ParticipantDetail> recordPayment(String id, PaymentInput input) =>
      guardApi(() async {
        final res = await _dio.post<Map<String, dynamic>>(
          '/exchange/participants/$id/payments',
          data: input.toJson(),
        );
        return ParticipantDetail.fromJson(res.data!);
      });

  /// True when applied now; false when (Finance Manager, V17) it waits for VP Finance.
  Future<bool> reversePayment(String paymentId, String reason) =>
      guardApi(() async {
        final res = await _dio.post<Map<String, dynamic>>(
          '/exchange/payments/$paymentId/reverse',
          data: {'reason': reason},
        );
        return res.data?['approval'] == null;
      });

  /// VP Finance only (the backend checks it): a new amount due, with a reason.
  Future<void> setAmountDue(String id, String amount, String reason) =>
      guardApi(() async {
        await _dio.patch<dynamic>(
          '/exchange/participants/$id/collection',
          data: {'expectedAmount': amount, 'reason': reason},
        );
      });

  /// Both roles. Null clears it.
  /// True when applied now; false when (Finance Manager, V17) it waits for VP Finance.
  Future<bool> setContractSigned(String id, bool? signed) => guardApi(() async {
    final res = await _dio.patch<Map<String, dynamic>>(
      '/exchange/participants/$id/collection',
      data: {'contractSigned': signed},
    );
    return res.data?['approval'] == null;
  });

  /// V22, OGX only. [reapproved] true: amount due 0 and not counted by the National Committee;
  /// false: undo. [reportedToNc]: the National Committee was told.
  /// True when applied now; false when (Finance Manager, V17) it waits for VP Finance.
  Future<bool> setReapproval(
    String id, {
    bool? reapproved,
    bool? reportedToNc,
  }) => guardApi(() async {
    final res = await _dio.patch<Map<String, dynamic>>(
      '/exchange/participants/$id/reapproval',
      data: {'reapproved': ?reapproved, 'reportedToNc': ?reportedToNc},
    );
    return res.data?['approval'] == null;
  });

  /// Both roles. Who keeps the signed contract (V10); null removes the person.
  Future<bool> setContractHolder(String id, String? personId) =>
      guardApi(() async {
        final res = await _dio.patch<Map<String, dynamic>>(
          '/exchange/participants/$id/collection',
          data: {'contractSigned': true, 'contractHolderId': personId},
        );
        return res.data?['approval'] == null;
      });

  Future<SyncStatus> syncStatus() => guardApi(() async {
    final res = await _dio.get<Map<String, dynamic>>(
      '/exchange/sync-runs',
      queryParameters: {'pageSize': 1},
    );
    return SyncStatus.fromJson(res.data!);
  });

  /// VP Finance only. 409 when the sync is turned off on the server.
  Future<void> syncNow() => guardApi(() async {
    await _dio.post<dynamic>('/exchange/sync');
  });

  /// V13: asks the server to load one month from GIS (both roles). The server skips GIS when
  /// that month was loaded in the last 10 minutes. 409 when the sync is turned off.
  Future<void> loadMonth(DateTime month) => guardApi(() async {
    await _dio.post<dynamic>(
      '/exchange/sync',
      data: {'month': monthKey(month)},
    );
  });

  /// Payments in a date range, for read-only rows in the Transactions list.
  Future<List<ExchangeTxRow>> paymentsBetween(DateTime from, DateTime to) =>
      guardApi(() async {
        final res = await _dio.get<Map<String, dynamic>>(
          '/exchange/payments',
          queryParameters: {
            'dateFrom': toApiDate(from),
            'dateTo': toApiDate(to),
          },
        );
        return [
          for (final e in res.data!['items'] as List<dynamic>)
            ExchangeTxRow.fromJson(e as Map<String, dynamic>),
        ];
      });
}

final operationsApiProvider = Provider<OperationsApi>(
  (ref) => OperationsApi(ref.read(dioProvider)),
);
