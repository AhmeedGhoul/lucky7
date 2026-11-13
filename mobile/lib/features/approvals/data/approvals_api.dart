import 'package:decimal/decimal.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart';
import '../../../core/api/providers.dart';
import '../../../core/money/money.dart';

/// V17: what a Finance Manager asked; VP Finance approves or rejects it.
enum ApprovalStatus {
  pending('PENDING'),
  approved('APPROVED'),
  rejected('REJECTED'),
  cancelled('CANCELLED');

  const ApprovalStatus(this.apiValue);
  final String apiValue;
  static ApprovalStatus fromApi(String v) =>
      values.firstWhere((s) => s.apiValue == v, orElse: () => pending);
}

class Approval {
  const Approval({
    required this.id,
    required this.kind,
    required this.status,
    required this.summary,
    required this.amount,
    required this.requestedBy,
    required this.requestedById,
    required this.createdAt,
    this.decidedBy,
    this.note,
  });

  factory Approval.fromJson(Map<String, dynamic> j) => Approval(
    id: j['id'] as String,
    kind: j['kind'] as String,
    status: ApprovalStatus.fromApi(j['status'] as String),
    summary: j['summary'] as String,
    amount: j['amount'] == null ? null : Money.parse(j['amount']),
    requestedBy:
        (j['requestedBy'] as Map<String, dynamic>?)?['fullName'] as String? ??
        '—',
    requestedById:
        (j['requestedBy'] as Map<String, dynamic>?)?['id'] as String? ?? '',
    createdAt: DateTime.parse(j['createdAt'] as String).toLocal(),
    decidedBy:
        (j['decidedBy'] as Map<String, dynamic>?)?['fullName'] as String?,
    note: j['note'] as String?,
  );

  final String id;
  final String kind;
  final ApprovalStatus status;
  final String summary;
  final Decimal? amount;
  final String requestedBy;
  final String requestedById;
  final DateTime createdAt;
  final String? decidedBy;
  final String? note;
}

/// The waiting requests a write answer or a record carries (`approval` / `pendingApprovals`).
List<Approval> approvalsIn(Map<String, dynamic> j) => [
  if (j['approval'] is Map<String, dynamic>)
    Approval.fromJson(j['approval'] as Map<String, dynamic>),
  for (final a in j['pendingApprovals'] as List<dynamic>? ?? const [])
    Approval.fromJson(a as Map<String, dynamic>),
];

/// `backend/src/approvals`. Listing: VP Finance and viewers see all, a Finance Manager their own.
class ApprovalsApi {
  ApprovalsApi(this._dio);
  final Dio _dio;

  Future<List<Approval>> list({ApprovalStatus? status}) => guardApi(() async {
    final res = await _dio.get<Map<String, dynamic>>(
      '/approvals',
      queryParameters: {'status': ?status?.apiValue},
    );
    return [
      for (final a in res.data!['items'] as List<dynamic>)
        Approval.fromJson(a as Map<String, dynamic>),
    ];
  });

  Future<void> approve(String id) =>
      guardApi(() => _dio.post<dynamic>('/approvals/$id/approve'));

  Future<void> reject(String id, String note) => guardApi(
    () => _dio.post<dynamic>('/approvals/$id/reject', data: {'note': note}),
  );

  Future<void> cancel(String id) =>
      guardApi(() => _dio.post<dynamic>('/approvals/$id/cancel'));
}

final approvalsApiProvider = Provider<ApprovalsApi>(
  (ref) => ApprovalsApi(ref.watch(dioProvider)),
);

/// Waiting (pending) or decided requests.
final approvalsProvider = FutureProvider.autoDispose
    .family<List<Approval>, bool>((ref, waiting) async {
      final all = await ref.watch(approvalsApiProvider).list();
      return [
        for (final a in all)
          if ((a.status == ApprovalStatus.pending) == waiting) a,
      ];
    });
