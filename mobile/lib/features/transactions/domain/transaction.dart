import 'package:decimal/decimal.dart';

import '../../approvals/data/approvals_api.dart';

import '../../../core/money/money.dart';
import '../../../core/offline/outbox.dart';
import '../../../core/widgets/status_chip.dart';
import 'dates.dart';

enum TxType {
  income('INCOME'),
  expense('EXPENSE');

  const TxType(this.apiValue);
  final String apiValue;
  static TxType fromApi(String v) => values.firstWhere((t) => t.apiValue == v);
}

/// Where the money came from / went to. Mirrors `PAYMENT_SOURCES_BY_TYPE` in the backend
/// (`backend/src/transactions/transaction-rules.ts`) and decision D2.
enum PaymentSource {
  bank1('BANK_1'),
  bank2('BANK_2'),
  pettyCash('PETTY_CASH'),
  personalFunds('PERSONAL_FUNDS'),
  memberHeld('MEMBER_HELD'),
  memberAdvance('MEMBER_ADVANCE');

  const PaymentSource(this.apiValue);
  final String apiValue;
  static PaymentSource fromApi(String v) =>
      values.firstWhere((s) => s.apiValue == v);

  static List<PaymentSource> allowedFor(TxType type) => switch (type) {
    TxType.income => const [bank1, bank2, pettyCash, memberHeld],
    TxType.expense => const [
      bank1,
      bank2,
      pettyCash,
      personalFunds,
      memberHeld,
      memberAdvance,
    ],
  };

  /// Bank 1, Bank 2, Petty Cash: an LC treasury location.
  bool get isTreasury => this == bank1 || this == bank2 || this == pettyCash;

  /// A named LC member holds/paid the money, so the member field is needed.
  bool get needsMember => !isTreasury;
}

/// What the form offers (VP decision V1): Bank 1 / Bank 2 / Cash plus an optional member.
/// The backend stores a [PaymentSource]; [sourceFor] mirrors its `sourceFromMethod`
/// (gap analysis §3, decision A14) so the form can preview the money impact.
enum PaymentMethod {
  bank1('BANK_1'),
  bank2('BANK_2'),
  cash('CASH');

  const PaymentMethod(this.apiValue);
  final String apiValue;

  bool get isBank => this != cash;

  /// Every non-bank source (Petty Cash and the member sources) shows as Cash.
  static PaymentMethod? fromSource(PaymentSource? s) => switch (s) {
    null => null,
    PaymentSource.bank1 => bank1,
    PaymentSource.bank2 => bank2,
    _ => cash,
  };

  /// Cash with a member: income -> member holds it; expense -> the member's own money (A14).
  PaymentSource sourceFor(TxType type, {required bool hasMember}) =>
      switch (this) {
        bank1 => PaymentSource.bank1,
        bank2 => PaymentSource.bank2,
        cash when !hasMember => PaymentSource.pettyCash,
        cash =>
          type == TxType.income
              ? PaymentSource.memberHeld
              : PaymentSource.personalFunds,
      };
}

class PersonRef {
  const PersonRef({required this.id, required this.fullName, this.isMember});
  factory PersonRef.fromJson(Map<String, dynamic> j) => PersonRef(
    id: j['id'] as String,
    fullName: j['fullName'] as String,
    isMember: j['type'] == null ? null : j['type'] == 'LC_MEMBER',
  );
  final String id;
  final String fullName;
  final bool? isMember;

  Map<String, dynamic> toJson() => {
    'id': id,
    'fullName': fullName,
    if (isMember != null) 'type': isMember! ? 'LC_MEMBER' : 'OTHER',
  };
}

class UserRef {
  const UserRef({required this.id, required this.fullName});
  factory UserRef.fromJson(Map<String, dynamic> j) =>
      UserRef(id: j['id'] as String, fullName: j['fullName'] as String);
  final String id;
  final String fullName;
}

