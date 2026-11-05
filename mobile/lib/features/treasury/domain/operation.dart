import 'package:decimal/decimal.dart';

import '../../../core/money/money.dart';
import '../../transactions/domain/dates.dart';
import '../../transactions/domain/transaction.dart';
import 'treasury.dart';

/// The treasury operations the app can send (spec §5.2–5.4, §6.1–6.2).
enum OperationKind {
  transfer,
  deposit,
  withdrawal,
  handover,
  reimbursement,
  advance,
  advanceReturn,
  openingBalance;

  static OperationKind? tryParse(String? v) =>
      values.where((k) => k.name == v).firstOrNull;
}

/// The real nature of a deposit or withdrawal. Income and expense are NOT here on purpose:
/// they belong in the transaction book (spec §6.2).
enum OperationNature {
  transfer,
  loan,
  loanRepayment,
  correction;

  /// What each operation may choose, exactly as the backend allows.
  static List<OperationNature> allowedFor(OperationKind k) => switch (k) {
    OperationKind.deposit => const [transfer, loan, correction],
    OperationKind.withdrawal => const [transfer, loanRepayment, correction],
    _ => const [],
  };

  String get apiValue => switch (this) {
    transfer => 'TRANSFER',
    loan || loanRepayment => 'LOAN',
    correction => 'CORRECTION',
  };
}

/// One reimbursed expense line: which expense, and how much of it.
class ReimbursedLine {
  const ReimbursedLine(this.expense, this.amount);
  final UnreimbursedExpense expense;
  final Decimal amount;
}

/// One end of a money flow.
sealed class FlowSide {
  const FlowSide();
}

class LocationSide extends FlowSide {
  const LocationSide(this.location);
  final Location location;
}

/// A person's control balance (held funds, owed to them, or their advance).
class PersonSide extends FlowSide {
  const PersonSide(this.person, this.kind);
  final PersonRef person;
  final MemberBalanceKind kind;
}

/// A lender (loan in / repayment out).
class LenderSide extends FlowSide {
  const LenderSide(this.person);
  final PersonRef person;
}

/// Outside the books: corrections (suspense) and opening balances.
class OutsideSide extends FlowSide {
  const OutsideSide({required this.correction});
  final bool correction;
}

/// Everything a form collected; turns into the request body and the confirmation flow.
class OperationDraft {
  const OperationDraft({
    required this.kind,
    required this.amount,
    required this.date,
    this.from,
    this.to,
    this.location,
    this.nature,
    this.counterLocation,
    this.person,
    this.reason,
    this.description,
    this.lines = const [],
  });

  final OperationKind kind;
  final Decimal amount;
  final DateTime date;

  /// Transfer, reimbursement, advance: source. Handover, advance return: destination is [to].
  final Location? from;
  final Location? to;

  /// Deposit / withdrawal / opening balance: the location the money enters or leaves.
  final Location? location;
  final OperationNature? nature;

  /// Deposit / withdrawal with nature transfer: the other LC location.
  final Location? counterLocation;

  /// Member (handover, reimbursement, advance, return) or lender (loan).
  final PersonRef? person;
  final String? reason;
  final String? description;

  /// Reimbursement: the expenses being reimbursed.
  final List<ReimbursedLine> lines;

  bool get _isIn => kind == OperationKind.deposit;

  /// Where the money comes from and goes to.
  (FlowSide, FlowSide) get flow => switch (kind) {
    OperationKind.transfer => (LocationSide(from!), LocationSide(to!)),
    OperationKind.handover => (
      PersonSide(person!, MemberBalanceKind.held),
      LocationSide(to!),
    ),
    OperationKind.reimbursement => (
      LocationSide(from!),
      PersonSide(person!, MemberBalanceKind.owed),
    ),
    OperationKind.advance => (
      LocationSide(from!),
      PersonSide(person!, MemberBalanceKind.advances),
    ),
    OperationKind.advanceReturn => (
      PersonSide(person!, MemberBalanceKind.advances),
      LocationSide(to!),
    ),
    OperationKind.openingBalance => (
      const OutsideSide(correction: false),
      LocationSide(location!),
    ),
    OperationKind.deposit || OperationKind.withdrawal => () {
      final FlowSide other = switch (nature!) {
        OperationNature.transfer => LocationSide(counterLocation!),
        OperationNature.loan ||
        OperationNature.loanRepayment => LenderSide(person!),
        OperationNature.correction => const OutsideSide(correction: true),
      };
      final here = LocationSide(location!);
      return _isIn ? (other, here) : (here, other);
    }(),
  };

  /// Every operation here is a movement of existing money: none touches P&L (spec §6.1).
  bool get affectsPnl => false;

  String get path => switch (kind) {
    OperationKind.transfer => '/treasury/transfers',
    OperationKind.deposit => '/treasury/deposits',
    OperationKind.withdrawal => '/treasury/withdrawals',
    OperationKind.handover => '/treasury/handovers',
    OperationKind.reimbursement => '/treasury/reimbursements',
    OperationKind.advance => '/treasury/advances',
    OperationKind.advanceReturn => '/treasury/advance-returns',
    OperationKind.openingBalance => '/treasury/opening-balances',
  };

  Map<String, dynamic> toBody() {
    final desc = description?.trim();
    final base = <String, dynamic>{
      'date': toApiDate(date),
      if (desc != null && desc.isNotEmpty) 'description': desc,
    };
    if (kind == OperationKind.reimbursement) {
      return {
        ...base,
        'memberId': person!.id,
        'fromLocation': from!.apiValue,
        'expenses': [
          for (final l in lines)
            {
              'transactionId': l.expense.transactionId,
              'amount': Money.toApi(l.amount),
            },
        ],
      };
    }
    base['amount'] = Money.toApi(amount);
    return switch (kind) {
      OperationKind.transfer => {
        ...base,
        'fromLocation': from!.apiValue,
        'toLocation': to!.apiValue,
      },
      OperationKind.handover || OperationKind.advanceReturn => {
        ...base,
        'memberId': person!.id,
        'toLocation': to!.apiValue,
      },
      OperationKind.advance => {
        ...base,
        'memberId': person!.id,
        'fromLocation': from!.apiValue,
      },
      OperationKind.openingBalance => {...base, 'location': location!.apiValue},
      OperationKind.deposit || OperationKind.withdrawal => {
        ...base,
        'location': location!.apiValue,
        'nature': nature!.apiValue,
        if (nature == OperationNature.transfer)
          'counterLocation': counterLocation!.apiValue,
        if (nature == OperationNature.loan ||
            nature == OperationNature.loanRepayment)
          'lenderId': person!.id,
        if (nature == OperationNature.correction) 'reason': reason!.trim(),
      },
      OperationKind.reimbursement => base,
    };
  }
}

/// Sum of the reimbursed lines.
Decimal totalOf(List<ReimbursedLine> lines) =>
    lines.fold(Decimal.zero, (s, l) => s + l.amount);
