import 'package:decimal/decimal.dart';

import 'transaction.dart';

/// What a line of the money impact is about.
enum ImpactTarget {
  /// Bank 1 / Bank 2 / Petty Cash ([ImpactLine.source] says which).
  location,

  /// The P&L account ([ImpactLine.name] is its short name).
  account,

  /// Money a member holds for the LC ([ImpactLine.name] = member, may be null).
  memberHeld,

  /// A member's outstanding advance.
  memberAdvance,

  /// What the LC owes a member who paid personally.
  owedToMember,
}

class ImpactLine {
  const ImpactLine(this.target, this.delta, {this.name, this.source});
  final ImpactTarget target;

  /// + the balance goes up, − it goes down.
  final Decimal delta;
  final String? name;
  final PaymentSource? source;

  @override
  String toString() => '$target(${name ?? source}) $delta';
}

/// The money movement a record makes when Done, in plain words (spec §4.5, §9.2).
/// It mirrors the backend posting: Income adds to the location and to revenue; a refund
/// takes money out and adds to the refund account; an Expense takes money from the source
/// and adds to the cost account. Personal funds create a debt to the member.
/// Returns an empty list when the source is not chosen yet.
List<ImpactLine> moneyImpact({
  required TxType type,
  required Decimal amount,
  required AccountRef account,
  required PaymentSource? source,
  String? memberName,
}) {
  if (source == null) return const [];
  final moneyIn = type == TxType.income && !account.isRefund;

  final ImpactLine where = switch (source) {
    PaymentSource.bank1 ||
    PaymentSource.bank2 ||
    PaymentSource.pettyCash => ImpactLine(
      ImpactTarget.location,
      moneyIn ? amount : -amount,
      source: source,
    ),
    PaymentSource.memberHeld => ImpactLine(
      ImpactTarget.memberHeld,
      moneyIn ? amount : -amount,
      name: memberName,
    ),
    PaymentSource.memberAdvance => ImpactLine(
      ImpactTarget.memberAdvance,
      -amount,
      name: memberName,
    ),
    PaymentSource.personalFunds => ImpactLine(
      ImpactTarget.owedToMember,
      amount,
      name: memberName,
    ),
  };
  return [
    where,
    ImpactLine(ImpactTarget.account, amount, name: account.shortName),
  ];
}

List<ImpactLine> impactOf(Transaction t) => moneyImpact(
  type: t.type,
  amount: t.amount,
  account: t.account,
  source: t.paymentSource,
  memberName: t.member?.fullName,
);
