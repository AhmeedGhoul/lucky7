import 'package:intl/intl.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/money/money.dart';
import '../../../core/widgets/status_chip.dart';
import '../domain/done_rules.dart';
import '../domain/money_flow.dart';
import '../domain/money_impact.dart';
import '../domain/transaction.dart';

/// UI wording for the transaction book, in one place.
extension TxLabels on AppLocalizations {
  String sourceLabel(PaymentSource s, TxType type, {bool refund = false}) =>
      switch (s) {
        PaymentSource.bank1 => srcBank1,
        PaymentSource.bank2 => srcBank2,
        PaymentSource.pettyCash => srcPettyCash,
        PaymentSource.memberHeld =>
          type == TxType.income && !refund
              ? srcCollectedByMember
              : srcMemberHeld,
        PaymentSource.personalFunds => srcPersonalFunds,
        PaymentSource.memberAdvance => srcMemberAdvance,
      };

  /// The three form choices (VP decision V1).
  String methodLabel(PaymentMethod m) => switch (m) {
    PaymentMethod.bank1 => srcBank1,
    PaymentMethod.bank2 => srcBank2,
    PaymentMethod.cash => srcCash,
  };

  String sourceFieldLabel(TxType type, {required bool refund}) =>
      type == TxType.expense
      ? txPaymentSourceExpense
      : (refund ? txPaymentSourceRefund : txPaymentSourceIncome);

  /// Income: "Who paid" (or "Refunded to", D1). Expense: "Recipient / supplier".
  String counterpartyLabel(TxType type, {required bool refund}) =>
      type == TxType.expense ? txPayee : (refund ? txRefundedTo : txPayer);

  /// Income: "Collected by member". Expense: "Paid by member" (VP decision V1).
  String memberLabel(TxType type, {required bool refund}) =>
      type == TxType.expense
      ? txPaidBy
      : (refund ? txMemberRefundedFrom : txReceivedBy);

  String typeLabel(Transaction t) => t.isRefund
      ? txRefund
      : (t.type == TxType.income ? txTypeIncome : txTypeExpense);

  String impactTarget(ImpactLine l) {
    final who = l.name ?? aMember;
    return switch (l.target) {
      ImpactTarget.location => impLocation(
        sourceLabel(l.source!, TxType.expense),
      ),
      ImpactTarget.account => l.name ?? '',
      ImpactTarget.memberHeld => impMemberHeld(who),
      ImpactTarget.memberAdvance => impMemberAdvance(who),
      ImpactTarget.owedToMember => impOwedToMember(who),
    };
  }

  /// "Bank 1 −50.000 TND · Office +50.000 TND"
  String impactText(List<ImpactLine> lines) => lines
      .map((l) => '${impactTarget(l)} ${Money.format(l.delta, signed: true)}')
      .join(' · ');

  /// "Add the recipient / supplier to mark as Done"
  String doneHint(Transaction t, List<DoneField> missing) {
    final refund = t.isRefund;
    String name(DoneField f) => switch (f) {
      DoneField.source => sourceFieldLabel(t.type, refund: refund),
      DoneField.counterparty => counterpartyLabel(t.type, refund: refund),
      DoneField.member => memberLabel(t.type, refund: refund),
    };
    return txDoneMissing(missing.map((f) => name(f).toLowerCase()).join(', '));
  }

  /// "Income · iGV Partner Fee"
  String txScreenTitle(Transaction t) =>
      txTitle(typeLabel(t), t.account.shortName);

  String statusLabel(RecordStatus s) => switch (s) {
    RecordStatus.draft => statusDraft,
    RecordStatus.pending => statusPending,
    RecordStatus.done => statusDone,
    RecordStatus.voided => statusVoided,
  };

  String flowPartyLabel(FlowParty p) => p.isLocation
      ? sourceLabel(p.location!, TxType.expense)
      : (p.name ?? flowNotChosen);

  /// The plain-words line under the flow ("Held for the LC, not yet handed over").
  String? flowNote(MoneyFlow f) {
    final who = f.memberName ?? aMember;
    return switch (f.kind) {
      FlowKind.incomeHeldByMember => flowHeldNote,
      FlowKind.expensePaidPersonally => flowOwesNote(who),
      FlowKind.expenseFromAdvance => flowAdvanceNote(who),
      FlowKind.expenseFromHeld ||
      FlowKind.refundFromHeld => flowHeldSpendNote(who),
      FlowKind.refundFromLocation => flowRefundNote,
      FlowKind.incomeToLocation || FlowKind.expenseFromLocation => null,
    };
  }

  /// One sentence for screen readers ("Amira Ben Salah paid 200.000 TND, held by Aziz Hammami for the LC").
  String flowSemantics(MoneyFlow f, String amount) {
    final from = flowPartyLabel(f.from), to = flowPartyLabel(f.to);
    return switch (f.kind) {
      FlowKind.incomeToLocation => semIncomeToLocation(from, amount, to),
      FlowKind.incomeHeldByMember => semIncomeHeld(from, amount, to),
      FlowKind.expenseFromLocation => semExpenseFromLocation(amount, from, to),
      FlowKind.expensePaidPersonally => semPaidPersonally(from, to, amount),
      FlowKind.expenseFromHeld => semFromHeld(from, to, amount),
      FlowKind.expenseFromAdvance => semFromAdvance(from, to, amount),
      FlowKind.refundFromLocation ||
      FlowKind.refundFromHeld => semRefund(amount, from, to),
    };
  }

  /// A readable timeline title: "Created as Draft", "Draft → Pending", "Reversed · reason".
  String auditEvent(AuditItem a) => switch (a.action) {
    'transaction.created' =>
      a.toStatus == null
          ? auditCreate
          : auditCreatedAs(statusLabel(a.toStatus!)),
    'transaction.status_changed' =>
      a.fromStatus != null && a.toStatus != null
          ? auditStatusFromTo(
              statusLabel(a.fromStatus!),
              statusLabel(a.toStatus!),
            )
          : auditStatus,
    'transaction.updated' => auditEdited,
    'transaction.reversed' =>
      a.reason == null ? auditReverse : auditReversedReason(a.reason!),
    'transaction.responsible_user_changed' => auditResponsibleChanged,
    _ => auditAction(a.action),
  };

  String auditAction(String action) => switch (action) {
    'transaction.created' => auditCreate,
    'transaction.updated' => auditUpdate,
    'transaction.status_changed' => auditStatus,
    'transaction.reversed' => auditReverse,
    _ => auditOther(
      action.replaceFirst('transaction.', '').replaceAll('_', ' '),
    ),
  };
}

String formatDay(DateTime d) => DateFormat('EEE d MMM yyyy').format(d);

/// Compact range: "5 Nov 2026", "1–30 Nov 2026", "28 Oct – 3 Nov 2026",
/// "28 Dec 2026 – 3 Jan 2027".
String formatRange(DateTime from, DateTime to) {
  final full = DateFormat('d MMM yyyy');
  if (from.year == to.year && from.month == to.month && from.day == to.day) {
    return full.format(from);
  }
  if (from.year == to.year && from.month == to.month) {
    return '${from.day}–${full.format(to)}';
  }
  if (from.year == to.year) {
    return '${DateFormat('d MMM').format(from)} – ${full.format(to)}';
  }
  return '${full.format(from)} – ${full.format(to)}';
}

String formatDateTime(DateTime d) => DateFormat('d MMM yyyy, HH:mm').format(d);
