// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appName => 'Lucky7';

  @override
  String get tabDashboard => 'Home';

  @override
  String get tabTransactions => 'Transactions';

  @override
  String get tabTreasury => 'Treasury';

  @override
  String get tabPeople => 'People';

  @override
  String get tabOperations => 'Operations';

  @override
  String get loginTitle => 'Welcome back';

  @override
  String get loginSubtitle => 'Sign in to manage your LC finances';

  @override
  String get loginTagline => 'Count it before you play it.';

  @override
  String get loginDeedLabel => 'LC FINANCE · TITLE DEED';

  @override
  String get loginFooter => 'AIESEC in Bardo · every dinar on the board';

  @override
  String get emailLabel => 'Email';

  @override
  String get passwordLabel => 'Password';

  @override
  String get showPassword => 'Show password';

  @override
  String get hidePassword => 'Hide password';

  @override
  String get signIn => 'Sign in';

  @override
  String get signOut => 'Sign out';

  @override
  String get signOutConfirmTitle => 'Sign out?';

  @override
  String get signOutConfirmBody =>
      'You will need your email and password to sign in again.';

  @override
  String get sessionExpired =>
      'Your session has expired. Please sign in again.';

  @override
  String get conflictsTitle => 'Conflicts';

  @override
  String get conflictsOpen => 'Waiting';

  @override
  String get conflictsDecided => 'Decided';

  @override
  String get conflictsNoneOpen =>
      'No conflicts. Every change made offline reached the server.';

  @override
  String get conflictsNoneDecided => 'No decided conflicts yet.';

  @override
  String get conflictsIntro =>
      'A change made offline clashed with a newer version saved by someone else. The newer version stays until a decision is made.';

  @override
  String get conflictsIntroVp =>
      'Changes made offline that clashed with a newer version. You see everyone\'s; the person\'s phone carries out your decision the next time it syncs.';

  @override
  String conflictBy(String name) {
    return 'Made offline by $name';
  }

  @override
  String conflictWith(String name, String time) {
    return 'Clashed with the version $name saved on $time';
  }

  @override
  String get conflictWithUnknown =>
      'Clashed with a newer version on the server';

  @override
  String get conflictKeepCurrent => 'Keep the current version';

  @override
  String conflictApplyTheirs(String name) {
    return 'Apply $name\'s change';
  }

  @override
  String get conflictApplyMine => 'Apply my change';

  @override
  String get conflictVpDecides =>
      'This clashed with someone else\'s change: VP Finance decides whether yours is applied. You can keep their version.';

  @override
  String conflictDecidedKeep(String name) {
    return 'Current version kept by $name';
  }

  @override
  String conflictDecidedApply(String name) {
    return 'Offline change applied by $name';
  }

  @override
  String get conflictDecidedDone =>
      'Decided. The phone that made the change carries it out.';

  @override
  String get conflictAlreadyDecided =>
      'Already decided by someone else: that decision is carried out.';

  @override
  String conflictsMenuOpen(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count wait for a decision',
      one: '1 waits for a decision',
      zero: 'No conflicts',
    );
    return '$_temp0';
  }

  @override
  String get syncAllSaved => 'Everything is saved on the server.';

  @override
  String get unlockNoServer =>
      'Unlocked, but the server can\'t be reached and this phone has nothing saved to open with yet. Check the internet, then try again.';

  @override
  String get bgAttentionTitle => 'Lucky7: a change needs your decision';

  @override
  String bgAttentionBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count changes made on this phone could not be saved as they were',
      one: '1 change made on this phone could not be saved as it was',
    );
    return '$_temp0. Open the app to review.';
  }

  @override
  String get txDelete => 'Delete';

  @override
  String get txDeleteTitle => 'Delete this transaction?';

  @override
  String get txDeleteBody =>
      'It is removed for good. Nothing was posted, so no total changes. This can\'t be undone.';

  @override
  String get txDeleteDoneTitle => 'Delete this Done transaction?';

  @override
  String get txDeleteDoneBody =>
      'It is reversed first, so balances and the P&L go back exactly as before, then removed from every list. The journal keeps both entries and the audit log keeps a copy. This can\'t be undone.';

  @override
  String get txDeleteReason => 'Why delete it?';

  @override
  String get txDeleted => 'Transaction deleted';

  @override
  String get txCorrect => 'Correct';

  @override
  String get txCorrectTitle => 'Correct transaction';

  @override
  String get txCorrectReasonTitle => 'Why correct it?';

  @override
  String get txCorrectReasonBody =>
      'The current version is reversed and the corrected one is posted, in one step. Balances and the P&L show only the corrected figures; the history keeps both.';

  @override
  String get txCorrected => 'Transaction corrected';

  @override
  String get apprNotAppliedTitle => 'Not applied';

  @override
  String apprNotAppliedBody(String reason) {
    return '$reason The request is still waiting: fix the cause (for example set the opening balances in Treasury), then approve again, or reject it.';
  }

  @override
  String get apprOk => 'OK';

  @override
  String get opsReviewLeftAccepted =>
      'Paid while accepted, then left GIS\'s accepted list without being approved: a refund to look at.';

  @override
  String get accTitle => 'Accepted · forecast';

  @override
  String get accIntro =>
      'Accepted in GIS this month (date marked accepted by host), not yet approved. Record payments and the contract here: when GIS approves them, they move to the main list with everything already linked.';

  @override
  String get accCardTitle => 'Accepted this month · forecast';

  @override
  String accCardBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count accepted',
      one: '1 accepted',
      zero: 'No one accepted this month yet',
    );
    return '$_temp0';
  }

  @override
  String get accExpected => 'Expected fees';

  @override
  String get accPaid => 'Paid already';

  @override
  String get accCount => 'Accepted';

  @override
  String get accAll => 'All';

  @override
  String get accEmpty => 'No one accepted in this programme this month.';

  @override
  String get accStageHost => 'Accepted by host';

  @override
  String get accStageEp => 'EP accepted the offer';

  @override
  String get accStageHome => 'Accepted by home';

  @override
  String get accLeftTitle => 'No longer accepted, paid something';

  @override
  String get accLeftBody =>
      'They left GIS\'s accepted list without being approved. Check whether a refund is due.';

  @override
  String accAcceptedOn(String stage, String date) {
    return '$stage · $date';
  }

  @override
  String accRefreshed(String time) {
    return 'Checked with GIS $time';
  }

  @override
  String get accNotRefreshed =>
      'Couldn\'t reach GIS: showing the last known list.';

  @override
  String get accParticipantNote =>
      'Accepted in GIS, not yet approved. Payments and the contract you record now stay with them when GIS approves them.';

  @override
  String get txWhoseMoney => 'Whose money paid it?';

  @override
  String get txWhoseMoneyGiven => 'LC money given to them';

  @override
  String get txWhoseMoneyOwn => 'Their own money';

  @override
  String txWhoseMoneyGivenHelp(String name, String amount) {
    return 'Paid out of the LC money $name holds ($amount TND). The LC owes them nothing.';
  }

  @override
  String txWhoseMoneyOwnHelp(String name) {
    return '$name paid personally: the LC owes it back to them.';
  }

  @override
  String get syncSavedOnPhone =>
      'Saved on this phone. It will be sent when the server answers.';

  @override
  String get syncTxWaitingBody =>
      'Not on the server yet: it is not counted in any total or balance until the server accepts it.';

  @override
  String get syncTxReviewBody =>
      'This change is kept on this phone until you decide what to do with it.';

  @override
  String syncNotCounted(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count changes waiting to sync are',
      one: '1 change waiting to sync is',
    );
    return '$_temp0 not counted here yet.';
  }

  @override
  String get syncWaiting => 'Waiting to sync';

  @override
  String get syncRefused => 'Not saved';

  @override
  String get syncConflict => 'Changed elsewhere';

  @override
  String syncBarWaiting(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count changes waiting to sync',
      one: '1 change waiting to sync',
    );
    return '$_temp0';
  }

  @override
  String syncBarAttention(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count changes need your attention',
      one: '1 change needs your attention',
    );
    return '$_temp0';
  }

  @override
  String get syncBarOpen => 'Review';

  @override
  String get syncScreenTitle => 'Changes on this phone';

  @override
  String get syncScreenEmpty => 'Everything is saved on the server.';

  @override
  String get syncScreenIntro =>
      'These changes are kept on this phone and sent in order as soon as the server answers.';

  @override
  String get syncSendNow => 'Send now';

  @override
  String get syncRetry => 'Send again';

  @override
  String get syncDiscard => 'Discard';

  @override
  String get syncDiscardConfirmTitle => 'Discard this change?';

  @override
  String get syncDiscardConfirmBody =>
      'It is deleted from this phone and never sent. This can\'t be undone.';

  @override
  String get syncKeepServer => 'Keep their version';

  @override
  String get syncApplyMine => 'Apply mine again';

  @override
  String get syncConflictBody =>
      'Someone changed this record on the server after you opened it. Their version is kept until you choose.';

  @override
  String syncRefusedBody(String reason) {
    return 'The server didn\'t accept it: $reason';
  }

  @override
  String get syncRefusedNoReason => 'The server didn\'t accept it.';

  @override
  String syncSaved(String time) {
    return 'Saved $time';
  }

  @override
  String get signOutPendingTitle => 'Changes not sent yet';

  @override
  String signOutPendingBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count changes on this phone have',
      one: '1 change on this phone has',
    );
    String _temp1 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'them',
      one: 'it',
    );
    return '$_temp0 not reached the server yet. Signing out deletes $_temp1.';
  }

  @override
  String get netLive => 'Live';

  @override
  String get netOffline => 'Offline';

  @override
  String get netWaking => 'Waking up';

  @override
  String netBadgeLabel(String state) {
    return 'Connection: $state. Tap to check again.';
  }

  @override
  String get netOfflineTitle => 'You\'re offline';

  @override
  String get netWakingTitle => 'Server is waking up';

  @override
  String get netSavedData => 'Showing data saved on this phone.';

  @override
  String netSavedAt(String time) {
    return 'Saved $time.';
  }

  @override
  String get netBackOnline => 'Back online. Data is up to date.';

  @override
  String get netRetry => 'Retry';

  @override
  String get splashWakingTitle => 'Waking up the server…';

  @override
  String get splashWakingBody =>
      'The free server sleeps when nobody uses it. The first start can take up to a minute.';

  @override
  String get splashUnreachableTitle => 'Can\'t reach the server';

  @override
  String get splashUnreachableBody =>
      'Check your internet connection, then try again.';

  @override
  String get splashRetry => 'Try again';

  @override
  String get splashContinue => 'Continue anyway';

  @override
  String get unlockTitle => 'Welcome back';

  @override
  String get unlockBody =>
      'Unlock Lucky7 with Face ID, your fingerprint or your phone passcode.';

  @override
  String get unlockButton => 'Unlock';

  @override
  String get unlockUsePassword => 'Use email and password';

  @override
  String get unlockFailed =>
      'Not unlocked. Try again, or sign in with your email and password.';

  @override
  String get unlockReason => 'Unlock Lucky7';

  @override
  String get quickUnlockTitle => 'Quick unlock';

  @override
  String get quickUnlockSubtitle =>
      'Face ID, fingerprint or phone passcode instead of your password';

  @override
  String get quickUnlockOfferTitle => 'Turn on quick unlock?';

  @override
  String get quickUnlockOfferBody =>
      'Next time, open Lucky7 with Face ID, your fingerprint or your phone passcode instead of typing your password. You stay signed in as long as you open the app at least once every 30 days.';

  @override
  String get quickUnlockOfferYes => 'Turn on';

  @override
  String get quickUnlockEnableReason => 'Turn on quick unlock for Lucky7';

  @override
  String get errorEmailRequired => 'Enter your email';

  @override
  String get errorEmailInvalid => 'Enter a valid email address';

  @override
  String get errorPasswordRequired => 'Enter your password';

  @override
  String get roleVpFinance => 'VP Finance';

  @override
  String get roleFinanceManager => 'Finance Manager';

  @override
  String get roleViewer => 'Viewer';

  @override
  String get errNetwork =>
      'Can\'t reach the server. Check your connection and try again.';

  @override
  String get errTimeout => 'The server took too long to answer. Try again.';

  @override
  String get errUnauthorized => 'Invalid email or password.';

  @override
  String get errForbidden => 'You don\'t have permission to do this.';

  @override
  String get errNotFound => 'This item doesn\'t exist anymore.';

  @override
  String get errConflict => 'This conflicts with existing data.';

  @override
  String get errRateLimited =>
      'Too many attempts. Wait a minute and try again.';

  @override
  String get errServer =>
      'Something went wrong on the server. Try again later.';

  @override
  String get errUnknown => 'Something went wrong. Try again.';

  @override
  String get errValidation => 'Some information is not valid.';

  @override
  String get retry => 'Retry';

  @override
  String get cancel => 'Cancel';

  @override
  String get confirm => 'Confirm';

  @override
  String get loading => 'Loading';

  @override
  String get comingSoon => 'Coming soon';

  @override
  String get comingSoonBody => 'This screen is part of a next step.';

  @override
  String get emptyListTitle => 'Nothing here yet';

  @override
  String get emptyListBody => 'Items you add will appear here.';

  @override
  String get errorTitle => 'Couldn\'t load this';

  @override
  String get moreUsers => 'Users';

  @override
  String get apprTitle => 'Approvals';

  @override
  String get apprMine => 'My approval requests';

  @override
  String get apprWaiting => 'Waiting';

  @override
  String get apprDecided => 'Decided';

  @override
  String get apprNoneWaiting => 'Nothing waits for approval';

  @override
  String get apprNoneDecided => 'No decision yet';

  @override
  String get apprStatusWaiting => 'Waiting for VP Finance';

  @override
  String get apprStatusApproved => 'Approved';

  @override
  String get apprStatusRejected => 'Rejected';

  @override
  String get apprStatusCancelled => 'Cancelled';

  @override
  String apprAskedBy(String name, String when) {
    return 'Asked by $name · $when';
  }

  @override
  String apprNote(String note) {
    return 'VP Finance: $note';
  }

  @override
  String get apprApprove => 'Approve';

  @override
  String get apprReject => 'Reject';

  @override
  String get apprRejectTitle => 'Reject this change?';

  @override
  String get apprRejectBody =>
      'Nothing is applied. The Finance Manager sees your note.';

  @override
  String get apprRejectNote => 'Why? The Finance Manager will see it';

  @override
  String get apprCancel => 'Cancel my request';

  @override
  String get apprDoneApproved => 'Approved and applied';

  @override
  String get apprDoneRejected => 'Rejected';

  @override
  String get apprDoneCancelled => 'Request cancelled';

  @override
  String get apprWaitingBanner => 'Waiting for VP Finance';

  @override
  String get apprSent =>
      'Sent to VP Finance for approval. Nothing changes until it is approved.';

  @override
  String apprHomeCard(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count changes wait for your approval',
      one: '1 change waits for your approval',
    );
    return '$_temp0';
  }

  @override
  String get usersIntro =>
      'Who can use Lucky7 and what they may do. Accounts are never deleted: turn access off instead.';

  @override
  String get usersAdd => 'Add user';

  @override
  String get usersEdit => 'Edit user';

  @override
  String get usersSaved => 'User saved';

  @override
  String get usersEmail => 'Sign-in email';

  @override
  String get usersEmailInvalid => 'Enter a valid email';

  @override
  String get usersPassword => 'First password';

  @override
  String get usersPasswordHelp =>
      'At least 12 characters. Give it to the person privately.';

  @override
  String get usersPasswordShort => 'At least 12 characters';

  @override
  String get usersRole => 'Role';

  @override
  String get usersRoleVpShort => 'VP';

  @override
  String get usersRoleFmShort => 'Manager';

  @override
  String get usersRoleViewerShort => 'Viewer';

  @override
  String get usersRoleVpHelp =>
      'VP Finance: sees and does everything, manages users and approves the managers\' changes.';

  @override
  String get usersRoleFmHelp =>
      'Finance Manager: records everything; what moves money waits for VP Finance\'s approval.';

  @override
  String get usersRoleViewerHelp => 'Viewer: sees everything, changes nothing.';

  @override
  String get usersSelfNote =>
      'This is your own account: your role and access can\'t be changed here.';

  @override
  String get usersActive => 'Can sign in';

  @override
  String get usersActiveHelp =>
      'Turn off to block this account. Its history stays.';

  @override
  String get usersInactive => 'No access';

  @override
  String moreVersion(String version) {
    return 'Version $version';
  }

  @override
  String get transactionTitle => 'Transaction';

  @override
  String get personTitle => 'Person';

  @override
  String detailPlaceholder(String id) {
    return 'Details for $id';
  }

  @override
  String get statusDraft => 'Draft';

  @override
  String get statusPending => 'Pending';

  @override
  String get statusDone => 'Done';

  @override
  String get statusVoided => 'Reversed';

  @override
  String statusSemantics(String status) {
    return 'Status: $status';
  }

  @override
  String amountPositive(String amount) {
    return 'plus $amount dinars';
  }

  @override
  String amountNegative(String amount) {
    return 'minus $amount dinars';
  }

  @override
  String amountNeutral(String amount) {
    return '$amount dinars';
  }

  @override
  String get amountLabel => 'Amount';

  @override
  String get errorAmountRequired => 'Enter an amount';

  @override
  String get errorAmountInvalid => 'Enter an amount with at most 3 decimals';

  @override
  String get errorAmountPositive => 'The amount must be more than 0';

  @override
  String get personTypeMember => 'LC member';

  @override
  String get personTypeOther => 'Other person';

  @override
  String get snackSuccess => 'Success';

  @override
  String get snackError => 'Error';

  @override
  String get snackInfo => 'Information';

  @override
  String get txNew => 'New transaction';

  @override
  String get txEdit => 'Edit transaction';

  @override
  String get txSave => 'Save';

  @override
  String get txSaved => 'Transaction saved';

  @override
  String get txTypeIncome => 'Income';

  @override
  String get txTypeExpense => 'Expense';

  @override
  String get txTypeLabel => 'Type';

  @override
  String get txRefund => 'Refund / Discount';

  @override
  String get txDate => 'Date';

  @override
  String get txAccount => 'Account';

  @override
  String get txAccountRequired => 'Choose an account';

  @override
  String get txAccountSearch => 'Search accounts';

  @override
  String get txAccountNone => 'No account matches';

  @override
  String get txPaymentSource => 'Payment source';

  @override
  String get txPaymentSourceIncome => 'Where the money went';

  @override
  String get txPaymentSourceRefund => 'Where the money came from';

  @override
  String get txPaymentSourceExpense => 'Who paid / from where';

  @override
  String get srcBank1 => 'UIB';

  @override
  String get srcBank2 => 'Attijari';

  @override
  String get srcPettyCash => 'Petty Cash';

  @override
  String get srcCash => 'Cash';

  @override
  String get txOptional => 'Optional';

  @override
  String get srcCollectedByMember => 'Collected by a member';

  @override
  String get srcPersonalFunds => 'Paid personally by a member';

  @override
  String get srcMemberHeld => 'From money a member holds';

  @override
  String get srcMemberAdvance => 'LC money given to a member';

  @override
  String get txPayer => 'Who paid';

  @override
  String get txRefundedTo => 'Refunded to';

  @override
  String get txReceivedBy => 'Collected by member';

  @override
  String get txPayee => 'Recipient / supplier';

  @override
  String get txPaidBy => 'Paid by member';

  @override
  String get txMemberRefundedFrom => 'Member who paid the refund';

  @override
  String get txPersonRequired => 'Choose a person';

  @override
  String get txSourceRequired => 'Choose a payment source';

  @override
  String get txDoneNeeds =>
      'A Done record needs every field below; save it as Draft or Pending to finish later.';

  @override
  String get txStatus => 'Status';

  @override
  String get txResponsible => 'Responsible user';

  @override
  String get txResponsibleLocked => 'Only VP Finance can change this';

  @override
  String get txDescription => 'Description';

  @override
  String get txProof => 'Receipt / proof';

  @override
  String get txProofComingSoon => 'Uploads are coming soon';

  @override
  String get txNotEditable => 'This record can\'t be edited';

  @override
  String get txNotEditableBody =>
      'Done records are final. Reverse it instead, then create a corrected one.';

  @override
  String get txReversed => 'Reversed';

  @override
  String get txStatusReversed => 'Reversed';

  @override
  String get personSearch => 'Search people';

  @override
  String personQuickAdd(String name) {
    return 'Add \"$name\"';
  }

  @override
  String get personAddAsMember => 'Add as LC member';

  @override
  String get personAddAsOther => 'Add as other person';

  @override
  String get personNone => 'Nobody found';

  @override
  String get personClear => 'Clear';

  @override
  String get choose => 'Choose';

  @override
  String get filterToday => 'Today';

  @override
  String get filterYesterday => 'Yesterday';

  @override
  String get filterThisWeek => 'This week';

  @override
  String get filterThisMonth => 'This month';

  @override
  String get filterCustom => 'Custom';

  @override
  String get filterPreviousDay => 'Previous day';

  @override
  String get filterNextDay => 'Next day';

  @override
  String get filters => 'Filters';

  @override
  String get filtersApply => 'Apply';

  @override
  String get filtersReset => 'Reset';

  @override
  String get filterAny => 'Any';

  @override
  String get filterPerson => 'Payer / payee';

  @override
  String get filterProof => 'Proof';

  @override
  String get filterProofYes => 'With proof';

  @override
  String get filterProofNo => 'Without proof';

  @override
  String get filterResponsibleMe => 'Me';

  @override
  String get search => 'Search by person or description';

  @override
  String get sortDateNewest => 'Newest first';

  @override
  String get sortDateOldest => 'Oldest first';

  @override
  String get sortAmountHigh => 'Highest amount first';

  @override
  String get sortAmountLow => 'Lowest amount first';

  @override
  String dayNet(String amount) {
    return 'Net $amount';
  }

  @override
  String get txEmptyTitle => 'No transactions';

  @override
  String get txEmptyToday => 'No transactions today';

  @override
  String get txEmptyYesterday => 'No transactions yesterday';

  @override
  String get txEmptyWeek => 'No transactions this week';

  @override
  String get txEmptyMonth => 'No transactions this month';

  @override
  String get txEmptyHint => 'Add one with the + button, or change the dates.';

  @override
  String get txSummaryIn => 'In';

  @override
  String get txSummaryOut => 'Out';

  @override
  String txSummaryPending(String income, String expense) {
    return 'Pending, not counted yet: $income in, $expense out';
  }

  @override
  String get txSummaryNet => 'Net';

  @override
  String get txEmptyBody =>
      'Nothing for these filters. Change the dates or add a transaction.';

  @override
  String get txDetails => 'Details';

  @override
  String get txMoneyImpactNone => 'No money moves until it is Done.';

  @override
  String get txHistory => 'History';

  @override
  String get txMarkDone => 'Mark as Done';

  @override
  String get txMarkDoneTitle => 'Mark as Done?';

  @override
  String txMarkDoneBody(String impact) {
    return 'This records the money movement and can\'t be edited afterwards:\n$impact';
  }

  @override
  String get txMarkedDone => 'Marked as Done';

  @override
  String get txReverse => 'Reverse';

  @override
  String get txReverseTitle => 'Reverse this transaction?';

  @override
  String get txReverseBody =>
      'A reversal entry cancels its money impact. The original stays in the history.';

  @override
  String get txReverseReason => 'Reason';

  @override
  String get txReverseReasonRequired => 'A reason is required';

  @override
  String get txReversedDone => 'Transaction reversed';

  @override
  String impLocation(String name) {
    return '$name';
  }

  @override
  String impMemberHeld(String name) {
    return 'Held by $name';
  }

  @override
  String impMemberAdvance(String name) {
    return 'Advance to $name';
  }

  @override
  String impOwedToMember(String name) {
    return 'Owed to $name';
  }

  @override
  String get aMember => 'a member';

  @override
  String get auditCreate => 'Created';

  @override
  String get auditUpdate => 'Updated';

  @override
  String get auditStatus => 'Status changed';

  @override
  String get auditReverse => 'Reversed';

  @override
  String auditOther(String action) {
    return '$action';
  }

  @override
  String txTitle(String type, String account) {
    return '$type · $account';
  }

  @override
  String get txFlowTitle => 'Money flow';

  @override
  String get flowNotChosen => 'Not chosen yet';

  @override
  String get flowHeldNote => 'Held for the LC until it is handed over';

  @override
  String flowOwesNote(String name) {
    return 'The LC owes $name';
  }

  @override
  String flowAdvanceNote(String name) {
    return 'From $name\'s advance';
  }

  @override
  String flowHeldSpendNote(String name) {
    return 'From money $name holds for the LC';
  }

  @override
  String get flowRefundNote => 'Money going out of the LC';

  @override
  String semIncomeToLocation(String from, String amount, String to) {
    return '$from paid $amount into $to';
  }

  @override
  String semIncomeHeld(String from, String amount, String to) {
    return '$from paid $amount, held by $to for the LC';
  }

  @override
  String semExpenseFromLocation(String amount, String from, String to) {
    return '$amount paid from $from to $to';
  }

  @override
  String semPaidPersonally(String from, String to, String amount) {
    return '$from paid $to $amount personally. The LC owes $from';
  }

  @override
  String semFromHeld(String from, String to, String amount) {
    return '$from paid $to $amount from money held for the LC';
  }

  @override
  String semFromAdvance(String from, String to, String amount) {
    return '$from paid $to $amount from their advance';
  }

  @override
  String semRefund(String amount, String from, String to) {
    return '$amount refunded from $from to $to';
  }

  @override
  String amountReversed(String amount) {
    return '$amount dinars, reversed';
  }

  @override
  String txReversedBy(String name, String when) {
    return 'Reversed by $name · $when';
  }

  @override
  String get txReversedNoActor => 'This transaction was reversed';

  @override
  String get txReasonMissing => 'No reason recorded';

  @override
  String get txReversedHint =>
      'Its money impact was cancelled by a reversal entry.';

  @override
  String get txAccounting => 'Accounting details';

  @override
  String get txAccountingHint => 'Accounting detail';

  @override
  String get txDebit => 'Debit';

  @override
  String get txCredit => 'Credit';

  @override
  String get txReversalEntry => 'Reversal entry';

  @override
  String get txNote => 'Note';

  @override
  String txBalanceEffect(String impact) {
    return 'Effect on balances: $impact';
  }

  @override
  String auditCreatedAs(String status) {
    return 'Created as $status';
  }

  @override
  String get auditEdited => 'Edited';

  @override
  String auditStatusFromTo(String from, String to) {
    return '$from → $to';
  }

  @override
  String auditReversedReason(String reason) {
    return 'Reversed · $reason';
  }

  @override
  String get auditResponsibleChanged => 'Responsible user changed';

  @override
  String auditMeta(String name, String when) {
    return '$name · $when';
  }

  @override
  String expandSemantics(String title, String state) {
    return '$title, $state';
  }

  @override
  String get expanded => 'expanded';

  @override
  String get collapsed => 'collapsed';

  @override
  String sortTooltip(String sort) {
    return 'Sort: $sort';
  }

  @override
  String get txEditShort => 'Edit';

  @override
  String txIfDone(String impact) {
    return 'If marked as Done: $impact';
  }

  @override
  String txDoneMissing(String fields) {
    return 'Add $fields to mark it as Done';
  }

  @override
  String get txComplete => 'Complete';

  @override
  String get locBank1 => 'UIB';

  @override
  String get locBank2 => 'Attijari';

  @override
  String get locPettyCash => 'Petty Cash';

  @override
  String get trTotal => 'Treasury total';

  @override
  String get trTotalExplain =>
      'UIB + Attijari + Petty Cash. Money held by people is not included.';

  @override
  String get trBankCaption => 'Bank account';

  @override
  String get trPettyCashCaption => 'Cash box — not a bank account';

  @override
  String trBookBalance(String amount) {
    return 'Book balance $amount';
  }

  @override
  String get trActivity => 'Activity';

  @override
  String get trActivityEmpty => 'No treasury operation yet';

  @override
  String get trActivityEmptyBody =>
      'Deposits, withdrawals, transfers, handovers and reimbursements appear here, newest first.';

  @override
  String trActivityBy(String date, String name) {
    return '$date · by $name';
  }

  @override
  String get trActions => 'Operations';

  @override
  String get trEmptyTitle => 'Nothing recorded yet';

  @override
  String get trEmptyBody =>
      'All three places are at zero. VP Finance starts by opening each one and setting its opening balance.';

  @override
  String get trPeopleTitle => 'Held by people — not in treasury';

  @override
  String get trPeopleExplain =>
      'These balances are tracked per person and are never added to the treasury total.';

  @override
  String get trHeldTitle => 'Money held by members';

  @override
  String get trOwedTitle => 'Owed to members';

  @override
  String get trAdvancesTitle => 'Money given to members';

  @override
  String get trHeldExplain =>
      'LC money members collected and have not handed over yet.';

  @override
  String get trOwedExplain =>
      'Expenses members paid with their own money that the LC has not reimbursed yet.';

  @override
  String get trAdvancesExplain =>
      'LC money given to members before they spend it, not yet settled.';

  @override
  String get trNobody => 'Nobody right now.';

  @override
  String get trSuspenseTitle => 'Treasury corrections';

  @override
  String get trSuspenseBody =>
      'Corrections recorded with a reason but not explained by a transaction yet. Find the cause, then record the real transaction and reverse the correction.';

  @override
  String get trLoansTitle => 'Loans payable';

  @override
  String get trLoansBody =>
      'Money borrowed by the LC and not repaid yet. It is not income.';

  @override
  String trNotInTotal(String amount) {
    return '$amount — shown for control, not part of the treasury total.';
  }

  @override
  String get opTransfer => 'Transfer';

  @override
  String get opDeposit => 'Deposit';

  @override
  String get opWithdrawal => 'Withdrawal';

  @override
  String get opHandover => 'Member hands over';

  @override
  String get opReimburse => 'Reimburse';

  @override
  String get opAdvance => 'Give to a member';

  @override
  String get opAdvanceReturn => 'Advance return';

  @override
  String get opAdvanceSettle => 'Member returns money';

  @override
  String get opReturnAdvance => 'Member returns money';

  @override
  String get opOpeningBalance => 'Opening balance';

  @override
  String get opReconcile => 'Reconcile';

  @override
  String get mvLoanReceived => 'Loan received';

  @override
  String get mvLoanRepaid => 'Loan repaid';

  @override
  String get mvCorrectionIn => 'Correction in';

  @override
  String get mvCorrectionOut => 'Correction out';

  @override
  String get natureTransfer => 'Transfer between LC locations';

  @override
  String get natureLoan => 'Loan received';

  @override
  String get natureLoanRepayment => 'Loan repayment';

  @override
  String get natureCorrection => 'Correction';

  @override
  String get natureTransferHelp =>
      'Moving LC money from one location to another.';

  @override
  String get natureLoanHelp =>
      'Someone lends money to the LC. It is not income.';

  @override
  String get natureLoanRepaymentHelp =>
      'The LC repays a loan. It is not an expense.';

  @override
  String get natureCorrectionHelp =>
      'A difference nobody can explain yet. It needs a reason and stays apart until it is explained.';

  @override
  String get flowSuspense => 'Treasury corrections';

  @override
  String get flowOpeningEquity => 'Opening balance';

  @override
  String flowTransfer(String amount, String from, String to) {
    return '$amount moves from $from to $to.';
  }

  @override
  String flowHandover(String member, String amount, String to) {
    return '$member hands over $amount into $to.';
  }

  @override
  String flowReimburse(String amount, String from, String member) {
    return '$amount leaves $from to reimburse $member.';
  }

  @override
  String flowAdvance(String amount, String from, String member) {
    return '$amount leaves $from as an advance to $member.';
  }

  @override
  String flowAdvanceReturn(String member, String amount, String to) {
    return '$member returns $amount of unused advance into $to.';
  }

  @override
  String flowOpening(String location, String amount) {
    return '$location starts at $amount.';
  }

  @override
  String flowLoanIn(String lender, String amount, String to) {
    return '$lender lends $amount, received into $to.';
  }

  @override
  String flowLoanOut(String amount, String from, String lender) {
    return '$amount leaves $from to repay $lender.';
  }

  @override
  String flowCorrectionIn(String amount, String to) {
    return 'A $amount correction increases $to.';
  }

  @override
  String flowCorrectionOut(String amount, String from) {
    return 'A $amount correction decreases $from.';
  }

  @override
  String effectHeldDown(String member, String amount) {
    return 'Money held by $member goes down by $amount.';
  }

  @override
  String effectOwedDown(String member, String amount) {
    return 'The amount owed to $member goes down by $amount.';
  }

  @override
  String effectAdvanceUp(String member, String amount) {
    return '$member\'s outstanding advance goes up by $amount. It is not an expense.';
  }

  @override
  String effectAdvanceDown(String member, String amount) {
    return '$member\'s outstanding advance goes down by $amount.';
  }

  @override
  String effectLoanUp(String lender, String amount) {
    return 'The loan owed to $lender goes up by $amount.';
  }

  @override
  String effectLoanDown(String lender, String amount) {
    return 'The loan owed to $lender goes down by $amount.';
  }

  @override
  String confirmTitle(String operation) {
    return 'Confirm: $operation';
  }

  @override
  String get confirmNoPnl =>
      'No effect on profit & loss: this only moves money that is already recorded.';

  @override
  String get confirmSend => 'Confirm and record';

  @override
  String get d3Title => 'Not enough money';

  @override
  String d3Body(String what, String book, String requested) {
    return 'Insufficient $what: the book shows $book, you asked for $requested. Balances can never go below zero.';
  }

  @override
  String get bookHintTitle => 'Income or expense?';

  @override
  String get bookHintBody =>
      'Real income and expenses are recorded in the transaction book, not here.';

  @override
  String get bookHintAction => 'Open the transaction book';

  @override
  String get introTransfer =>
      'Move money between UIB, Attijari and Petty Cash.';

  @override
  String get introDeposit =>
      'Money entering a location that is not income: a transfer, a loan or a correction.';

  @override
  String get introWithdrawal =>
      'Money leaving a location that is not an expense: a transfer, a loan repayment or a correction.';

  @override
  String get introHandover =>
      'A member hands over LC money they collected. It was already counted as income.';

  @override
  String get introAdvance =>
      'Give LC money to a member who will spend it for the LC. It is not an expense yet: when they pay, record the expense with Cash, the member, and \"LC money given to them\". Money left over comes back with \"Member returns money\".';

  @override
  String get introAdvanceReturn =>
      'The member gives back LC money they did not spend.';

  @override
  String get introOpening =>
      'The starting balance of this location. It can be set once; to change it, reverse it first.';

  @override
  String get introReimburse =>
      'Pay back a member for expenses they paid with their own money. The expenses are already in profit & loss.';

  @override
  String get settleExpensesTitle => 'Expenses paid from the advance';

  @override
  String get settleExpensesBody =>
      'Record each one as a Done expense: Cash, the member, and \"LC money given to them\". Then return the unused money here.';

  @override
  String get settleRecordExpense => 'Record an expense';

  @override
  String get opMember => 'Member';

  @override
  String get opMemberRequired => 'Choose a member';

  @override
  String get opLender => 'Lender';

  @override
  String get opLenderRequired => 'Choose the lender';

  @override
  String get opFrom => 'From';

  @override
  String get opTo => 'To';

  @override
  String get opLocationIn => 'Into';

  @override
  String get opLocationOut => 'Out of';

  @override
  String get opLocationRequired => 'Choose a location';

  @override
  String get opCounterFrom => 'Coming from';

  @override
  String get opCounterTo => 'Going to';

  @override
  String get opCashDepositHelp =>
      'Cash taken from Petty Cash and put into this bank account. No income, no P&L effect.';

  @override
  String get opCashWithdrawalHelp =>
      'Cash taken out of this bank account into Petty Cash. No expense, no P&L effect.';

  @override
  String opMoreThanBalance(String location, String amount) {
    return '$location only has $amount';
  }

  @override
  String get opNature => 'What is it?';

  @override
  String get opNatureRequired => 'Choose what it is';

  @override
  String get opReason => 'Reason';

  @override
  String get opReasonRequired => 'A correction needs a reason';

  @override
  String opHolds(String amount) {
    return 'Holds $amount';
  }

  @override
  String opAdvanceOpen(String amount) {
    return 'Open advance $amount';
  }

  @override
  String opOwed(String amount) {
    return 'Owed $amount';
  }

  @override
  String opMoreThanHeld(String amount) {
    return 'At most $amount: what the member holds';
  }

  @override
  String opMoreThanAdvance(String amount) {
    return 'At most $amount: the open advance';
  }

  @override
  String get opNobodyHolds => 'No member holds LC money right now.';

  @override
  String get opNobodyAdvance => 'No member has an open advance.';

  @override
  String get opNobodyOwed => 'The LC owes no member right now.';

  @override
  String get opContinue => 'Continue';

  @override
  String get opDone => 'Recorded';

  @override
  String get pickSameLocation => 'Already chosen as the other location';

  @override
  String get locBookBalance => 'Current book balance';

  @override
  String get locReconcile => 'Reconcile this location';

  @override
  String get locHistory => 'Movements';

  @override
  String get locThisMonth => 'This month';

  @override
  String get locAllTime => 'All time';

  @override
  String get locNoMovements => 'No movements';

  @override
  String get locNoMovementsMonth => 'Nothing moved here this month.';

  @override
  String get locNoMovementsAll => 'Nothing has moved here yet.';

  @override
  String locBalanceAfter(String amount) {
    return 'Balance $amount';
  }

  @override
  String get srcTransaction => 'Transaction';

  @override
  String get srcMovement => 'Treasury';

  @override
  String get srcReconciliation => 'Reconciliation';

  @override
  String get srcOther => 'Other';

  @override
  String get srcReversal => 'Reversal';

  @override
  String get openingIsSet => 'Opening balance is set.';

  @override
  String get openingNotSet => 'No opening balance yet';

  @override
  String get openingVpNote =>
      'Enter the balance this location had when Lucky7 started. It can be set once.';

  @override
  String get openingSet => 'Set opening balance';

  @override
  String get openingFmNote =>
      'Only VP Finance can set the opening balance. Ask them to set it before reconciling.';

  @override
  String get mvTitle => 'Movement';

  @override
  String get mvReverseTitle => 'Reverse this movement?';

  @override
  String get mvReverseBody =>
      'A reversal entry cancels it; the original stays in the history.';

  @override
  String get mvReversed => 'Movement reversed';

  @override
  String mvReversedAt(String when) {
    return 'Reversed on $when';
  }

  @override
  String get mvReversedNoActor => 'This movement was reversed';

  @override
  String mvFlowSemantics(String from, String to) {
    return 'From $from to $to';
  }

  @override
  String get mvAllocation => 'Reimbursed expense';

  @override
  String get mvOpenExpense => 'Open';

  @override
  String get mvRecordedBy => 'Recorded by';

  @override
  String get mvEventCreated => 'Recorded';

  @override
  String get mvEventReversed => 'Reversed';

  @override
  String get reasonRequired => 'Required';

  @override
  String get reimbExpenses => 'Expenses being reimbursed';

  @override
  String get reimbNone => 'No unreimbursed expenses for this member.';

  @override
  String get reimbPickOne => 'Tick at least one expense';

  @override
  String reimbStillOwed(String amount) {
    return 'Still owed $amount';
  }

  @override
  String get reimbAmount => 'Amount to reimburse';

  @override
  String reimbMoreThanOwed(String amount) {
    return 'At most $amount: what is still owed';
  }

  @override
  String get reimbPayNow => 'Amount you pay now';

  @override
  String get reimbPayNowHelp =>
      'Pay part or all of it: the amount is split over the expenses below, oldest first. You can still change each line.';

  @override
  String get reimbTotal => 'Total';

  @override
  String get recListTitle => 'Reconciliations';

  @override
  String get recNew => 'New check';

  @override
  String get recTitle => 'Reconciliation';

  @override
  String get recEmptyTitle => 'No checks yet';

  @override
  String get recEmptyBody =>
      'Compare a bank statement or a cash count with the book.';

  @override
  String get recIntro =>
      'Compare the book with a bank statement or a physical cash count. A difference is never written off silently: it stays under investigation until VP Finance decides.';

  @override
  String get recLocation => 'Location';

  @override
  String get recExpected => 'Expected in the books';

  @override
  String get recCounted => 'Counted / statement';

  @override
  String get recCountedCash => 'Counted cash';

  @override
  String get recCountedStatement => 'Statement balance';

  @override
  String get recDifference => 'Difference';

  @override
  String get recExplanation => 'Explanation';

  @override
  String get recEvidence => 'Evidence';

  @override
  String get recSave => 'Save check';

  @override
  String get recSaved => 'Check saved';

  @override
  String get recMatch => 'Matches the book';

  @override
  String get recMatchBody => 'Nothing to investigate. It is closed as no loss.';

  @override
  String recShortage(String amount) {
    return 'Shortage of $amount';
  }

  @override
  String get recShortageBankBody =>
      'Saved as under investigation. Nothing changes until VP Finance decides.';

  @override
  String recShortageCashBody(String amount) {
    return 'Saved as under investigation. If VP Finance confirms it, a $amount Cash Shortage / Theft loss is posted and Petty Cash goes down by $amount.';
  }

  @override
  String recSurplus(String amount) {
    return 'Surplus of $amount';
  }

  @override
  String get recSurplusBody =>
      'Saved as under investigation until VP Finance decides.';

  @override
  String get recUnderInvestigation => 'Under investigation';

  @override
  String get recConfirmedShortage => 'Confirmed shortage';

  @override
  String get recResolvedNoLoss => 'Resolved, no loss';

  @override
  String get recReviewer => 'Reviewer';

  @override
  String recReviewedBy(String name) {
    return 'Reviewed by $name';
  }

  @override
  String get recResolution => 'Resolution';

  @override
  String get recResolvedAt => 'Decided on';

  @override
  String get recFmNoteTitle => 'Waiting for VP Finance';

  @override
  String get recFmNoteBody =>
      'Only VP Finance can confirm a shortage or close this check.';

  @override
  String get recConfirmTitle => 'Confirm the shortage?';

  @override
  String recConfirmBody(String amount, String location) {
    return 'This posts a $amount Cash Shortage / Theft loss and lowers $location by $amount. It cannot be undone except by a reversal.';
  }

  @override
  String get recConfirmAction => 'Confirm shortage';

  @override
  String get recResolveTitle => 'Close with no loss?';

  @override
  String get recResolveBody => 'The difference was explained. Nothing changes.';

  @override
  String get recResolveAction => 'Resolve, no loss';

  @override
  String get recDecided => 'Decision saved';

  @override
  String trPeopleCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count people',
      one: '1 person',
      zero: 'Nobody',
    );
    return '$_temp0';
  }

  @override
  String get peopleTabMembers => 'LC Members';

  @override
  String get peopleTabOthers => 'Other Persons';

  @override
  String get peopleAdd => 'Add person';

  @override
  String get peopleEmptyTitle => 'No people yet';

  @override
  String get peopleEmptyBody => 'Add someone with the Add person button.';

  @override
  String get peopleNoMatch => 'Nobody matches your search';

  @override
  String peopleRowHolds(String amount) {
    return 'Holds $amount';
  }

  @override
  String peopleRowAdvance(String amount) {
    return 'Advance $amount';
  }

  @override
  String peopleRowLcOwes(String amount) {
    return 'LC owes $amount';
  }

  @override
  String get peopleRowSettled => 'Settled';

  @override
  String peopleOpenCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count people with open balances',
      one: '1 person with an open balance',
      zero: 'Everyone is settled',
    );
    return '$_temp0';
  }

  @override
  String get badgeHolds => 'Holds LC money';

  @override
  String get badgeAdvance => 'Has an advance';

  @override
  String get badgeLcOwes => 'LC owes them';

  @override
  String get personEdit => 'Edit person';

  @override
  String get personNew => 'New person';

  @override
  String get personName => 'Full name';

  @override
  String get personNameRequired => 'Enter a name';

  @override
  String get personType => 'Type';

  @override
  String get personEmail => 'Email';

  @override
  String get personEmailInvalid => 'Enter a valid email';

  @override
  String get personPhone => 'Phone';

  @override
  String get personSave => 'Save';

  @override
  String get personSaved => 'Person saved';

  @override
  String get personContactNone => 'No contact details';

  @override
  String get stmtOwedToLc => 'Owed to the LC';

  @override
  String get stmtOwedByLc => 'Owed by the LC';

  @override
  String get stmtHeld => 'LC money held, pending handover';

  @override
  String get stmtAdvance => 'Advance outstanding';

  @override
  String get stmtLcOwes => 'The LC owes this person';

  @override
  String get stmtLoan => 'Loan the LC must repay';

  @override
  String get stmtAllSettled => 'All settled';

  @override
  String get stmtAllSettledBody =>
      'No LC money held, no open advance, and nothing owed either way.';

  @override
  String get stmtTotals => 'Totals';

  @override
  String get stmtPaidToLc => 'Paid to the LC';

  @override
  String get stmtReceivedFromLc => 'Received from the LC';

  @override
  String get stmtPaidPersonally => 'Paid personally for the LC';

  @override
  String get stmtHistory => 'History';

  @override
  String get stmtFilterAll => 'All';

  @override
  String get stmtFilterSettled => 'Settled';

  @override
  String get stmtFilterUnsettled => 'Unsettled';

  @override
  String get stmtNoHistory => 'Nothing here yet';

  @override
  String get stmtSettled => 'Settled';

  @override
  String get stmtUnsettled => 'Unsettled';

  @override
  String get stmtPartial => 'Partly settled';

  @override
  String get stmtReversal => 'Reversal';

  @override
  String get stmtNewTransaction => 'New transaction';

  @override
  String get stmtActions => 'Quick actions';

  @override
  String get stmtReadOnly =>
      'Balances come from the recorded money and can’t be edited by hand.';

  @override
  String get pnlTitle => 'P&L report';

  @override
  String get pnlPeriodMonth => 'Month';

  @override
  String get pnlPeriodSemester => 'Semester';

  @override
  String get pnlPeriodYear => 'Year';

  @override
  String get pnlPeriodCustom => 'Custom';

  @override
  String get pnlPeriodSheetTitle => 'Choose a period';

  @override
  String get pnlPeriodApply => 'Show P&L';

  @override
  String get pnlPrevious => 'Previous';

  @override
  String get pnlNext => 'Next';

  @override
  String get pnlNoSemesters => 'No semesters set up yet';

  @override
  String get pnlGrossRevenue => 'Gross revenue';

  @override
  String get pnlContraRevenue => 'Refunds & discounts';

  @override
  String get pnlContraExplain =>
      'Money given back to customers. It is subtracted from gross revenue.';

  @override
  String get pnlNetRevenue => 'Net revenue';

  @override
  String get pnlTotalExpenses => 'Total expenses';

  @override
  String get pnlSurplus => 'Surplus';

  @override
  String get pnlDeficit => 'Deficit';

  @override
  String get pnlBreakEven => 'Break-even';

  @override
  String get pnlRevenue => 'Revenue';

  @override
  String get pnlDirectCosts => 'Direct costs';

  @override
  String get pnlExpenses => 'Expenses';

  @override
  String get pnlOverhead => 'Overhead';

  @override
  String get pnlAffiliation => 'Affiliation fees';

  @override
  String get pnlLosses => 'Losses';

  @override
  String get pnlEmptyTitle => 'Nothing recorded in this period';

  @override
  String get pnlEmptyBody => 'Only Done income and expenses appear here.';

  @override
  String get pnlExcludedTitle => 'What is not counted';

  @override
  String get pnlExcludedBody =>
      'Only money that really came in or went out is counted. Drafts, reminders, moves between UIB, Attijari and Petty Cash, handovers, reimbursements and amounts not paid yet are left out.';

  @override
  String get pnlAccountTotal => 'Total for the period';

  @override
  String get pnlNoEntries => 'Nothing recorded in this period';

  @override
  String get pnlReversal => 'Reversal';

  @override
  String get pnlSourceTransaction => 'Transaction';

  @override
  String get pnlSourceMovement => 'Treasury movement';

  @override
  String get pnlSourceReconciliation => 'Reconciliation';

  @override
  String dashHello(String name) {
    return 'Hello, $name';
  }

  @override
  String get dashTreasuryTotal => 'Total in bank and cash';

  @override
  String get dashMembersTitle => 'With members';

  @override
  String get dashHeldByMembers => 'Held by members';

  @override
  String get dashOwedToMembers => 'Owed to members';

  @override
  String dashThisMonth(String month) {
    return 'This month · $month';
  }

  @override
  String get dashIncome => 'Income';

  @override
  String get dashExpenses => 'Expenses';

  @override
  String get dashTrend => 'Net result, last 6 months';

  @override
  String dashTrendSemantics(String values) {
    return 'Net result by month: $values';
  }

  @override
  String get dashAttention => 'Needs attention';

  @override
  String get dashAllClear => 'Nothing needs attention';

  @override
  String dashAttnHeld(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count members hold LC money',
      one: '1 member holds LC money',
    );
    return '$_temp0';
  }

  @override
  String dashAttnOwed(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'The LC owes $count members',
      one: 'The LC owes 1 member',
    );
    return '$_temp0';
  }

  @override
  String dashAttnAdvances(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count advances outstanding',
      one: '1 advance outstanding',
    );
    return '$_temp0';
  }

  @override
  String dashAttnRecs(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count reconciliations under investigation',
      one: '1 reconciliation under investigation',
    );
    return '$_temp0';
  }

  @override
  String dashAttnStale(int count, int days) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Draft or Pending items older than $days days',
      one: '1 Draft or Pending item older than $days days',
    );
    return '$_temp0';
  }

  @override
  String get dashQuickActions => 'Quick actions';

  @override
  String get dashNewTransaction => 'New transaction';

  @override
  String get dashTransfer => 'Transfer';

  @override
  String get dashReconcile => 'Reconcile';

  @override
  String get morePnl => 'P&L report';

  @override
  String get profileTitle => 'Profile';

  @override
  String get profileSync => 'GIS sync';

  @override
  String get dashExchangeTitle => 'Exchange amounts due';

  @override
  String get dashExchangeOutstanding => 'STILL TO COLLECT';

  @override
  String dashExchangeUnpaid(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count unpaid',
      one: '1 unpaid',
      zero: 'Nobody unpaid',
    );
    return '$_temp0';
  }

  @override
  String dashExchangeReview(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count need review',
      one: '1 needs review',
    );
    return '$_temp0';
  }

  @override
  String get opsOgx => 'OGX';

  @override
  String get opsIcx => 'ICX';

  @override
  String get opsUnknown => 'Unknown';

  @override
  String get opsDurationShort => 'Short';

  @override
  String get opsDurationMid => 'Mid';

  @override
  String get opsDurationLong => 'Long';

  @override
  String get opsStatusToBeSet => 'To be set';

  @override
  String get opsStatusUnpaid => 'Unpaid';

  @override
  String get opsStatusPartial => 'Partial';

  @override
  String get opsStatusPaid => 'Paid';

  @override
  String get opsStatusReapproved => 'Re-approved';

  @override
  String get dashPayNc => 'Pay DM';

  @override
  String get dashAddTodo => 'Add To-Do';

  @override
  String get dashOperations => 'Operations';

  @override
  String get dashStatistics => 'Statistics';

  @override
  String get opsReapprovedMark => 'Re-approved exchange participant';

  @override
  String get opsReapprovedTitle => 'Re-approved';

  @override
  String get opsReapprovedConfirm =>
      'This participant was re-approved. They owe nothing and this APD is not counted in the DM amount.';

  @override
  String get opsReapprovedBody => 'Owes nothing. Not counted in the DM amount.';

  @override
  String opsReapprovedBy(String name, String date) {
    return 'Marked by $name on $date';
  }

  @override
  String get opsReportedToNc => 'Reported to the DM?';

  @override
  String get opsNotReportedTitle => 'Not reported yet';

  @override
  String get opsNotReportedBody =>
      'You will get a notification until you answer Yes.';

  @override
  String get opsReapprovedUndo => 'Undo re-approved';

  @override
  String get opsReapprovedUndoTitle => 'Undo re-approved?';

  @override
  String get opsReapprovedUndoConfirm =>
      'The amount due goes back to what it was, and this APD counts again in the DM amount.';

  @override
  String get opsReapprovedSaved => 'Saved';

  @override
  String get opsRecordDisabledReapproved => 'Re-approved: nothing to collect.';

  @override
  String get opsMethodBank1 => 'UIB';

  @override
  String get opsMethodBank2 => 'Attijari';

  @override
  String get opsMethodCash => 'Cash';

  @override
  String get opsPettyCash => 'Petty Cash';

  @override
  String get opsReviewUnknownProgramme =>
      'GIS sent a programme the app does not know.';

  @override
  String get opsReviewUnknownDuration =>
      'GIS sent a duration the app does not know.';

  @override
  String get opsReviewStatusRegressed =>
      'The GIS status went back to an earlier step, for example from approved to accepted.';

  @override
  String get opsReviewFeeToBeSet =>
      'There is no fee for this category yet: VP Finance sets the amount due.';

  @override
  String get opsNeedsReview => 'Needs review';

  @override
  String get opsSearch => 'Search by name';

  @override
  String get opsSumDue => 'Total due';

  @override
  String get opsSumPaid => 'Paid';

  @override
  String get opsSumOutstanding => 'Outstanding';

  @override
  String get opsEmptyTitle => 'No participants';

  @override
  String get opsEmptyBody => 'Participants appear here after a GIS sync.';

  @override
  String get opsEmptyFiltered => 'Nobody matches these filters.';

  @override
  String get opsFilterCategory => 'Category';

  @override
  String get opsFilterDuration => 'Duration';

  @override
  String get opsFilterStatus => 'Payment status';

  @override
  String get opsFilterNeedsReview => 'Needs review only';

  @override
  String get opsFilterMonth => 'Month';

  @override
  String get opsThisMonth => 'This month';

  @override
  String get opsLastMonth => 'Last month';

  @override
  String get opsAllMonths => 'All months';

  @override
  String get opsPrevMonth => 'Previous month';

  @override
  String get opsNextMonth => 'Next month';

  @override
  String get opsProgrammeOther => 'Other';

  @override
  String opsMonthLoading(String month) {
    return 'Loading $month from AIESEC GIS…';
  }

  @override
  String opsMonthLoadFailed(String month) {
    return '$month could not be loaded from AIESEC GIS. You see what was already loaded.';
  }

  @override
  String get opsMonthNote =>
      'Approved for OGX, realized for ICX, in this month';

  @override
  String get opsSyncNow => 'Sync now';

  @override
  String get opsSyncDone => 'Sync finished';

  @override
  String get opsSyncNever => 'Never synced with AIESEC GIS yet';

  @override
  String opsSyncLast(String time) {
    return 'Last sync: $time';
  }

  @override
  String opsSyncResult(int added, int updated, int flagged) {
    return '$added new, $updated updated, $flagged to review';
  }

  @override
  String get opsSyncFailed => 'The last sync failed. Nothing was changed.';

  @override
  String get opsSyncDisabled =>
      'The GIS sync is turned off on the server. Ask the administrator to turn it on.';

  @override
  String get opsParticipant => 'Participant';

  @override
  String get opsAmounts => 'Amount due';

  @override
  String get opsAmountDue => 'Amount due';

  @override
  String get opsContract => 'Contract signed';

  @override
  String get opsContractUnknown => 'Not recorded yet.';

  @override
  String get opsYes => 'Yes';

  @override
  String get opsNo => 'No';

  @override
  String get opsOk => 'OK';

  @override
  String get opsSave => 'Save';

  @override
  String get opsSetAmountDue => 'Set amount due';

  @override
  String get opsCorrectAmountDue => 'Correct amount due';

  @override
  String get opsSetAmountDueBody =>
      'Only VP Finance can change it. The reason is kept in the audit log.';

  @override
  String opsAmountBelowPaid(String paid) {
    return 'At least $paid: already paid';
  }

  @override
  String get opsAmountDueSaved => 'Amount due saved';

  @override
  String get opsReason => 'Reason';

  @override
  String get opsRecordPayment => 'Record payment';

  @override
  String opsRecordOutstanding(String amount) {
    return 'Still to pay: $amount';
  }

  @override
  String opsAmountTooHigh(String amount) {
    return 'At most $amount: still to pay';
  }

  @override
  String get opsRecordDisabledVp =>
      'The amount due is not set yet. Set it first, then record payments.';

  @override
  String get opsRecordDisabledFm =>
      'The amount due is not set yet. VP Finance has to set it before payments can be recorded.';

  @override
  String get opsRecordDisabledPaid => 'Fully paid: nothing left to collect.';

  @override
  String get opsMethod => 'Paid into';

  @override
  String get opsMethodHelp =>
      'UIB or Attijari: a bank transfer, or virement. Cash: paid in cash.';

  @override
  String get opsPaymentDescription => 'Description';

  @override
  String get opsPaymentDescriptionHint =>
      'Anything useful, e.g. first instalment';

  @override
  String get opsContractHolder => 'Contract kept by';

  @override
  String get opsContractHolderNone => 'Nobody chosen';

  @override
  String get opsContractHolderPick => 'Who keeps the contract?';

  @override
  String get opsContractHolderClear => 'Remove person';

  @override
  String get opsCollectedBy => 'Collected by';

  @override
  String get opsCollectedByHelp =>
      'The LC member who holds this cash. Leave empty if it went straight into Petty Cash.';

  @override
  String get opsCollectedByNone => 'Nobody: straight into Petty Cash';

  @override
  String get opsCollectedByClear => 'Remove member';

  @override
  String opsConfirmSentence(String amount, String participant, String place) {
    return '$amount paid by $participant goes into $place.';
  }

  @override
  String opsConfirmSentenceMember(
    String amount,
    String participant,
    String member,
  ) {
    return '$amount paid by $participant is now held by $member.';
  }

  @override
  String opsConfirmMemberEffect(String member) {
    return '$member holds this LC cash until they hand it over.';
  }

  @override
  String get opsConfirmRevenue =>
      'Counted once as exchange revenue in the P&L.';

  @override
  String get opsPaymentRecorded => 'Payment recorded';

  @override
  String get opsPayments => 'Payments';

  @override
  String get opsNoPayments => 'No payments yet.';

  @override
  String opsHeldBy(String member) {
    return 'held by $member';
  }

  @override
  String get opsReverse => 'Reverse';

  @override
  String get opsReverseTitle => 'Reverse this payment?';

  @override
  String opsReverseBody(String amount) {
    return 'The $amount payment stays in the history, marked as reversed, and every balance goes back.';
  }

  @override
  String get opsReversed => 'Payment reversed';

  @override
  String opsReversalReason(String reason) {
    return 'Reason: $reason';
  }

  @override
  String get opsReverseRefusedTitle => 'This payment cannot be reversed';

  @override
  String opsReverseRefusedBody(String holder, String book) {
    return 'The cash was already handed over or spent: $holder now holds only $book TND. Reverse the handover first, or record a correction.';
  }

  @override
  String opsHandoverFrom(String member) {
    return 'Hand over cash from $member';
  }

  @override
  String get opsFromGis => 'From AIESEC GIS';

  @override
  String get opsFromGisNote =>
      'Read-only: these details come from AIESEC GIS and change with the next sync.';

  @override
  String get opsOpportunity => 'Opportunity';

  @override
  String get opsProgramme => 'Programme';

  @override
  String get opsDuration => 'Duration';

  @override
  String get opsGisStatus => 'GIS status';

  @override
  String get opsHostLc => 'Host LC';

  @override
  String get opsHomeLc => 'Home LC';

  @override
  String get opsApproved => 'Approved';

  @override
  String get opsRealized => 'Realized';

  @override
  String get opsSlot => 'Dates';

  @override
  String get opsApplicationId => 'Application ID';

  @override
  String get opsApplicantId => 'Applicant ID';

  @override
  String get opsOpportunityId => 'Opportunity ID';

  @override
  String get opsCreatedAt => 'Application created';

  @override
  String get opsSlotStart => 'Slot start';

  @override
  String get opsExperienceEnd => 'Experience ends';

  @override
  String get opsOpenPnl => 'See in the P&L';

  @override
  String get opsOpenPerson => 'Open person profile';

  @override
  String get opsBadge => 'Operations';

  @override
  String opsTxRowTitle(String participant) {
    return 'Exchange payment: $participant';
  }

  @override
  String get opsPersonSection => 'Exchange participation';

  @override
  String get attAdd => 'Add receipt';

  @override
  String get attPickerTitle => 'Add a receipt';

  @override
  String get attPickerMessage =>
      'JPG, PNG or PDF, up to 10 MB. Proof is optional: it never blocks saving or Done.';

  @override
  String get attTakePhoto => 'Take a photo';

  @override
  String get attTakePhotoHint => 'Opens the camera';

  @override
  String get attChooseImage => 'Choose a picture';

  @override
  String get attChooseImageHint => 'From the gallery';

  @override
  String get attChoosePdf => 'Choose a PDF';

  @override
  String get attChoosePdfHint => 'From your files';

  @override
  String attUploading(int percent) {
    return 'Uploading… $percent%';
  }

  @override
  String get attUploadFailed => 'Upload failed';

  @override
  String get attUploaded => 'Receipt added';

  @override
  String get attWrongType => 'Only JPG, PNG or PDF files can be attached.';

  @override
  String get attTooBig =>
      'This file is larger than 10 MB. Take a photo instead, or use a smaller PDF.';

  @override
  String get attCameraDenied =>
      'Camera access is off. Allow it in your phone\'s Settings to photograph receipts, or choose a file instead.';

  @override
  String get attPhotosDenied =>
      'Photo access is off. Allow it in your phone\'s Settings, or take a photo instead.';

  @override
  String get attNone => 'No receipt yet';

  @override
  String get attAddOnly =>
      'This record is Done: proof can be added, but not removed.';

  @override
  String get attRemove => 'Remove';

  @override
  String get attRemoveTitle => 'Remove this receipt?';

  @override
  String get attRemoveBody =>
      'The file is deleted. This is only possible while the record is Draft or Pending.';

  @override
  String get attRemoved => 'Receipt removed';

  @override
  String get attQueued => 'Uploaded when you save';

  @override
  String attSavedUploadFailed(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Saved, but $count receipts could not be uploaded. Add them again from the transaction.',
      one: 'Saved, but 1 receipt could not be uploaded. Add it again from the transaction.',
    );
    return '$_temp0';
  }

  @override
  String get attOpenFailed => 'Couldn\'t open the file. Try again.';

  @override
  String attProofCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Proof ($count)',
      zero: 'Proof',
    );
    return '$_temp0';
  }

  @override
  String get attPaymentProofTitle => 'Payment proof';

  @override
  String get attPaymentProofMessage =>
      'Payments are final, so proof can be added but never removed.';

  @override
  String get attClose => 'Close';

  @override
  String attOpen(String name) {
    return 'Open $name';
  }

  @override
  String get serverAddressTitle => 'Server address';

  @override
  String get serverAddressHelp =>
      'Test builds only. Enter the address of the computer running Lucky7, on the same Wi-Fi as this phone.';

  @override
  String get serverAddressLabel => 'Address';

  @override
  String get serverAddressHint => 'e.g. http://192.168.1.20:3000';

  @override
  String get serverAddressInvalid =>
      'Enter an address like http://192.168.1.20:3000';

  @override
  String get serverAddressTest => 'Test connection';

  @override
  String get serverAddressOk =>
      'Connected: the server and its database answer.';

  @override
  String get serverAddressUnreachable =>
      'Can\'t reach the server. Check the address, the Wi-Fi and the PC firewall.';

  @override
  String get serverAddressSave => 'Save';

  @override
  String get serverAddressReset => 'Use the default';

  @override
  String get serverAddressSaved => 'Server address saved';

  @override
  String serverAddressCurrent(String address) {
    return 'Server: $address';
  }

  @override
  String get serverAddressNotSet => 'Server: not set';

  @override
  String get serverAddressChange => 'Change';

  @override
  String get serverAddressRequired =>
      'Set the server address first: tap Change below.';

  @override
  String get ncTitle => 'DM';

  @override
  String get ncYearPrevious => 'Previous year';

  @override
  String get ncYearNext => 'Next year';

  @override
  String get ncHelp =>
      'Each month the LC owes the DM 798.180 TND plus a fee for every outgoing APD and every incoming realization counted from GIS. Only a payment is an expense.';

  @override
  String ncNoMonths(String year) {
    return 'No month to show for $year.';
  }

  @override
  String ncOwedIn(String year) {
    return 'Owed in $year';
  }

  @override
  String get ncPaid => 'Paid';

  @override
  String get ncLeft => 'Left to pay';

  @override
  String get ncDue => 'Amount due';

  @override
  String ncPayBy(String date) {
    return 'Pay by $date';
  }

  @override
  String get ncPayByLabel => 'Pay by';

  @override
  String ncPaidOn(String dates) {
    return 'Paid on $dates';
  }

  @override
  String get ncLate => 'Late';

  @override
  String get ncStatusNotCalculated => 'Not calculated';

  @override
  String get ncStatusUnpaid => 'Not paid';

  @override
  String get ncStatusPartial => 'Paid in part';

  @override
  String get ncStatusPaid => 'Paid';

  @override
  String get ncLineFixed => 'Fixed payment';

  @override
  String get ncChangePayBy => 'Change the pay-by date';

  @override
  String get ncPayByChanged => 'Pay-by date changed';

  @override
  String get ncChanged =>
      'GIS counts changed since this month was calculated. Recalculate to update the amount.';

  @override
  String ncUnpriced(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count participants could not be counted (no programme or no duration). Check them in Operations.',
      one: '1 participant could not be counted (no programme or no duration). Check it in Operations.',
    );
    return '$_temp0';
  }

  @override
  String get ncHowTitle => 'How it was calculated';

  @override
  String get ncHowTitleLive => 'Estimate from GIS';

  @override
  String ncCalculatedBy(String name) {
    return 'Calculated by $name';
  }

  @override
  String get ncCalculate => 'Calculate from GIS';

  @override
  String get ncRecalculate => 'Recalculate from GIS';

  @override
  String get ncCalculated => 'Month calculated';

  @override
  String get ncPaymentsTitle => 'Payments';

  @override
  String get ncNoPayments => 'No payment yet.';

  @override
  String get ncReverseTitle => 'Reverse this payment?';

  @override
  String get ncReverseBody =>
      'The expense and the money leaving the bank are cancelled with a reversal. The payment stays in the history.';

  @override
  String get ncReverse => 'Reverse';

  @override
  String get ncReversed => 'Payment reversed';

  @override
  String ncReversedLabel(String reason) {
    return 'Reversed: $reason';
  }

  @override
  String get ncRecordPayment => 'Record payment';

  @override
  String get ncPaymentSaved => 'Payment recorded';

  @override
  String ncPayHelp(String amount) {
    return '$amount left for this month. A part payment pays the fixed amount first.';
  }

  @override
  String get ncPayFrom => 'Paid from';

  @override
  String get todoTitle => 'To-Do';

  @override
  String get todoAdd => 'New item';

  @override
  String get todoEdit => 'Edit item';

  @override
  String get todoMine => 'Mine';

  @override
  String get todoEveryone => 'Everyone';

  @override
  String get todoEmptyTitle => 'Nothing to do';

  @override
  String get todoEmptyBody =>
      'Write down a purchase to make, money to collect or anything to remember.';

  @override
  String get todoLate => 'Late';

  @override
  String get todoToday => 'Today';

  @override
  String get todoUpcoming => 'Coming up';

  @override
  String get todoNoDate => 'No date';

  @override
  String todoShowDone(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Show $count done items',
      one: 'Show 1 done item',
    );
    return '$_temp0';
  }

  @override
  String get todoHideDone => 'Hide done items';

  @override
  String todoDue(String date) {
    return 'Due $date';
  }

  @override
  String get todoPriorityLow => 'Low';

  @override
  String get todoPriorityMedium => 'Medium';

  @override
  String get todoPriorityHigh => 'High';

  @override
  String get todoStatusTodo => 'To do';

  @override
  String get todoStatusInProgress => 'In progress';

  @override
  String get todoStatusDone => 'Done';

  @override
  String get todoSaved => 'Saved';

  @override
  String get todoDeleted => 'Deleted';

  @override
  String get todoDelete => 'Delete';

  @override
  String get todoNoMoneyHelp =>
      'A reminder only: no money is recorded. When it happens, record a transaction.';

  @override
  String get todoFieldTitle => 'What to do';

  @override
  String get todoFieldTitleHint => 'e.g. Collect 250 TND from Sami';

  @override
  String get todoTitleRequired => 'Write what to do';

  @override
  String get todoFieldDescription => 'Details';

  @override
  String get todoFieldDue => 'Due date';

  @override
  String get todoFieldPriority => 'Priority';

  @override
  String get todoFieldStatus => 'Status';

  @override
  String get todoFieldAmount => 'Expected amount';

  @override
  String get todoFieldAmountHelp =>
      'An estimate to remember. It is not recorded anywhere.';

  @override
  String get todoFieldPerson => 'Person';

  @override
  String get todoFieldPersonHelp =>
      'Who it is about, e.g. who to collect money from.';

  @override
  String get todoNoPerson => 'Nobody';

  @override
  String get todoFieldResponsible => 'Responsible';

  @override
  String get notifTitle => 'Notifications';

  @override
  String get notifEmptyTitle => 'All good';

  @override
  String get notifEmptyBody => 'Nothing needs your attention right now.';

  @override
  String get statsTitle => 'Statistics';

  @override
  String statsMonths(int count) {
    return '$count months';
  }

  @override
  String get statsIncomeVsExpenses => 'Income and expenses by month';

  @override
  String get statsIncome => 'Income';

  @override
  String get statsExpenses => 'Expenses';

  @override
  String get statsNet => 'Net result';

  @override
  String get statsAverages => 'Monthly average';

  @override
  String get statsBest => 'Best month';

  @override
  String get statsWorst => 'Weakest month';

  @override
  String get statsApdsTitle => 'APDs and realizations by month';

  @override
  String statsApdsRealizations(int apds, int realizations) {
    return '$apds APD · $realizations realized';
  }

  @override
  String get statsTopExpenses => 'Where the money goes';

  @override
  String get statsTopIncome => 'Where the money comes from';

  @override
  String get statsCollection => 'Exchange money collected';

  @override
  String statsCollected(String collected, String expected, String rate) {
    return '$collected of $expected · $rate%';
  }

  @override
  String get statsNothing => 'Nothing in this period.';

  @override
  String statsNc(String year) {
    return 'DM $year';
  }

  @override
  String statsChartSemantics(String months) {
    return 'Income and expenses by month: $months';
  }

  @override
  String get dashTodoNone => 'Nothing to do. Add a reminder.';

  @override
  String dashTodoOpen(int open, int overdue, int today) {
    return '$open open · $overdue late · $today today';
  }

  @override
  String get dashNcNothing => 'Nothing left to pay';

  @override
  String dashNcLeft(String amount) {
    return '$amount left to pay';
  }

  @override
  String get dashStatsHint => 'Trends, averages and where the money goes';

  @override
  String get exportTitle => 'Export data';

  @override
  String get exportMenuHint => 'An Excel file by email, for any period';

  @override
  String get exportIntro =>
      'Pick a period, what to include and any filters. Lucky7 builds an Excel file and opens your mail app with the file attached.';

  @override
  String get exportPeriod => 'Period';

  @override
  String get exportThisMonth => 'This month';

  @override
  String get exportLastMonth => 'Last month';

  @override
  String get exportThisYear => 'This year';

  @override
  String get exportLastYear => 'Last year';

  @override
  String get exportCustom => 'Choose dates';

  @override
  String exportFrom(String date) {
    return 'From $date';
  }

  @override
  String exportTo(String date) {
    return 'To $date';
  }

  @override
  String get exportWhat => 'What to include';

  @override
  String get exportEverything => 'Everything';

  @override
  String get exportEverythingHelp =>
      'Every section, one sheet each, with a summary first.';

  @override
  String get exportSecSummary => 'Summary';

  @override
  String get exportSecTransactions => 'Transactions';

  @override
  String get exportSecJournal => 'Journal lines';

  @override
  String get exportSecPnl => 'P&L';

  @override
  String get exportSecTreasury => 'Treasury operations';

  @override
  String get exportSecPeople => 'People and balances';

  @override
  String get exportSecExchange => 'Exchange and payments';

  @override
  String get exportSecDm => 'DM months and payments';

  @override
  String get exportSecTodos => 'To-Do';

  @override
  String get exportSecAccounts => 'Chart of Accounts';

  @override
  String get exportFilters => 'Filters';

  @override
  String exportFiltersOn(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Filters · $count on',
      one: 'Filters · 1 on',
    );
    return '$_temp0';
  }

  @override
  String get exportType => 'Type';

  @override
  String get exportIncome => 'Income';

  @override
  String get exportExpense => 'Expense';

  @override
  String get exportStatus => 'Status';

  @override
  String get exportDone => 'Done';

  @override
  String get exportPending => 'Pending';

  @override
  String get exportDraft => 'Draft';

  @override
  String get exportReversed => 'Reversed';

  @override
  String get exportPlace => 'Bank or cash';

  @override
  String get exportBank1 => 'UIB';

  @override
  String get exportBank2 => 'Attijari';

  @override
  String get exportPettyCash => 'Petty Cash';

  @override
  String get exportDirection => 'Exchange';

  @override
  String get exportAll => 'All';

  @override
  String get exportAccount => 'Account';

  @override
  String get exportAllAccounts => 'All accounts';

  @override
  String get exportPerson => 'Person';

  @override
  String get exportAllPeople => 'Everyone';

  @override
  String get exportSend => 'Export and send by email';

  @override
  String get exportSendHelp =>
      'Choose Gmail or any mail app, then the person to send it to.';

  @override
  String get exportReady => 'Excel file ready';

  @override
  String exportMailSubject(String from, String to) {
    return 'Lucky7 export, $from to $to';
  }

  @override
  String pnlCashTitle(String date) {
    return 'Bank and cash on $date';
  }

  @override
  String get pnlCashTotal => 'Total';

  @override
  String get budgetTitle => 'Budget';

  @override
  String get budgetImport => 'Import a budget';

  @override
  String get budgetEmptyTitle => 'No budget yet';

  @override
  String get budgetEmptyBody =>
      'Import the semester budget from Excel or PDF. Lucky7 then compares it with what really comes in and goes out.';

  @override
  String budgetTerm(String term) {
    return 'Term $term';
  }

  @override
  String get budgetResultSoFar => 'Result so far';

  @override
  String budgetPlannedSoFar(String amount) {
    return 'The plan expected $amount by now';
  }

  @override
  String get budgetAheadOfPlan => 'Ahead of plan';

  @override
  String get budgetBehindPlan => 'Behind plan';

  @override
  String budgetElapsed(int percent) {
    return '$percent% of the semester done';
  }

  @override
  String get budgetRevenue => 'Revenue';

  @override
  String get budgetCosts => 'Costs';

  @override
  String budgetOfPlanned(String amount) {
    return 'of $amount planned';
  }

  @override
  String budgetRevenueGood(String amount) {
    return 'On track: the plan expected $amount by now.';
  }

  @override
  String budgetRevenueBad(String amount) {
    return 'Behind: the plan expected $amount by now.';
  }

  @override
  String budgetCostsGood(String amount) {
    return 'Good job: under the $amount planned by now.';
  }

  @override
  String budgetCostsBad(String amount) {
    return 'Careful: above the $amount planned by now.';
  }

  @override
  String get budgetAdvice => 'Advice';

  @override
  String budgetShowAll(int count) {
    return 'Show all $count';
  }

  @override
  String get budgetShowLess => 'Show less';

  @override
  String get budgetByMonth => 'Month by month';

  @override
  String get budgetPlanned => 'Planned';

  @override
  String get budgetActual => 'Actual';

  @override
  String budgetChartSemantics(String details) {
    return 'Actual against planned by month: $details';
  }

  @override
  String get budgetRevenueAccounts => 'Revenue accounts';

  @override
  String get budgetCostAccounts => 'Cost accounts';

  @override
  String budgetActualOfPlanned(String actual, String planned) {
    return '$actual of $planned';
  }

  @override
  String get budgetStatusNoPlan => 'No plan';

  @override
  String get budgetStatusOnTrack => 'On track';

  @override
  String get budgetStatusAhead => 'Ahead';

  @override
  String get budgetStatusReached => 'Target reached';

  @override
  String get budgetStatusBehind => 'Behind';

  @override
  String get budgetStatusNear => 'Close to the limit';

  @override
  String get budgetStatusFast => 'Spending fast';

  @override
  String get budgetStatusOver => 'Over budget';

  @override
  String get budgetStatusUnplanned => 'No budget';

  @override
  String budgetEditTitle(String month) {
    return 'Planned for $month';
  }

  @override
  String get budgetEditReason => 'Why is it changing?';

  @override
  String get budgetEditSave => 'Save the amount';

  @override
  String get budgetEdited => 'Budget updated';

  @override
  String get budgetHistory => 'History';

  @override
  String get budgetHistoryNone => 'No change yet.';

  @override
  String get budgetHistoryImport => 'Imported';

  @override
  String get budgetImportIntro =>
      'Use the AIESEC budget template: one row per account, one column per month, in Excel (.xlsx) or a PDF of the same table. Empty cells count as 0.';

  @override
  String get budgetImportTerm => 'Which term?';

  @override
  String get budgetPickFile => 'Choose the budget file';

  @override
  String get budgetPickAnother => 'Choose another file';

  @override
  String budgetUnmatched(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count rows were not recognised',
      one: '1 row was not recognised',
    );
    return '$_temp0';
  }

  @override
  String budgetReplaces(String semester) {
    return 'This replaces the budget of $semester';
  }

  @override
  String get budgetReplacesBody => 'The old amounts stay in the history.';

  @override
  String budgetPreviewMonth(String revenue, String costs) {
    return 'Revenue $revenue · Costs $costs';
  }

  @override
  String budgetPreviewLines(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count accounts',
      one: '1 account',
    );
    return '$_temp0';
  }

  @override
  String budgetPreviewMonths(String from, String to) {
    return '$from to $to';
  }

  @override
  String budgetPreviewMatched(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count accounts read',
      one: '1 account read',
    );
    return '$_temp0';
  }

  @override
  String get budgetSave => 'Save the budget';

  @override
  String get budgetSaved => 'Budget saved';

  @override
  String get dashBudgetNone => 'Import the semester budget';

  @override
  String dashBudgetLine(
    String revenue,
    String revenuePlanned,
    String costs,
    String costsPlanned,
  ) {
    return 'Revenue $revenue of $revenuePlanned · Costs $costs of $costsPlanned';
  }

  @override
  String get pnlPeriodTerm => 'Term';

  @override
  String get exportThisTerm => 'This term';

  @override
  String get budgetSemesterTitle => 'Semester budget';

  @override
  String get budgetMenuHint => 'Planned against real, with advice';

  @override
  String errAndMore(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '…and $count more problems',
      one: '…and 1 more problem',
    );
    return '$_temp0';
  }

  @override
  String budgetSemesterN(int number) {
    return 'Semester $number';
  }

  @override
  String budgetNoneFor(String semester, String term) {
    return 'No budget for $semester, term $term';
  }

  @override
  String get budgetTermPrevious => 'Previous term';

  @override
  String get budgetTermNext => 'Next term';

  @override
  String budgetTermDates(int from, int to) {
    return '1 Feb $from to 31 Jan $to';
  }

  @override
  String get budgetStepWhich => 'Which term and semester?';

  @override
  String get budgetStepFile => 'Choose the file (Excel or PDF)';

  @override
  String get budgetStepCheck => 'Check what was read, then save';

  @override
  String get budgetReading => 'Reading the file…';

  @override
  String get budgetReadFailed => 'This file could not be read';

  @override
  String get budgetSaveFailed => 'The budget was not saved';

  @override
  String budgetSaveFor(String semester) {
    return 'Save as $semester';
  }

  @override
  String get budgetOpenPnl => 'Open the P&L for this semester';

  @override
  String get budgetSeeInPnl => 'See the records in the P&L';

  @override
  String get budgetWholeSemester => 'Whole semester';

  @override
  String budgetResultIn(String month) {
    return 'Result in $month';
  }

  @override
  String budgetMonthElapsed(int percent) {
    return '$percent% of the month done';
  }
}
