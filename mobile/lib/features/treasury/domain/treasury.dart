import 'package:decimal/decimal.dart';

import '../../../core/money/money.dart';
import '../../transactions/domain/transaction.dart';

/// The three LC money locations (spec §6). Petty Cash is a cash box, not a bank account.
enum Location {
  bank1('BANK_1'),
  bank2('BANK_2'),
  pettyCash('PETTY_CASH');

  const Location(this.apiValue);
  final String apiValue;

  bool get isBank => this != pettyCash;

  static Location fromApi(String v) =>
      values.firstWhere((l) => l.apiValue == v);
  static Location? tryApi(Object? v) =>
      v == null ? null : values.where((l) => l.apiValue == v).firstOrNull;
}

/// GET /treasury/balances. Member balances are separate control balances (spec §3.2):
/// [treasuryTotal] is the three locations only.
class TreasuryBalances {
  const TreasuryBalances({
    required this.locations,
    required this.treasuryTotal,
    required this.memberHeldFunds,
    required this.owedToMembers,
    required this.memberAdvances,
    required this.loansPayable,
    required this.correctionsSuspense,
    required this.openingBalanceSet,
  });

  factory TreasuryBalances.fromJson(Map<String, dynamic> j) {
    final locs = j['locations'] as Map<String, dynamic>;
    final opening = (j['openingBalanceSet'] as Map<String, dynamic>?) ?? {};
    return TreasuryBalances(
      locations: {
        for (final l in Location.values) l: Money.parse(locs[l.apiValue]),
      },
      treasuryTotal: Money.parse(j['treasuryTotal']),
      memberHeldFunds: Money.parse(j['memberHeldFunds']),
      owedToMembers: Money.parse(j['owedToMembers']),
      memberAdvances: Money.parse(j['memberAdvances']),
      loansPayable: Money.parse(j['loansPayable']),
      correctionsSuspense: Money.parse(j['correctionsSuspense']),
      openingBalanceSet: {
        for (final l in Location.values) l: opening[l.apiValue] == true,
      },
    );
  }

  final Map<Location, Decimal> locations;
  final Decimal treasuryTotal;
  final Decimal memberHeldFunds;
  final Decimal owedToMembers;
  final Decimal memberAdvances;
  final Decimal loansPayable;
  final Decimal correctionsSuspense;
  final Map<Location, bool> openingBalanceSet;
}

/// The three per-person control balances.
enum MemberBalanceKind { held, owed, advances }

class MemberPosition {
  const MemberPosition(this.person, this.amount);
  factory MemberPosition.fromJson(Map<String, dynamic> j) => MemberPosition(
    PersonRef.fromJson(j['person'] as Map<String, dynamic>),
    Money.parse(j['amount']),
  );
  final PersonRef person;
  final Decimal amount;
}

/// GET /treasury/member-positions: who holds, is owed or has an advance, and how much.
class MemberPositions {
  const MemberPositions(this.byKind);
  factory MemberPositions.fromJson(Map<String, dynamic> j) {
    List<MemberPosition> list(String k) => (j[k] as List<dynamic>? ?? [])
        .map((e) => MemberPosition.fromJson(e as Map<String, dynamic>))
        .toList();
    return MemberPositions({
      MemberBalanceKind.held: list('memberHeldFunds'),
      MemberBalanceKind.owed: list('owedToMembers'),
      MemberBalanceKind.advances: list('memberAdvances'),
    });
  }
  final Map<MemberBalanceKind, List<MemberPosition>> byKind;
  List<MemberPosition> of(MemberBalanceKind k) => byKind[k] ?? const [];
}

/// One expense a member paid personally that is not fully reimbursed yet.
class UnreimbursedExpense {
  const UnreimbursedExpense({
    required this.transactionId,
    required this.date,
    required this.account,
    required this.description,
    required this.amount,
    required this.remaining,
  });
  factory UnreimbursedExpense.fromJson(Map<String, dynamic> j) =>
      UnreimbursedExpense(
        transactionId: j['transactionId'] as String,
        date: DateTime.parse(j['date'] as String),
        account: _name(j['account']),
        description: j['description'] as String?,
        amount: Money.parse(j['amount']),
        remaining: Money.parse(j['remaining']),
      );
  final String transactionId;
  final DateTime date;
  final String account;
  final String? description;
  final Decimal amount;
  final Decimal remaining;
}

