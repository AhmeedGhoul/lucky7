import 'package:flutter/material.dart';

import '../../../core/config/features.dart';
import '../../../core/l10n/l10n.dart';
import '../../../core/money/money.dart';
import '../domain/operation.dart';
import '../domain/treasury.dart';

/// Icons and words for treasury things. All text comes from the ARB file.
extension LocationVisuals on Location {
  /// Petty Cash is a cash box, never shown with a bank icon.
  IconData get icon => switch (this) {
    Location.bank1 || Location.bank2 => Icons.account_balance_outlined,
    Location.pettyCash => Icons.payments_outlined,
  };
}

extension TreasuryLabels on AppLocalizations {
  String locationName(Location l) => switch (l) {
    Location.bank1 => locBank1,
    Location.bank2 => locBank2,
    Location.pettyCash => locPettyCash,
  };

  String memberKindTitle(MemberBalanceKind k) => switch (k) {
    MemberBalanceKind.held => trHeldTitle,
    MemberBalanceKind.owed => trOwedTitle,
    MemberBalanceKind.advances => trAdvancesTitle,
  };

  String memberKindExplain(MemberBalanceKind k) => switch (k) {
    MemberBalanceKind.held => trHeldExplain,
    MemberBalanceKind.owed => trOwedExplain,
    MemberBalanceKind.advances => trAdvancesExplain,
  };

  String operationTitle(OperationKind k) => switch (k) {
    OperationKind.transfer => opTransfer,
    OperationKind.deposit => opDeposit,
    OperationKind.withdrawal => opWithdrawal,
    OperationKind.handover => opHandover,
    OperationKind.reimbursement => opReimburse,
    OperationKind.advance => opAdvance,
    OperationKind.advanceReturn => opAdvanceReturn,
    OperationKind.openingBalance => opOpeningBalance,
  };

  /// V14: what an operation was, in the Treasury tab's words.
  String activityLabel(Movement m) => switch (m.activity) {
    'CASH_DEPOSIT' => opDeposit,
    'CASH_WITHDRAWAL' => opWithdrawal,
    'BANK_TRANSFER' => opTransfer,
    _ => movementTypeLabel(m.type, m.nature),
  };

  String movementTypeLabel(MovementType t, MovementNature? n) => switch (t) {
    MovementType.transfer => opTransfer,
    MovementType.handover => opHandover,
    MovementType.reimbursement => opReimburse,
    MovementType.advance => opAdvance,
    MovementType.advanceReturn => opAdvanceReturn,
    MovementType.openingBalance => opOpeningBalance,
    MovementType.deposit => switch (n) {
      MovementNature.loan => mvLoanReceived,
      MovementNature.correction => mvCorrectionIn,
      null => opDeposit,
    },
    MovementType.withdrawal => switch (n) {
      MovementNature.loan => mvLoanRepaid,
      MovementNature.correction => mvCorrectionOut,
      null => opWithdrawal,
    },
  };

  String natureLabel(OperationNature n) => switch (n) {
    OperationNature.transfer => natureTransfer,
    OperationNature.loan => natureLoan,
    OperationNature.loanRepayment => natureLoanRepayment,
    OperationNature.correction => natureCorrection,
  };

  String natureHelp(OperationNature n) => switch (n) {
    OperationNature.transfer => natureTransferHelp,
    OperationNature.loan => natureLoanHelp,
    OperationNature.loanRepayment => natureLoanRepaymentHelp,
    OperationNature.correction => natureCorrectionHelp,
  };

  String flowSideName(FlowSide s) => switch (s) {
    LocationSide(:final location) => locationName(location),
    PersonSide(:final person) => person.fullName,
    LenderSide(:final person) => person.fullName,
    OutsideSide(:final correction) =>
      correction ? flowSuspense : flowOpeningEquity,
  };

  /// "450.000 TND moves from Bank Account 1 to Petty Cash." and friends, in plain words.
  String flowSentence(OperationDraft d) {
    final amount = Money.format(d.amount);
    final (from, to) = d.flow;
    return switch (d.kind) {
      OperationKind.transfer => flowTransfer(
        amount,
        flowSideName(from),
        flowSideName(to),
      ),
      OperationKind.handover => flowHandover(
        d.person!.fullName,
        amount,
        flowSideName(to),
      ),
      OperationKind.reimbursement => flowReimburse(
        amount,
        flowSideName(from),
        d.person!.fullName,
      ),
      OperationKind.advance => flowAdvance(
        amount,
        flowSideName(from),
        d.person!.fullName,
      ),
      OperationKind.advanceReturn => flowAdvanceReturn(
        d.person!.fullName,
        amount,
        flowSideName(to),
      ),
      OperationKind.openingBalance => flowOpening(flowSideName(to), amount),
      OperationKind.deposit || OperationKind.withdrawal => switch (d.nature!) {
        OperationNature.transfer => flowTransfer(
          amount,
          flowSideName(from),
          flowSideName(to),
        ),
        OperationNature.loan => flowLoanIn(
          d.person!.fullName,
          amount,
          flowSideName(to),
        ),
        OperationNature.loanRepayment => flowLoanOut(
          amount,
          flowSideName(from),
          d.person!.fullName,
        ),
        OperationNature.correction =>
          d.kind == OperationKind.deposit
              ? flowCorrectionIn(amount, flowSideName(to))
              : flowCorrectionOut(amount, flowSideName(from)),
      },
    };
  }

  /// What changes on the people side, if anything.
  String? flowPersonEffect(OperationDraft d) {
    final amount = Money.format(d.amount);
    final name = d.person?.fullName;
    return switch (d.kind) {
      OperationKind.handover => effectHeldDown(name!, amount),
      OperationKind.reimbursement => effectOwedDown(name!, amount),
      OperationKind.advance => effectAdvanceUp(name!, amount),
      OperationKind.advanceReturn => effectAdvanceDown(name!, amount),
      OperationKind.deposit when d.nature == OperationNature.loan =>
        effectLoanUp(name!, amount),
      OperationKind.withdrawal when d.nature == OperationNature.loanRepayment =>
        effectLoanDown(name!, amount),
      _ => null,
    };
  }

  String reconciliationStatusLabel(ReconciliationStatus s) => switch (s) {
    ReconciliationStatus.underInvestigation => recUnderInvestigation,
    ReconciliationStatus.confirmedShortage => recConfirmedShortage,
    ReconciliationStatus.resolvedNoLoss => recResolvedNoLoss,
  };
}

/// The advance-return action's label. With advances hidden (VP decision V3) it only closes
/// open advances, so it reads "Return advance" instead of "Settle advance".
String advanceReturnLabel(AppLocalizations l10n, Features f) =>
    f.advances ? l10n.opAdvanceSettle : l10n.opReturnAdvance;
