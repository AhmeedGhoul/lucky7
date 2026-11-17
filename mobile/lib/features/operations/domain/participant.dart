import 'package:decimal/decimal.dart';

import '../../approvals/data/approvals_api.dart';

import '../../../core/money/money.dart';
import '../../transactions/domain/dates.dart';
import '../../transactions/domain/transaction.dart';

/// OGX = outgoing (our members abroad), ICX = incoming (foreigners hosted by the LC).
enum ExchangeDirection {
  ogx('OGX'),
  icx('ICX');

  const ExchangeDirection(this.apiValue);
  final String apiValue;
  static ExchangeDirection fromApi(String v) =>
      values.firstWhere((d) => d.apiValue == v);
}

/// Direction + programme (VP §6).
enum ExchangeCategory {
  ogta('OGTA', 'oGTa'),
  ogte('OGTE', 'oGTe'),
  ogv('OGV', 'oGV'),
  igta('IGTA', 'iGTa'),
  igte('IGTE', 'iGTe'),
  igv('IGV', 'iGV');

  const ExchangeCategory(this.apiValue, this.label);
  final String apiValue;

  /// AIESEC spelling, the same in every language.
  final String label;

  bool get isOutgoing => apiValue.startsWith('O');

  /// GV (oGV, iGV) or GT (oGTa, oGTe, iGTa, iGTe): the tab it is listed under (V11).
  ProgrammeGroup get group =>
      apiValue.endsWith('GV') ? ProgrammeGroup.gv : ProgrammeGroup.gt;
  static ExchangeCategory? tryApi(Object? v) =>
      values.where((c) => c.apiValue == v).firstOrNull;
}

/// The Operations tabs inside OGX / ICX (V11). [unknown]: GIS sent no known programme.
enum ProgrammeGroup {
  gv('GV'),
  gt('GT'),
  unknown('UNKNOWN');

  const ProgrammeGroup(this.apiValue);
  final String apiValue;
}

enum ExchangeDuration {
  short('SHORT'),
  mid('MID'),
  long('LONG');

  const ExchangeDuration(this.apiValue);
  final String apiValue;
  static ExchangeDuration? tryApi(Object? v) =>
      values.where((d) => d.apiValue == v).firstOrNull;
}

/// Computed by the backend from the non-reversed payments, never stored.
enum PaymentStatus {
  toBeSet('TO_BE_SET'),
  unpaid('UNPAID'),
  partial('PARTIAL'),
  paid('PAID'),

  /// V22: a re-approved OGX participant owes nothing.
  reapproved('REAPPROVED');

  const PaymentStatus(this.apiValue);
  final String apiValue;
  static PaymentStatus fromApi(String v) =>
      values.firstWhere((s) => s.apiValue == v);
}

enum ExchangePaymentMethod {
  bank1('BANK_1'),
  bank2('BANK_2'),
  cash('CASH');

  const ExchangePaymentMethod(this.apiValue);
  final String apiValue;
  static ExchangePaymentMethod fromApi(String v) =>
      values.firstWhere((m) => m.apiValue == v);
}

/// Due, paid and outstanding. [expected] and [outstanding] are null while "to be set".
class CollectionAmounts {
  const CollectionAmounts({
    required this.expected,
    required this.paid,
    required this.outstanding,
    required this.status,
  });
  factory CollectionAmounts.fromJson(Map<String, dynamic> j) =>
      CollectionAmounts(
        expected: j['expected'] == null ? null : Money.parse(j['expected']),
        paid: Money.parse(j['paid']),
        outstanding: j['outstanding'] == null
            ? null
            : Money.parse(j['outstanding']),
        status: PaymentStatus.fromApi(j['status'] as String),
      );
  final Decimal? expected;
  final Decimal paid;
  final Decimal? outstanding;
  final PaymentStatus status;
}

