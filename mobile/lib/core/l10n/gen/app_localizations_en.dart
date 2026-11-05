// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appName => 'FinBardo';

  @override
  String get tabDashboard => 'Home';

  @override
  String get tabTransactions => 'Transactions';

  @override
  String get tabTreasury => 'Treasury';

  @override
  String get tabPeople => 'People';

  @override
  String get tabMore => 'More';

  @override
  String get loginTitle => 'Welcome back';

  @override
  String get loginSubtitle => 'Sign in to manage your LC finances';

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
  String get errorEmailRequired => 'Enter your email';

  @override
  String get errorEmailInvalid => 'Enter a valid email address';

  @override
  String get errorPasswordRequired => 'Enter your password';

  @override
  String signedInAs(String name) {
    return 'Signed in as $name';
  }

  @override
  String get roleVpFinance => 'VP Finance';

  @override
  String get roleFinanceManager => 'Finance Manager';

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
  String get moreUsers => 'Users (VP only)';

  @override
  String get moreDesignSystem => 'Design system';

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
  String get pressBackAgainToExit => 'Press back again to exit';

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
  String get savedSuccess => 'Saved';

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
  String get srcBank1 => 'Bank 1';

  @override
  String get srcBank2 => 'Bank 2';

  @override
  String get srcPettyCash => 'Petty Cash';

  @override
  String get srcCollectedByMember => 'Collected by a member';

  @override
  String get srcRefundFromMemberHeld => 'From money a member holds';

  @override
  String get srcPersonalFunds => 'Paid personally by a member';

  @override
  String get srcMemberHeld => 'From money a member holds';

  @override
  String get srcMemberAdvance => 'From a member\'s advance';

  @override
  String get txPayer => 'Who paid';

  @override
  String get txRefundedTo => 'Refunded to';

  @override
  String get txReceivedBy => 'Member who received it';

  @override
  String get txPayee => 'Recipient / supplier';

  @override
  String get txPaidBy => 'Member who paid';

  @override
  String get txMemberRefundedFrom => 'Member who paid the refund';

  @override
  String get txPersonRequired => 'Choose a person';

  @override
  String get txMemberRequired => 'Choose the member';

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
  String get txDescription => 'Description (optional)';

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
  String get sortBy => 'Sort';

  @override
  String get sortDateNewest => 'Date (newest first)';

  @override
  String get sortDateOldest => 'Date (oldest first)';

  @override
  String get sortAmountHigh => 'Amount (highest first)';

  @override
  String get sortAmountLow => 'Amount (lowest first)';

  @override
  String dayIncome(String amount) {
    return 'In $amount';
  }

  @override
  String dayExpense(String amount) {
    return 'Out $amount';
  }

  @override
  String dayNet(String amount) {
    return 'Net $amount';
  }

  @override
  String get txEmptyTitle => 'No transactions';

  @override
  String get txEmptyBody =>
      'Nothing for these filters. Change the dates or add a transaction.';

  @override
  String get txDetails => 'Details';

  @override
  String get txMoneyImpact => 'Money impact';

  @override
  String get txMoneyImpactNone => 'No money moves until it is Done.';

  @override
  String get txHistory => 'History';

  @override
  String get txJournal => 'Journal entries';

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
  String auditBy(String action, String name, String when) {
    return '$action by $name · $when';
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
  String flowPaidPersonally(String from, String to) {
    return '$from paid $to';
  }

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
  String get txAccountingHint => 'Journal entries, for advanced users';

  @override
  String get txDebit => 'Debit';

  @override
  String get txCredit => 'Credit';

  @override
  String get txReversalEntry => 'Reversal entry';

  @override
  String get txNote => 'Note';

  @override
  String get txProofAttached => 'Attached';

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
}