class AccountRef {
  const AccountRef({
    required this.id,
    required this.name,
    required this.classification,
  });
  factory AccountRef.fromJson(Map<String, dynamic> j) => AccountRef(
    id: j['id'] as String,
    name: j['name'] as String,
    classification: j['classification'] as String,
  );
  final String id;
  final String name;
  final String classification;

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'classification': classification,
  };

  /// Contra-revenue = refund / discount (decision D1).
  bool get isRefund => classification == 'CONTRA_REVENUE';

  static final _lcPrefix = RegExp(r'^LC \|\s*');

  /// "LC | Overhead Costs: (Office)" -> "Office"; "LC | Bank Fees" -> "Bank Fees".
  String get shortName {
    final bare = name.replaceFirst(_lcPrefix, '');
    final i = bare.indexOf(':');
    final s = (i == -1 ? bare : bare.substring(i + 1)).trim();
    return s.replaceAllMapped(RegExp(r'^\((.*)\)$'), (m) => m[1]!);
  }

  /// "LC | Direct Revenue: iGV Partner Fee" -> "Direct Revenue". Null when there is no group.
  String? get groupName {
    final bare = name.replaceFirst(_lcPrefix, '');
    final i = bare.indexOf(':');
    return i == -1 ? null : bare.substring(0, i).trim();
  }
}

class JournalLine {
  const JournalLine({
    required this.account,
    required this.person,
    required this.debit,
    required this.credit,
  });
  factory JournalLine.fromJson(Map<String, dynamic> j) => JournalLine(
    account: j['account'] as String,
    person: j['person'] as String?,
    debit: Money.parse(j['debit']),
    credit: Money.parse(j['credit']),
  );
  final String account;
  final String? person;
  final Decimal debit;
  final Decimal credit;
}

class JournalEntry {
  const JournalEntry({
    required this.id,
    required this.description,
    required this.lines,
    this.reversalReason,
    this.isReversal = false,
  });
  factory JournalEntry.fromJson(Map<String, dynamic> j) => JournalEntry(
    id: j['id'] as String,
    description: j['description'] as String,
    isReversal: j['reversesEntryId'] != null,
    reversalReason: j['reversalReason'] as String?,
    lines: (j['lines'] as List<dynamic>)
        .map((l) => JournalLine.fromJson(l as Map<String, dynamic>))
        .toList(),
  );
  final String id;
  final String description;
  final bool isReversal;
  final String? reversalReason;
  final List<JournalLine> lines;
}

class AuditItem {
  const AuditItem({
    required this.action,
    required this.actor,
    required this.at,
    this.fromStatus,
    this.toStatus,
    this.reason,
  });
  factory AuditItem.fromJson(Map<String, dynamic> j) {
    RecordStatus? status(Object? snapshot) {
      if (snapshot is! Map) return null;
      final v = snapshot['status'];
      return v is String && RecordStatus.values.any((s) => s.apiValue == v)
          ? RecordStatus.fromApi(v)
          : null;
    }

    final after = j['after'];
    return AuditItem(
      action: j['action'] as String,
      actor: j['actor'] == null
          ? null
          : UserRef.fromJson(j['actor'] as Map<String, dynamic>),
      at: DateTime.parse(j['at'] as String).toLocal(),
      fromStatus: status(j['before']),
      toStatus: status(after),
      reason: after is Map ? after['reason'] as String? : null,
    );
  }
  final String action;
  final UserRef? actor;
  final DateTime at;

  /// Status before / after the change, from the audit snapshots (null if unknown).
  final RecordStatus? fromStatus;
  final RecordStatus? toStatus;

  /// The reversal reason (only on `transaction.reversed`).
  final String? reason;
}

/// One record of the manual transaction book (spec §4), as the API returns it.
/// People use the spec's words: income = payer + receivedBy, expense = payee + paidBy.
/// [counterparty] is the payer (income) or payee (expense); [member] is receivedBy / paidBy.
class Transaction {
  /// V17: requests waiting for VP Finance on this record (just sent, or already waiting).
  final List<Approval> approvals;

  const Transaction({
    this.approvals = const [],
    required this.id,
    required this.type,
    required this.amount,
    required this.date,
    required this.account,
    required this.status,
    required this.responsibleUser,
    this.description,
    this.paymentSource,
    this.counterparty,
    this.member,
    this.hasProof = false,
    this.journalEntries = const [],
    this.auditHistory = const [],
    this.updatedAt,
    this.syncState,
  });

