import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../router/routes.dart';

/// Feature flags: the only place that decides which features the app shows.
///
/// The defaults are the VP Finance's choice (VP decisions in `docs/decisions.md`). A hidden
/// feature is hidden in the UI only: the backend endpoints stay live and role-protected,
/// and its §18 acceptance test stays green.
class Features {
  const Features({
    this.reconciliation = false,
    this.advances = true,
    this.pettyCashDepositWithdrawal = false,
    this.exchangeInTransactions = true,
    this.cashDepositWithdrawal = true,
    this.pettyCashTransfers = false,
  });

  /// Everything on (the spec v5.0 behaviour). Handy in tests.
  static const all = Features(
    reconciliation: true,
    advances: true,
    pettyCashDepositWithdrawal: true,
    exchangeInTransactions: true,
    cashDepositWithdrawal: false,
    pettyCashTransfers: true,
  );

  /// Reconcile a location (spec §6.3). Off by VP decision V2.
  final bool reconciliation;

  /// Give an advance and the "Member advance" payment source (spec §5.4). Off by VP
  /// decision V3, back on by V39 as "Give to a member" / "Member returns money", with the
  /// expense form asking whose money paid it.
  final bool advances;

  /// Petty Cash as the location of a deposit or withdrawal (spec §6.2). Off by VP decision V4;
  /// transfers still move cash to and from Petty Cash.
  final bool pettyCashDepositWithdrawal;

  /// Exchange payments as read-only "Operations" rows in the Transactions list (R11).
  /// On by proposed decision V5; the VP can turn it off once he answers open question Q6.
  /// The rows never change the list's daily or period totals.
  final bool exchangeInTransactions;

  /// VP decision V14: Deposit = cash from Petty Cash into Bank 1 / Bank 2; Withdrawal = cash
  /// from a bank into Petty Cash. Only bank, amount, date and description are asked (no loan,
  /// correction or other nature). Off: the spec §6.2 natures.
  final bool cashDepositWithdrawal;

  /// Petty Cash in the Transfer form. Off by VP decision V14: transfers are Bank 1 <-> Bank 2
  /// (cash moves with Deposit / Withdrawal). §18 row 16 stays guaranteed by the backend.
  final bool pettyCashTransfers;
}

final featuresProvider = Provider<Features>((_) => const Features());

/// Where to send a route that belongs to a hidden feature, or null to let it through.
/// Typed links and deep links end on the Treasury screen instead of a hidden screen.
String? featureRedirect(Features f, String location) {
  if (!f.reconciliation && location.startsWith(Routes.reconciliations)) {
    return Routes.treasury;
  }
  if (!f.advances && location == Routes.treasuryOperation('advance')) {
    return Routes.treasury;
  }
  return null;
}
