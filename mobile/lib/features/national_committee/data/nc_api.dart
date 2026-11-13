import 'package:decimal/decimal.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart';
import '../../../core/api/providers.dart';
import '../../../core/money/money.dart';
import '../../approvals/data/approvals_api.dart';
import '../../transactions/domain/dates.dart';
import '../../treasury/domain/treasury.dart';

/// Spec §8: what the LC owes the National Committee each month.
enum NcStatus {
  notCalculated('NOT_CALCULATED'),
  unpaid('UNPAID'),
  partial('PARTIAL'),
  paid('PAID');

  const NcStatus(this.apiValue);
  final String apiValue;
  static NcStatus fromApi(Object? v) =>
      values.firstWhere((s) => s.apiValue == v, orElse: () => notCalculated);
}

/// One row of the year table (`GET /national-committee`).
class NcMonth {
  const NcMonth({
    required this.month,
    required this.calculated,
    required this.total,
    required this.paid,
    required this.outstanding,
    required this.status,
    required this.dueDate,
    required this.overdue,
    this.changedSinceCalculation = false,
    this.paymentDates = const [],
    this.unpriced = 0,
  });

  factory NcMonth.fromJson(Map<String, dynamic> j) => NcMonth(
    month: j['month'] as String,
    calculated: j['calculated'] as bool? ?? false,
    total: Money.parse(j['total']),
    paid: Money.parse(j['paid']),
    outstanding: Money.parse(j['outstanding']),
    status: NcStatus.fromApi(j['status']),
    dueDate: parseApiDate(j['dueDate'] as String),
    overdue: j['overdue'] as bool? ?? false,
    changedSinceCalculation: j['changedSinceCalculation'] as bool? ?? false,
    paymentDates: [
      for (final d in j['paymentDates'] as List<dynamic>? ?? const [])
        parseApiDate(d as String),
    ],
    unpriced: j['unpriced'] as int? ?? 0,
  );

  /// "2026-10".
  final String month;
  final bool calculated;
  final Decimal total;
  final Decimal paid;
  final Decimal outstanding;
  final NcStatus status;
  final DateTime dueDate;
  final bool overdue;

  /// GIS counts changed since the month was calculated: recalculate to update.
  final bool changedSinceCalculation;
  final List<DateTime> paymentDates;

  /// Participants that could not be priced (no programme, or an oGT without a duration).
  final int unpriced;

  DateTime get firstDay {
    final p = month.split('-');
    return DateTime(int.parse(p[0]), int.parse(p[1]));
  }
}

/// Count × rate = amount (spec §8.4).
class NcLine {
  const NcLine({
    required this.component,
    required this.duration,
    required this.count,
    required this.rate,
    required this.amount,
  });

  factory NcLine.fromJson(Map<String, dynamic> j) => NcLine(
    component: j['component'] as String,
    duration: j['duration'] as String?,
    count: j['count'] as int,
    rate: Money.parse(j['rate']),
    amount: Money.parse(j['amount']),
  );

  /// FIXED, OGV, OGTA, OGTE, IGV, IGTA, IGTE.
  final String component;

  /// SHORT / MID / LONG for oGTa and oGTe only.
  final String? duration;
  final int count;
  final Decimal rate;
  final Decimal amount;
}

class NcPayment {
  const NcPayment({
    required this.id,
    required this.amount,
    required this.date,
    required this.location,
    required this.createdBy,
    this.description,
    this.reversed = false,
    this.reversalReason,
  });

  factory NcPayment.fromJson(Map<String, dynamic> j) => NcPayment(
    id: j['id'] as String,
    amount: Money.parse(j['amount']),
    date: parseApiDate(j['date'] as String),
    location: Location.fromApi(j['location'] as String),
    createdBy:
        (j['createdBy'] as Map<String, dynamic>?)?['fullName'] as String? ??
        '—',
    description: j['description'] as String?,
    reversed: j['reversedAt'] != null,
    reversalReason: j['reversalReason'] as String?,
  );

  final String id;
  final Decimal amount;
  final DateTime date;
  final Location location;
  final String createdBy;
  final String? description;
  final bool reversed;
  final String? reversalReason;
}

/// One month (`GET /national-committee/:month`).
class NcMonthDetail {
  const NcMonthDetail({
    required this.summary,
    required this.lines,
    required this.liveLines,
    required this.payments,
    this.approvals = const [],
    this.calculatedBy,
  });