/// A row of GET /exchange/participants.
class ParticipantListItem {
  const ParticipantListItem({
    required this.id,
    required this.applicationId,
    required this.fullName,
    required this.direction,
    required this.category,
    required this.duration,
    required this.gisStatus,
    required this.needsReview,
    required this.reviewReasons,
    required this.personId,
    required this.amounts,
    this.reapproved = false,
    this.reportedToNc = false,
    this.accepted = false,
    this.dateAccepted,
    this.gisStage,
  });
  factory ParticipantListItem.fromJson(Map<String, dynamic> j) =>
      ParticipantListItem(
        id: j['id'] as String,
        applicationId: j['applicationId'] as String,
        fullName: j['fullName'] as String,
        direction: ExchangeDirection.fromApi(j['direction'] as String),
        category: ExchangeCategory.tryApi(j['category']),
        duration: ExchangeDuration.tryApi(j['duration']),
        gisStatus: j['gisStatus'] as String,
        needsReview: j['needsReview'] as bool,
        reviewReasons: [
          for (final r in j['reviewReasons'] as List<dynamic>? ?? const [])
            r as String,
        ],
        personId: j['personId'] as String?,
        amounts: CollectionAmounts.fromJson(j),
        reapproved: j['reapproved'] as bool? ?? false,
        reportedToNc: j['reportedToNc'] as bool? ?? false,
        accepted: j['accepted'] as bool? ?? false,
        dateAccepted: j['dateAccepted'] == null
            ? null
            : DateTime.parse(j['dateAccepted'] as String).toLocal(),
        gisStage: j['gisStage'] as String?,
      );
  final String id;
  final String applicationId;
  final String fullName;
  final ExchangeDirection direction;
  final ExchangeCategory? category;
  final ExchangeDuration? duration;
  final String gisStatus;
  final bool needsReview;
  final List<String> reviewReasons;
  final String? personId;
  final CollectionAmounts amounts;

  /// V35: OGX accepted in GIS, not yet approved (the forecast). Same record once approved.
  final bool accepted;

  /// V35: when GIS accepted it (local time): "date marked accepted by host".
  final DateTime? dateAccepted;

  /// V37: GIS's precise step: matched (accepted by host), accepted (EP accepted the offer),
  /// approved_ep_manager (accepted by home).
  final String? gisStage;

  /// V22: re-approved (owes nothing, not counted by the National Committee).
  final bool reapproved;

  /// V22: Finance told the National Committee about the re-approval.
  final bool reportedToNc;

  /// Only an outgoing participant can be marked re-approved.
  bool get canBeReapproved => direction == ExchangeDirection.ogx;
}

class ExchangePayment {
  const ExchangePayment({
    required this.id,
    required this.amount,
    required this.date,
    required this.method,
    required this.collectedBy,
    required this.description,
    required this.reversedAt,
    required this.reversalReason,
    this.attachmentCount = 0,
  });
  factory ExchangePayment.fromJson(Map<String, dynamic> j) => ExchangePayment(
    id: j['id'] as String,
    amount: Money.parse(j['amount']),
    date: parseApiDate(j['date'] as String),
    method: ExchangePaymentMethod.fromApi(j['method'] as String),
    collectedBy: j['collectedByMember'] == null
        ? null
        : PersonRef.fromJson(j['collectedByMember'] as Map<String, dynamic>),
    description: j['description'] as String?,
    reversedAt: j['reversedAt'] == null
        ? null
        : DateTime.parse(j['reversedAt'] as String),
    reversalReason: j['reversalReason'] as String?,
    attachmentCount: j['attachmentCount'] as int? ?? 0,
  );
  final String id;
  final Decimal amount;
  final DateTime date;
  final ExchangePaymentMethod method;
  final PersonRef? collectedBy;
  final String? description;
  final DateTime? reversedAt;
  final String? reversalReason;

  /// Receipts / proof on this payment (add-only: payments are always posted).
  final int attachmentCount;
  bool get isReversed => reversedAt != null;
}

