import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/money/money.dart';
import '../../../core/offline/outbox.dart';
import '../../../core/offline/outbox_controller.dart';
import '../../auth/presentation/session_controller.dart';
import '../domain/operation.dart';
import '../domain/treasury.dart';

const movementEntity = 'movement';

/// V29: treasury operations (transfer, deposit, withdrawal, handover, reimbursement, advance,
/// advance return) and their reversals go through the phone's outbox. A waiting operation moves no
/// money on the phone: balances stay the server's until it accepts it (an overdraft refused then
/// shows on "Changes on this phone").
class TreasuryActions {
  TreasuryActions(this._ref);
  final Ref _ref;

  OutboxController get _outbox => _ref.read(outboxProvider.notifier);
  String get _me => _ref.read(currentUserProvider)!.id;

  Future<SubmitResult> submit(OperationDraft d) => _outbox.submit(
    OutboxEntry.create(
      userId: _me,
      method: 'POST',
      path: d.path,
      entity: movementEntity,
      body: d.toBody(),
      label: operationLabel(d),
    ),
  );

  Future<SubmitResult> reverse(String movementId, String reason) =>
      _outbox.submit(
        OutboxEntry.create(
          userId: _me,
          method: 'POST',
          path: '/treasury/movements/$movementId/reverse',
          entity: movementEntity,
          entityId: movementId,
          body: {'reason': reason},
          label: 'Reverse treasury operation',
        ),
      );
}

final treasuryActionsProvider = Provider<TreasuryActions>(TreasuryActions.new);

/// "Transfer 200.000 TND: Bank 1 → Bank 2" (shown on "Changes on this phone").
String operationLabel(OperationDraft d) {
  String place(Location l) => switch (l) {
    Location.bank1 => 'Bank 1',
    Location.bank2 => 'Bank 2',
    Location.pettyCash => 'Petty Cash',
  };
  final kind = switch (d.kind) {
    OperationKind.transfer => 'Transfer',
    OperationKind.deposit => 'Deposit',
    OperationKind.withdrawal => 'Withdrawal',
    OperationKind.handover => 'Handover',
    OperationKind.reimbursement => 'Reimbursement',
    OperationKind.advance => 'Advance',
    OperationKind.advanceReturn => 'Advance return',
    OperationKind.openingBalance => 'Opening balance',
  };
  final route = [
    if (d.from != null) place(d.from!),
    if (d.to != null) place(d.to!),
    if (d.from == null && d.to == null && d.location != null)
      place(d.location!),
  ].join(' → ');
  final who = d.person?.fullName;
  return [
    '$kind ${Money.toApi(d.amount)} TND',
    if (route.isNotEmpty) route,
    ?who,
  ].join(' · ');
}
