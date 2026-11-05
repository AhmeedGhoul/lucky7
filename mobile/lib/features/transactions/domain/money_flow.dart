import 'money_impact.dart';
import 'transaction.dart';

/// One side of a money flow: a person (payer, payee, member) or an LC location.
class FlowParty {
  const FlowParty.person(this.name) : location = null;
  const FlowParty.location(PaymentSource this.location) : name = null;

  /// Null when the person is not chosen yet.
  final String? name;
  final PaymentSource? location;

  bool get isLocation => location != null;
}

/// What the flow means beyond "from → to".
enum FlowKind {
  /// Income into Bank 1 / Bank 2 / Petty Cash.
  incomeToLocation,

  /// Income a member collected and holds for the LC (not handed over yet).
  incomeHeldByMember,

  /// Expense paid from Bank 1 / Bank 2 / Petty Cash.
  expenseFromLocation,

  /// Expense a member paid with their own money: the LC owes them.
  expensePaidPersonally,

  /// Expense paid from money a member holds for the LC.
  expenseFromHeld,

  /// Expense paid from a member's advance.
  expenseFromAdvance,

  /// Refund / discount paid out of a location.
  refundFromLocation,

  /// Refund paid out of money a member holds.
  refundFromHeld,
}

class MoneyFlow {
  const MoneyFlow({required this.kind, required this.from, required this.to});
  final FlowKind kind;
  final FlowParty from;
  final FlowParty to;

  /// The member involved (holder, payer, advance holder), when there is one.
  String? get memberName => switch (kind) {
    FlowKind.incomeHeldByMember => to.name,
    FlowKind.expensePaidPersonally ||
    FlowKind.expenseFromHeld ||
    FlowKind.expenseFromAdvance ||
    FlowKind.refundFromHeld => from.name,
    _ => null,
  };
}

/// The "from → to" picture of a transaction, derived from its money impact ([impactOf]),
/// so it always says the same thing as the posting. Null when the source is not chosen yet.
MoneyFlow? moneyFlowOf(Transaction t) {
  final impact = impactOf(t);
  if (impact.isEmpty) return null;
  final where = impact.first;
  final counterparty = FlowParty.person(t.counterparty?.fullName);
  final member = FlowParty.person(where.name);
  final location = where.source == null
      ? null
      : FlowParty.location(where.source!);

  if (t.type == TxType.income && !t.isRefund) {
    return switch (where.target) {
      ImpactTarget.memberHeld => MoneyFlow(
        kind: FlowKind.incomeHeldByMember,
        from: counterparty,
        to: member,
      ),
      _ => MoneyFlow(
        kind: FlowKind.incomeToLocation,
        from: counterparty,
        to: location!,
      ),
    };
  }
  if (t.isRefund) {
    return where.target == ImpactTarget.memberHeld
        ? MoneyFlow(
            kind: FlowKind.refundFromHeld,
            from: member,
            to: counterparty,
          )
        : MoneyFlow(
            kind: FlowKind.refundFromLocation,
            from: location!,
            to: counterparty,
          );
  }
  return switch (where.target) {
    ImpactTarget.location => MoneyFlow(
      kind: FlowKind.expenseFromLocation,
      from: location!,
      to: counterparty,
    ),
    ImpactTarget.owedToMember => MoneyFlow(
      kind: FlowKind.expensePaidPersonally,
      from: member,
      to: counterparty,
    ),
    ImpactTarget.memberAdvance => MoneyFlow(
      kind: FlowKind.expenseFromAdvance,
      from: member,
      to: counterparty,
    ),
    _ => MoneyFlow(
      kind: FlowKind.expenseFromHeld,
      from: member,
      to: counterparty,
    ),
  };
}
