import '../../../core/offline/outbox.dart';
import '../../../core/offline/outbox_controller.dart';
import '../../auth/presentation/session_controller.dart';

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
    this.syncState,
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

  /// V29: a decision on it is kept on this phone, not yet sent.
  final OutboxState? syncState;

  Approval withSync(OutboxState? s) => Approval(
    id: id,
    kind: kind,
    status: status,
    summary: summary,
    amount: amount,
    requestedBy: requestedBy,
    requestedById: requestedById,
    createdAt: createdAt,
    decidedBy: decidedBy,
    note: note,
    syncState: s,
  );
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

/// Waiting (pending) or decided requests. V29: a request decided on this phone but not yet sent is
/// marked (its buttons give way to "Waiting to sync").
final approvalsProvider = FutureProvider.autoDispose
    .family<List<Approval>, bool>((ref, waiting) async {
      final all = await ref.watch(approvalsApiProvider).list();
      final outbox = ref.watch(outboxProvider);
      final decided = {
        for (final e in outbox.of(approvalEntity)) e.entityId: e.state,
      };
      return [
        for (final a in all)
          if ((a.status == ApprovalStatus.pending) == waiting)
            decided.containsKey(a.id) ? a.withSync(decided[a.id]) : a,
      ];
    });

const approvalEntity = 'approval';

/// V29: approve, reject and cancel go through the phone's outbox (sent at once when the server
/// answers). The record they apply to changes only when the server accepts the decision.
class ApprovalActions {
  ApprovalActions(this._ref);
  final Ref _ref;

  Future<SubmitResult> _decide(
    Approval a,
    String action,
    String label, [
    Map<String, dynamic>? body,
  ]) => _ref
      .read(outboxProvider.notifier)
      .submit(
        OutboxEntry.create(
          userId: _ref.read(currentUserProvider)!.id,
          method: 'POST',
          path: '/approvals/${a.id}/$action',
          entity: approvalEntity,
          entityId: a.id,
          body: body,
          label: '$label: ${a.summary}',
        ),
      );

  Future<SubmitResult> approve(Approval a) => _decide(a, 'approve', 'Approve');
  Future<SubmitResult> reject(Approval a, String note) =>
      _decide(a, 'reject', 'Reject', {'note': note});
  Future<SubmitResult> cancel(Approval a) =>
      _decide(a, 'cancel', 'Cancel request');
}

final approvalActionsProvider = Provider<ApprovalActions>(ApprovalActions.new);