/// GET /exchange/participants/:id. GIS fields are read-only.
class ParticipantDetail {
  const ParticipantDetail({
    required this.item,
    required this.programme,
    required this.homeLc,
    required this.homeMc,
    required this.hostLc,
    required this.opportunityTitle,
    required this.dateApproved,
    required this.dateRealized,
    required this.slotStart,
    required this.slotEnd,
    required this.contractSigned,
    required this.payments,
    this.gisPersonId,
    this.opportunityId,
    this.gisCreatedAt,
    this.experienceEnd,
    this.revenueAccount,
    this.contractHolder,
    this.approvals = const [],
    this.reapprovedAt,
    this.reapprovedBy,
  });
  factory ParticipantDetail.fromJson(Map<String, dynamic> j) {
    final c = j['collection'] as Map<String, dynamic>?;
    final account = c?['revenueAccount'] as Map<String, dynamic>?;
    DateTime? date(Object? v) => v == null ? null : parseApiDate(v as String);
    DateTime? instant(Object? v) =>
        v == null ? null : DateTime.parse(v as String).toLocal();
    return ParticipantDetail(
      item: ParticipantListItem.fromJson(j),
      programme: j['programme'] as String?,
      homeLc: j['homeLc'] as String?,
      homeMc: j['homeMc'] as String?,
      hostLc: j['hostLc'] as String?,
      opportunityTitle: j['opportunityTitle'] as String?,
      dateApproved: instant(j['dateApproved']),
      dateRealized: instant(j['dateRealized']),
      slotStart: date(j['slotStart']),
      slotEnd: date(j['slotEnd']),
      contractSigned: c?['contractSigned'] as bool?,
      payments: [
        for (final p in c?['payments'] as List<dynamic>? ?? const [])
          ExchangePayment.fromJson(p as Map<String, dynamic>),
      ],
      gisPersonId: j['gisPersonId'] as String?,
      opportunityId: j['opportunityId'] as String?,
      gisCreatedAt: instant(j['gisCreatedAt']),
      experienceEnd: date(j['experienceEnd']),
      revenueAccount: account == null ? null : AccountRef.fromJson(account),
      approvals: approvalsIn(j),
      reapprovedAt: instant(c?['reapprovedAt']),
      reapprovedBy:
          (c?['reapprovedBy'] as Map<String, dynamic>?)?['fullName'] as String?,
      contractHolder: c?['contractHolder'] == null
          ? null
          : PersonRef.fromJson(c!['contractHolder'] as Map<String, dynamic>),
    );
  }
  final ParticipantListItem item;
  final String? programme;
  final String? homeLc;
  final String? homeMc;
  final String? hostLc;
  final String? opportunityTitle;
  final DateTime? dateApproved;
  final DateTime? dateRealized;
  final DateTime? slotStart;
  final DateTime? slotEnd;
  final bool? contractSigned;
  final List<ExchangePayment> payments;

  /// GIS "Applicant ID" (VP §4.3, §5.3).
  final String? gisPersonId;
  final String? opportunityId;

  /// When the application was created in GIS.
  final DateTime? gisCreatedAt;

  /// ICX only (VP §5.3).
  final DateTime? experienceEnd;

  /// The P&L account its payments are counted on (A2). Null while the category is unknown.
  final AccountRef? revenueAccount;

  /// Who keeps the signed contract (V10). Only when [contractSigned] is true.
  final PersonRef? contractHolder;

  /// V17: a Finance Manager's payments / contract answers waiting for VP Finance.
  final List<Approval> approvals;

  CollectionAmounts get amounts => item.amounts;

  /// V22: when it was marked re-approved, and by whom.
  final DateTime? reapprovedAt;
  final String? reapprovedBy;

  /// A payment can only be recorded once the amount due is known.
  bool get canRecordPayment =>
      amounts.status == PaymentStatus.unpaid ||
      amounts.status == PaymentStatus.partial;
}

/// Totals of the whole filtered list (not just the loaded page) and the segment counts.
class ParticipantsSummary {
  const ParticipantsSummary({
    required this.expected,
    required this.paid,
    required this.outstanding,
    required this.counts,
    this.programmeCounts = const {},
  });
  factory ParticipantsSummary.fromJson(Map<String, dynamic> j) {
    final s = j['summary'] as Map<String, dynamic>;
    final c = j['counts'] as Map<String, dynamic>;
    final pc = j['programmeCounts'] as Map<String, dynamic>? ?? const {};
    return ParticipantsSummary(
      expected: Money.parse(s['expected']),
      paid: Money.parse(s['paid']),
      outstanding: Money.parse(s['outstanding']),
      counts: {
        for (final d in ExchangeDirection.values) d: c[d.apiValue] as int,
      },
      programmeCounts: {
        for (final g in ProgrammeGroup.values) g: pc[g.apiValue] as int? ?? 0,
      },
    );
  }
  final Decimal expected;
  final Decimal paid;
  final Decimal outstanding;
  final Map<ExchangeDirection, int> counts;