String _name(Object? v) => v is Map ? (v['name'] as String? ?? '') : '$v';

/// GET /treasury/members/:id/balances.
class MemberBalances {
  const MemberBalances({
    required this.person,
    required this.memberHeldFunds,
    required this.owedByLc,
    required this.openAdvance,
    required this.unreimbursedExpenses,
  });
  factory MemberBalances.fromJson(Map<String, dynamic> j) => MemberBalances(
    person: PersonRef.fromJson(j['person'] as Map<String, dynamic>),
    memberHeldFunds: Money.parse(j['memberHeldFunds']),
    owedByLc: Money.parse(j['owedByLc']),
    openAdvance: Money.parse(j['openAdvance']),
    unreimbursedExpenses: (j['unreimbursedExpenses'] as List<dynamic>? ?? [])
        .map((e) => UnreimbursedExpense.fromJson(e as Map<String, dynamic>))
        .toList(),
  );
  final PersonRef person;
  final Decimal memberHeldFunds;
  final Decimal owedByLc;
  final Decimal openAdvance;
  final List<UnreimbursedExpense> unreimbursedExpenses;
}

/// Where a ledger line comes from: a transaction, a treasury movement, a reconciliation
/// or an exchange participant's payment (Operations).
enum LedgerSource { transaction, movement, reconciliation, exchange, other }

/// One journal line on a location, with the running balance after it.
class LedgerLine {
  const LedgerLine({
    required this.date,
    required this.description,
    required this.source,
    required this.sourceId,
    required this.isReversal,
    required this.change,
    required this.balance,
    this.participantId,
  });
  factory LedgerLine.fromJson(Map<String, dynamic> j) => LedgerLine(
    date: DateTime.parse(j['date'] as String),
    description: j['description'] as String? ?? '',
    source: switch (j['sourceType']) {
      'FINANCIAL_EVENT' => LedgerSource.transaction,
      'PAYMENT_MOVEMENT' => LedgerSource.movement,
      'RECONCILIATION' => LedgerSource.reconciliation,
      'EXCHANGE_PAYMENT' => LedgerSource.exchange,
      _ => LedgerSource.other,
    },
    sourceId: j['sourceId'] as String?,
    isReversal: j['isReversal'] == true,
    change: Money.parse(j['change']),
    balance: Money.parse(j['balance']),
    participantId: j['participantId'] as String?,
  );
  final DateTime date;
  final String description;
  final LedgerSource source;
  final String? sourceId;
  final bool isReversal;

  /// Positive = money in, negative = money out.
  final Decimal change;
  final Decimal balance;

  /// For an exchange payment: the participant to open (VP §10).
  final String? participantId;
}

/// Movement types (backend `MovementType`).
enum MovementType {
  transfer('TRANSFER'),
  handover('MEMBER_HANDOVER'),
  reimbursement('MEMBER_REIMBURSEMENT'),
  advance('ADVANCE_TO_MEMBER'),
  advanceReturn('ADVANCE_RETURN'),
  deposit('DEPOSIT'),
  withdrawal('WITHDRAWAL'),
  openingBalance('OPENING_BALANCE');

  const MovementType(this.apiValue);
  final String apiValue;
  static MovementType fromApi(String v) =>
      values.firstWhere((t) => t.apiValue == v);
}

/// Why non-revenue money entered or left (backend `MovementNature`).
enum MovementNature { loan, correction }

class Allocation {
  const Allocation(this.transactionId, this.amount);
  final String transactionId;
  final Decimal amount;
}

class MovementAudit {
  const MovementAudit({required this.action, required this.at, this.actor});
  final String action;
  final DateTime at;
  final String? actor;
}

/// A treasury movement (GET /treasury/movements/:id, or the answer of a POST).
class Movement {
  const Movement({
    required this.id,
    required this.type,
    required this.nature,
    required this.amount,
    required this.date,
    required this.from,
    required this.to,
    required this.person,
    required this.description,
    required this.reversed,
    required this.reversedAt,
    required this.allocations,
    required this.createdBy,
    required this.createdAt,
    this.auditHistory = const [],
    this.activity,
  });

