import 'package:decimal/decimal.dart';

import '../../../core/money/money.dart';
import '../../transactions/domain/transaction.dart';

enum PersonType {
  member('LC_MEMBER'),
  other('OTHER');

  const PersonType(this.apiValue);
  final String apiValue;
  static PersonType fromApi(Object? v) =>
      values.firstWhere((t) => t.apiValue == v, orElse: () => other);
}

/// The one open balance a list row shows as a badge (the first non-zero, in this order).
enum PersonBadge { holdsLcMoney, hasAdvance, lcOwesThem }

/// Open balances for a list row, computed by the backend from journal lines.
class ListBalances {
  const ListBalances({
    required this.memberHeldFunds,
    required this.advancesOutstanding,
    required this.owedByLc,
  });
  factory ListBalances.fromJson(Map<String, dynamic>? j) => ListBalances(
    memberHeldFunds: Money.parse(j?['memberHeldFunds'] ?? '0'),
    advancesOutstanding: Money.parse(j?['advancesOutstanding'] ?? '0'),
    owedByLc: Money.parse(j?['owedByLc'] ?? '0'),
  );
  final Decimal memberHeldFunds;
  final Decimal advancesOutstanding;
  final Decimal owedByLc;
}

/// A person's profile (spec §5). Read-only balances; never editable here.
class Person {
  const Person({
    required this.id,
    required this.type,
    required this.fullName,
    this.email,
    this.phone,
    this.isActive = true,
    this.balances,
  });
  factory Person.fromJson(Map<String, dynamic> j) => Person(
    id: j['id'] as String,
    type: PersonType.fromApi(j['type']),
    fullName: j['fullName'] as String,
    email: j['email'] as String?,
    phone: j['phone'] as String?,
    isActive: j['isActive'] as bool? ?? true,
    balances: j.containsKey('openBalances')
        ? ListBalances.fromJson(j['openBalances'] as Map<String, dynamic>?)
        : null,
  );

  final String id;
  final PersonType type;
  final String fullName;
  final String? email;
  final String? phone;
  final bool isActive;
  final ListBalances? balances;

  bool get isMember => type == PersonType.member;
  PersonRef get ref =>
      PersonRef(id: id, fullName: fullName, isMember: isMember);

  PersonBadge? get badge {
    final b = balances;
    if (b == null) return null;
    if (b.memberHeldFunds != Decimal.zero) return PersonBadge.holdsLcMoney;
    if (b.advancesOutstanding != Decimal.zero) return PersonBadge.hasAdvance;
    if (b.owedByLc != Decimal.zero) return PersonBadge.lcOwesThem;
    return null;
  }

  /// Section letter for the alphabetical list ("#" for names not starting with a letter).
  String get sectionLetter {
    final t = fullName.trim();
    if (t.isEmpty) return '#';
    final ch = t[0].toUpperCase();
    return RegExp(r'[A-ZÀ-Ý]').hasMatch(ch) ? ch : '#';
  }
}

/// Body for POST/PATCH /people: profile fields only, exactly what the backend DTO allows.
class PersonInput {
  const PersonInput({
    required this.type,
    required this.fullName,
    this.email,
    this.phone,
  });
  final PersonType type;
  final String fullName;
  final String? email;
  final String? phone;

  Map<String, dynamic> toJson() {
    String? blank(String? v) =>
        (v == null || v.trim().isEmpty) ? null : v.trim();
    return {
      'type': type.apiValue,
      'fullName': fullName.trim(),
      'email': blank(email),
      'phone': blank(phone),
    };
  }
}

enum Settlement {
  settled,
  unsettled,
  partial;

  static Settlement fromApi(Object? v) => switch (v) {
    'UNSETTLED' => unsettled,
    'PARTIAL' => partial,
    _ => settled,
  };
  bool get isOpen => this != settled;
}

/// One linked journal entry in a person's history (spec §5.1).
class StatementRow {
  const StatementRow({
    required this.date,
    required this.entryId,
    required this.sourceType,
    required this.sourceId,
    required this.isReversal,
    required this.description,
    required this.kind,
    required this.category,
    required this.amount,
    required this.settlement,
    required this.hasProof,
    this.participantId,
  });
  factory StatementRow.fromJson(Map<String, dynamic> j) => StatementRow(
    date: DateTime.parse(j['date'] as String),
    entryId: j['entryId'] as String,
    sourceType: j['sourceType'] as String,
    sourceId: j['sourceId'] as String,
    isReversal: j['isReversal'] as bool? ?? false,
    description: j['description'] as String? ?? '',
    kind: j['kind'] as String? ?? 'OTHER',
    category: j['category'] as String?,
    amount: Money.parse(j['amount']),
    settlement: Settlement.fromApi(j['settlement']),
    hasProof: j['hasProof'] as bool? ?? false,
    participantId: j['participantId'] as String?,
  );
  final DateTime date;
  final String entryId;
  final String sourceType;
  final String sourceId;
  final bool isReversal;
  final String description;
  final String kind;
  final String? category;
  final Decimal amount;
  final Settlement settlement;
  final bool hasProof;

  /// For an exchange payment: the participant to open (VP §10).
  final String? participantId;

  bool get isTransaction => sourceType == 'FINANCIAL_EVENT';
  bool get isMovement => sourceType == 'PAYMENT_MOVEMENT';
}

/// Spec §5.1: the person's statement. Owed TO the LC and owed BY the LC stay separate
/// numbers — there is deliberately no net balance here.
class PersonStatement {
  const PersonStatement({
    required this.memberHeldFunds,
    required this.advancesOutstanding,
    required this.owedForPersonalExpenses,
    required this.loanOwedByLc,
    required this.paidToLc,
    required this.receivedFromLc,
    required this.paidPersonally,
    required this.history,
  });
  factory PersonStatement.fromJson(Map<String, dynamic> j) {
    final owedBy = j['owedByLc'] as Map<String, dynamic>? ?? const {};
    Decimal total(String k) =>
        Money.parse((j[k] as Map<String, dynamic>?)?['total'] ?? '0');
    return PersonStatement(
      memberHeldFunds: Money.parse(j['memberHeldFunds'] ?? '0'),
      advancesOutstanding: Money.parse(j['advancesOutstanding'] ?? '0'),
      owedForPersonalExpenses: Money.parse(owedBy['personalExpenses'] ?? '0'),
      loanOwedByLc: Money.parse(owedBy['loans'] ?? '0'),
      paidToLc: total('paidToLc'),
      receivedFromLc: total('receivedFromLc'),
      paidPersonally: Money.parse(j['paidPersonally'] ?? '0'),
      history: (j['history'] as List<dynamic>? ?? [])
          .map((e) => StatementRow.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }

  /// Owed to the LC.
  final Decimal memberHeldFunds;
  final Decimal advancesOutstanding;

  /// Owed by the LC.
  final Decimal owedForPersonalExpenses;
  final Decimal loanOwedByLc;

  final Decimal paidToLc;
  final Decimal receivedFromLc;
  final Decimal paidPersonally;
  final List<StatementRow> history;

  bool get allSettled =>
      memberHeldFunds == Decimal.zero &&
      advancesOutstanding == Decimal.zero &&
      owedForPersonalExpenses == Decimal.zero &&
      loanOwedByLc == Decimal.zero;
}