  factory Transaction.fromJson(Map<String, dynamic> j) {
    final type = TxType.fromApi(j['type'] as String);
    final income = type == TxType.income;
    PersonRef? person(String key) => j[key] == null
        ? null
        : PersonRef.fromJson(j[key] as Map<String, dynamic>);
    return Transaction(
      approvals: approvalsIn(j),
      id: j['id'] as String,
      type: type,
      amount: Money.parse(j['amount']),
      date: parseApiDate(j['date'] as String),
      account: AccountRef.fromJson(j['account'] as Map<String, dynamic>),
      status: RecordStatus.fromApi(j['status'] as String),
      responsibleUser: UserRef.fromJson(
        j['responsibleUser'] as Map<String, dynamic>,
      ),
      description: j['description'] as String?,
      paymentSource: j['paymentSource'] == null
          ? null
          : PaymentSource.fromApi(j['paymentSource'] as String),
      counterparty: person(income ? 'payer' : 'payee'),
      member: person(income ? 'receivedBy' : 'paidBy'),
      hasProof: j['hasProof'] as bool? ?? false,
      journalEntries: ((j['journalEntries'] as List<dynamic>?) ?? const [])
          .map((e) => JournalEntry.fromJson(e as Map<String, dynamic>))
          .toList(),
      auditHistory: ((j['auditHistory'] as List<dynamic>?) ?? const [])
          .map((e) => AuditItem.fromJson(e as Map<String, dynamic>))
          .toList(),
      updatedAt: j['updatedAt'] as String?,
    );
  }

  /// V29: the record as the phone shows it until the server answers (the API's JSON shape;
  /// no journal: nothing posts on the phone).
  Map<String, dynamic> toPreviewJson() {
    final income = type == TxType.income;
    return {
      'id': id,
      'type': type.apiValue,
      'amount': Money.toApi(amount),
      'date': toApiDate(date),
      'account': account.toJson(),
      'status': status.apiValue,
      'responsibleUser': {
        'id': responsibleUser.id,
        'fullName': responsibleUser.fullName,
      },
      'description': description,
      'paymentSource': paymentSource?.apiValue,
      income ? 'payer' : 'payee': counterparty?.toJson(),
      income ? 'receivedBy' : 'paidBy': member?.toJson(),
      'hasProof': hasProof,
      'updatedAt': updatedAt,
    };
  }

  /// The same record marked as not yet accepted by the server ([s] null: as on the server).
  Transaction withSync(OutboxState? s) => Transaction(
    approvals: approvals,
    id: id,
    type: type,
    amount: amount,
    date: date,
    account: account,
    status: status,
    responsibleUser: responsibleUser,
    description: description,
    paymentSource: paymentSource,
    counterparty: counterparty,
    member: member,
    hasProof: hasProof,
    journalEntries: journalEntries,
    auditHistory: auditHistory,
    updatedAt: updatedAt,
    syncState: s,
  );

  final String id;
  final TxType type;
  final Decimal amount;
  final DateTime date;
  final AccountRef account;
  final RecordStatus status;
  final UserRef responsibleUser;
  final String? description;
  final PaymentSource? paymentSource;
  final PersonRef? counterparty;
  final PersonRef? member;
  final bool hasProof;
  final List<JournalEntry> journalEntries;
  final List<AuditItem> auditHistory;

  /// The server's version, sent back as `If-Match` when editing (V29).
  final String? updatedAt;

  /// V29: a change to it is kept on this phone, not yet accepted by the server.
  final OutboxState? syncState;

  /// Created on this phone and not yet on the server.
  bool get isLocal => isLocalId(id);

  bool get isRefund => type == TxType.income && account.isRefund;

  /// Money in (+) or out (−) of the LC, as the list shows it. Refunds are money out.
  Decimal get signedAmount =>
      type == TxType.income && !isRefund ? amount : -amount;

  /// Only Draft and Pending can be edited (spec §4.4). Done and reversed records are final.
  bool get isEditable =>
      status == RecordStatus.draft || status == RecordStatus.pending;

  bool get isReversed => status == RecordStatus.voided;

  /// Who reversed it, when and why (null unless reversed). The audit log is the source;
  /// the journal's reversal entry is the fallback for the reason.
  Reversal? get reversal {
    if (!isReversed) return null;
    AuditItem? audit;
    for (final a in auditHistory) {
      if (a.action == 'transaction.reversed') audit = a;
    }
    String? journalReason;
    for (final e in journalEntries) {
      if (e.isReversal) journalReason = e.reversalReason;
    }
    return Reversal(
      by: audit?.actor,
      at: audit?.at,
      reason: audit?.reason ?? journalReason,
    );
  }
}

class Reversal {
  const Reversal({this.by, this.at, this.reason});
  final UserRef? by;
  final DateTime? at;
  final String? reason;
}