  /// GV / GT / unknown counts inside the selected segment and month (V11).
  final Map<ProgrammeGroup, int> programmeCounts;
}

/// One run of the GIS sync log.
class SyncRun {
  const SyncRun({
    required this.stream,
    required this.status,
    required this.startedAt,
    required this.inserted,
    required this.updated,
    required this.flagged,
  });
  factory SyncRun.fromJson(Map<String, dynamic> j) => SyncRun(
    stream: ExchangeDirection.fromApi(j['stream'] as String),
    status: j['status'] as String,
    startedAt: DateTime.parse(j['startedAt'] as String).toLocal(),
    inserted: j['inserted'] as int? ?? 0,
    updated: j['updated'] as int? ?? 0,
    flagged: j['flagged'] as int? ?? 0,
  );
  final ExchangeDirection stream;
  final String status;
  final DateTime startedAt;
  final int inserted;
  final int updated;
  final int flagged;
  bool get succeeded => status == 'SUCCESS';
}

/// Latest sync and whether the server has the sync turned on.
class SyncStatus {
  const SyncStatus({required this.enabled, required this.latest});
  factory SyncStatus.fromJson(Map<String, dynamic> j) {
    final items = j['items'] as List<dynamic>;
    return SyncStatus(
      enabled: j['syncEnabled'] as bool? ?? false,
      latest: items.isEmpty
          ? null
          : SyncRun.fromJson(items.first as Map<String, dynamic>),
    );
  }
  final bool enabled;
  final SyncRun? latest;
}

/// A row of GET /exchange/payments, shown read-only in the Transactions list.
class ExchangeTxRow {
  const ExchangeTxRow({
    required this.id,
    required this.amount,
    required this.date,
    required this.method,
    required this.reversed,
    required this.participantId,
    required this.participantName,
    required this.category,
  });
  factory ExchangeTxRow.fromJson(Map<String, dynamic> j) {
    final p = j['participant'] as Map<String, dynamic>;
    return ExchangeTxRow(
      id: j['id'] as String,
      amount: Money.parse(j['amount']),
      date: parseApiDate(j['date'] as String),
      method: ExchangePaymentMethod.fromApi(j['method'] as String),
      reversed: j['reversedAt'] != null,
      participantId: p['id'] as String,
      participantName: p['fullName'] as String,
      category: ExchangeCategory.tryApi(p['category']),
    );
  }
  final String id;
  final Decimal amount;
  final DateTime date;
  final ExchangePaymentMethod method;
  final bool reversed;
  final String participantId;
  final String participantName;
  final ExchangeCategory? category;
}

/// V35: the OGX forecast: who GIS shows as accepted (not yet approved), and those who left after
/// paying something (a refund to look at).
class AcceptedForecast {
  const AcceptedForecast({
    required this.accepted,
    required this.left,
    required this.count,
    required this.thisMonth,
    required this.expected,
    required this.paid,
    this.refreshedAt,
  });

  factory AcceptedForecast.fromJson(Map<String, dynamic> j) {
    final s = j['summary'] as Map<String, dynamic>;
    List<ParticipantListItem> list(Object? v) => [
      for (final r in v as List<dynamic>? ?? const [])
        ParticipantListItem.fromJson(r as Map<String, dynamic>),
    ];
    return AcceptedForecast(
      accepted: list(j['accepted']),
      left: list(j['left']),
      count: s['count'] as int? ?? 0,
      thisMonth: s['thisMonth'] as int? ?? 0,
      expected: Money.parse(s['expected']),
      paid: Money.parse(s['paid']),
      refreshedAt: j['refreshedAt'] == null
          ? null
          : DateTime.parse(j['refreshedAt'] as String).toLocal(),
    );
  }

  final List<ParticipantListItem> accepted;
  final List<ParticipantListItem> left;
  final int count;
  final int thisMonth;
  final Decimal expected;
  final Decimal paid;

  /// When GIS was last asked (only on a refresh answer).
  final DateTime? refreshedAt;
}