  factory Movement.fromJson(Map<String, dynamic> j) => Movement(
    activity: j['activity'] as String?,
    id: j['id'] as String,
    type: MovementType.fromApi(j['type'] as String),
    nature: switch (j['nature']) {
      'LOAN' => MovementNature.loan,
      'CORRECTION' => MovementNature.correction,
      _ => null,
    },
    amount: Money.parse(j['amount']),
    date: DateTime.parse(j['date'] as String),
    from: Location.tryApi(j['fromLocation']),
    to: Location.tryApi(j['toLocation']),
    person: j['person'] == null
        ? null
        : PersonRef.fromJson(j['person'] as Map<String, dynamic>),
    description: j['description'] as String?,
    reversed: j['reversed'] == true,
    reversedAt: j['reversedAt'] == null
        ? null
        : DateTime.parse(j['reversedAt'] as String).toLocal(),
    allocations: [
      for (final a in (j['allocations'] as List<dynamic>? ?? []))
        Allocation(
          (a as Map<String, dynamic>)['transactionId'] as String,
          Money.parse(a['amount']),
        ),
    ],
    createdBy:
        (j['createdBy'] as Map<String, dynamic>?)?['fullName'] as String?,
    createdAt: DateTime.parse(j['createdAt'] as String).toLocal(),
    auditHistory: [
      for (final a in (j['auditHistory'] as List<dynamic>? ?? []))
        MovementAudit(
          action: (a as Map<String, dynamic>)['action'] as String,
          at: DateTime.parse(a['at'] as String).toLocal(),
          actor: (a['actor'] as Map<String, dynamic>?)?['fullName'] as String?,
        ),
    ],
  );

  final String id;
  final MovementType type;

  /// V14: CASH_DEPOSIT, CASH_WITHDRAWAL, BANK_TRANSFER, or the movement type (from the API).
  final String? activity;
  final MovementNature? nature;
  final Decimal amount;
  final DateTime date;
  final Location? from;
  final Location? to;
  final PersonRef? person;
  final String? description;
  final bool reversed;
  final DateTime? reversedAt;
  final List<Allocation> allocations;
  final String? createdBy;
  final DateTime createdAt;
  final List<MovementAudit> auditHistory;
}

enum ReconciliationStatus {
  underInvestigation('UNDER_INVESTIGATION'),
  confirmedShortage('CONFIRMED_SHORTAGE'),
  resolvedNoLoss('RESOLVED_NO_LOSS');

  const ReconciliationStatus(this.apiValue);
  final String apiValue;
  static ReconciliationStatus fromApi(String v) =>
      values.firstWhere((s) => s.apiValue == v);
}

/// A balance check of one location (spec §6.3).
class Reconciliation {
  const Reconciliation({
    required this.id,
    required this.location,
    required this.date,
    required this.expected,
    required this.counted,
    required this.difference,
    required this.explanation,
    required this.status,
    required this.resolution,
    required this.reviewer,
    required this.resolvedAt,
    required this.createdBy,
  });

  factory Reconciliation.fromJson(Map<String, dynamic> j) => Reconciliation(
    id: j['id'] as String,
    location: Location.fromApi(j['location'] as String),
    date: DateTime.parse(j['date'] as String),
    expected: Money.parse(j['expectedBalance']),
    counted: Money.parse(j['countedBalance']),
    difference: Money.parse(j['difference']),
    explanation: j['explanation'] as String?,
    status: ReconciliationStatus.fromApi(j['status'] as String),
    resolution: j['resolution'] as String?,
    reviewer: (j['reviewer'] as Map<String, dynamic>?)?['fullName'] as String?,
    resolvedAt: j['resolvedAt'] == null
        ? null
        : DateTime.parse(j['resolvedAt'] as String).toLocal(),
    createdBy:
        (j['createdBy'] as Map<String, dynamic>?)?['fullName'] as String?,
  );

  final String id;
  final Location location;
  final DateTime date;
  final Decimal expected;
  final Decimal counted;

  /// counted − expected: negative = shortage, positive = surplus.
  final Decimal difference;
  final String? explanation;
  final ReconciliationStatus status;
  final String? resolution;
  final String? reviewer;
  final DateTime? resolvedAt;
  final String? createdBy;

  bool get isShortage => difference < Decimal.zero;
  bool get isOpen => status == ReconciliationStatus.underInvestigation;
}

/// counted − expected (spec §6.3); null while the counted amount is not a valid number.
Decimal? reconciliationDifference(Decimal expected, Decimal? counted) =>
    counted == null ? null : counted - expected;
