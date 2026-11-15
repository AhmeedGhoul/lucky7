import 'package:decimal/decimal.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:finbardo/core/offline/outbox.dart';
import 'package:finbardo/core/offline/outbox_controller.dart';
import 'package:finbardo/features/approvals/data/approvals_api.dart';
import 'package:finbardo/features/auth/domain/user.dart';
import 'package:finbardo/features/profile/data/users_api.dart';

const viewer = User(
  id: 'u-viewer',
  email: 'viewer@test.org',
  fullName: 'Vic Viewer',
  role: Role.viewer,
);

class FakeUsersApi extends UsersApi {
  FakeUsersApi() : super(Dio());
  final created = <Map<String, Object>>[];
  final updated = <(String, Role?, bool?)>[];

  @override
  Future<List<AccountUser>> list() async => [
    AccountUser.fromJson(const {
      'id': 'u-vp',
      'email': 'vp@test.org',
      'fullName': 'Vera VP',
      'role': 'VP_FINANCE',
      'isActive': true,
    }),
    AccountUser.fromJson(const {
      'id': 'u-old',
      'email': 'old@test.org',
      'fullName': 'Omar Old',
      'role': 'VIEWER',
      'isActive': false,
    }),
  ];

  @override
  Future<AccountUser> create({
    required String email,
    required String fullName,
    required Role role,
    required String password,
  }) async {
    created.add({'email': email, 'name': fullName, 'role': role});
    return (await list()).first;
  }

  @override
  Future<AccountUser> update(
    String id, {
    String? fullName,
    Role? role,
    bool? isActive,
  }) async {
    updated.add((id, role, isActive));
    return (await list()).first;
  }
}

class FakeApprovalsApi extends ApprovalsApi {
  FakeApprovalsApi() : super(Dio());
  final approved = <String>[];
  final rejected = <(String, String)>[];
  final cancelled = <String>[];

  /// V33: when set, approving is refused with this message (400), like a bank with no money.
  String? approveRefusal;

  /// V29: the outbox's sender for approval decisions.
  Future<Map<String, dynamic>?> send(OutboxEntry e) async {
    final refusal = approveRefusal;
    if (refusal != null && e.path.endsWith('/approve')) {
      throw DioException(
        requestOptions: RequestOptions(path: e.path),
        type: DioExceptionType.badResponse,
        response: Response(
          requestOptions: RequestOptions(path: e.path),
          statusCode: 400,
          data: {'statusCode': 400, 'message': refusal},
        ),
      );
    }
    final parts = e.path.split('/'); // /approvals/:id/:action
    switch (parts[3]) {
      case 'approve':
        approved.add(parts[2]);
      case 'reject':
        rejected.add((parts[2], e.body!['note'] as String));
      case 'cancel':
        cancelled.add(parts[2]);
    }
    return {'id': parts[2]};
  }

  /// Reads from this fake; decisions go through a phone outbox in memory and reach it at once.
  List<Override> overrides() => [
    approvalsApiProvider.overrideWithValue(this),
    outboxStoreProvider.overrideWithValue(MemoryOutboxStore()),
    outboxTransportProvider.overrideWithValue(send),
  ];

  @override
  Future<List<Approval>> list({ApprovalStatus? status}) async => [
    Approval(
      id: 'ap-1',
      kind: 'TREASURY_OPERATION',
      status: ApprovalStatus.pending,
      summary: 'Transfer 25.000 TND Bank Account 1 → Bank Account 2',
      amount: Decimal.parse('25'),
      requestedBy: 'Farid FM',
      requestedById: 'u-fm',
      createdAt: DateTime(2026, 11, 5, 9),
    ),
    Approval(
      id: 'ap-2',
      kind: 'TRANSACTION_DONE',
      status: ApprovalStatus.rejected,
      summary: 'Mark Done: Expense 40.000 TND · Office',
      amount: Decimal.parse('40'),
      requestedBy: 'Farid FM',
      requestedById: 'u-fm',
      createdAt: DateTime(2026, 11, 4, 9),
      decidedBy: 'Vera VP',
      note: 'No receipt',
    ),
  ];

  @override
  Future<void> approve(String id) async => approved.add(id);

  @override
  Future<void> reject(String id, String note) async => rejected.add((id, note));

  @override
  Future<void> cancel(String id) async => cancelled.add(id);
}