  factory NcMonthDetail.fromJson(Map<String, dynamic> j) => NcMonthDetail(
    summary: NcMonth.fromJson(j),
    lines: [
      for (final l in j['lines'] as List<dynamic>? ?? const [])
        NcLine.fromJson(l as Map<String, dynamic>),
    ],
    liveLines: [
      for (final l in j['liveLines'] as List<dynamic>? ?? const [])
        NcLine.fromJson(l as Map<String, dynamic>),
    ],
    payments: [
      for (final p in j['payments'] as List<dynamic>? ?? const [])
        NcPayment.fromJson(p as Map<String, dynamic>),
    ],
    approvals: approvalsIn(j),
    calculatedBy:
        (j['calculatedBy'] as Map<String, dynamic>?)?['fullName'] as String?,
  );

  final NcMonth summary;

  /// As calculated (or, before any calculation, as GIS has them now).
  final List<NcLine> lines;

  /// As GIS has them now.
  final List<NcLine> liveLines;
  final List<NcPayment> payments;

  /// V17: a Finance Manager's payments / reversals waiting for VP Finance.
  final List<Approval> approvals;
  final String? calculatedBy;
}

class NcYear {
  const NcYear({
    required this.year,
    required this.months,
    required this.total,
    required this.paid,
    required this.outstanding,
  });

  factory NcYear.fromJson(Map<String, dynamic> j) {
    final t = j['totals'] as Map<String, dynamic>;
    return NcYear(
      year: j['year'] as int,
      months: [
        for (final m in j['months'] as List<dynamic>)
          NcMonth.fromJson(m as Map<String, dynamic>),
      ],
      total: Money.parse(t['total']),
      paid: Money.parse(t['paid']),
      outstanding: Money.parse(t['outstanding']),
    );
  }

  final int year;

  /// Newest first.
  final List<NcMonth> months;
  final Decimal total;
  final Decimal paid;
  final Decimal outstanding;
}

/// `backend/src/national-committee`.
class NcApi {
  NcApi(this._dio);
  final Dio _dio;

  Future<NcYear> year(int year) => guardApi(() async {
    final res = await _dio.get<Map<String, dynamic>>(
      '/national-committee',
      queryParameters: {'year': year},
    );
    return NcYear.fromJson(res.data!);
  });

  Future<NcMonthDetail> month(String month) => guardApi(() async {
    final res = await _dio.get<Map<String, dynamic>>(
      '/national-committee/$month',
    );
    return NcMonthDetail.fromJson(res.data!);
  });

  Future<NcMonthDetail> calculate(String month) => guardApi(() async {
    final res = await _dio.post<Map<String, dynamic>>(
      '/national-committee/$month/calculate',
    );
    return NcMonthDetail.fromJson(res.data!);
  });

  Future<NcMonthDetail> setDueDate(String month, DateTime dueDate) =>
      guardApi(() async {
        final res = await _dio.patch<Map<String, dynamic>>(
          '/national-committee/$month',
          data: {'dueDate': toApiDate(dueDate)},
        );
        return NcMonthDetail.fromJson(res.data!);
      });

  /// The month after the payment, or (Finance Manager, V17) with the request waiting.
  Future<NcMonthDetail> pay(
    String month, {
    required Decimal amount,
    required DateTime date,
    required Location location,
    String description = '',
  }) => guardApi(() async {
    final res = await _dio.post<Map<String, dynamic>>(
      '/national-committee/$month/payments',
      data: {
        'amount': Money.toApi(amount),
        'date': toApiDate(date),
        'location': location.apiValue,
        if (description.trim().isNotEmpty) 'description': description.trim(),
      },
    );
    return NcMonthDetail.fromJson(res.data!);
  });

  /// True when reversed now; false when (Finance Manager, V17) it waits for VP Finance.
  Future<bool> reverse(String paymentId, String reason) => guardApi(() async {
    final res = await _dio.post<Map<String, dynamic>>(
      '/national-committee/payments/$paymentId/reverse',
      data: {'reason': reason},
    );
    return res.data?['approval'] == null;
  });
}

final ncApiProvider = Provider<NcApi>((ref) => NcApi(ref.watch(dioProvider)));

final ncYearProvider = FutureProvider.autoDispose.family<NcYear, int>(
  (ref, year) => ref.watch(ncApiProvider).year(year),
);

final ncMonthProvider = FutureProvider.autoDispose
    .family<NcMonthDetail, String>(
      (ref, month) => ref.watch(ncApiProvider).month(month),
    );
