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
  String get tabOperations => 'Operations';

  @override
  String get loginTitle => 'Welcome back';

  @override
  String get loginSubtitle => 'Sign in to manage your LC finances';

  @override
  String get loginTagline => 'Clear, honest money for your LC.';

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
  String get srcCash => 'Cash';

  @override
  String get txOptional => 'Optional';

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
  String get txSummaryNet => 'Net';

  @override
  String get txSummaryDoneOnly => 'Done only';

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

  @override
  String get locBank1 => 'Bank Account 1';

  @override
  String get locBank2 => 'Bank Account 2';

  @override
  String get locPettyCash => 'Petty Cash';

  @override
  String get trTotal => 'Treasury total';

  @override
  String get trTotalExplain =>
      'Bank Account 1 + Bank Account 2 + Petty Cash. Money held by people is not included.';

  @override
  String get trBankCaption => 'Bank account';

  @override
  String get trPettyCashCaption => 'Cash box — not a bank account';

  @override
  String trBookBalance(String amount) {
    return 'Book balance $amount';
  }

  @override
  String get trActions => 'Operations';

  @override
  String get trEmptyTitle => 'Nothing recorded yet';

  @override
  String get trEmptyBody =>
      'All three locations are at zero. VP Finance starts by setting each opening balance (open a location).';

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
  String get trAdvancesTitle => 'Outstanding advances';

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
  String get trSuspenseTitle => 'Treasury corrections (suspense)';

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
  String get opHandover => 'Handover';

  @override
  String get opReimburse => 'Reimburse';

  @override
  String get opAdvance => 'Advance';

  @override
  String get opAdvanceReturn => 'Advance return';

  @override
  String get opAdvanceSettle => 'Settle advance';

  @override
  String get opReturnAdvance => 'Return advance';

  @override
  String get opOpeningBalance => 'Opening balance';

  @override
  String get opReconcile => 'Reconcile';

  @override
  String get mvLoanReceived => 'Loan received';

  @override
  String get mvLoanRepaid => 'Loan repaid';

  @override
  String get mvCorrectionIn => 'Correction (in)';

  @override
  String get mvCorrectionOut => 'Correction (out)';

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
      'An unexplained difference. Needs a reason; kept in suspense until explained.';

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
      'Move money between Bank Account 1, Bank Account 2 and Petty Cash.';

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
      'Give LC money to a member before they spend it. It becomes an expense only when they record what they spent.';

  @override
  String get introAdvanceReturn => 'Return unused advance money to a location.';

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
      'Record each one in the transaction book as a Done expense with payment source \"Member advance\". Then return the unused money here.';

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
    return 'At most $amount (what the member holds)';
  }

  @override
  String opMoreThanAdvance(String amount) {
    return 'At most $amount (the open advance)';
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
      'Enter the balance this location had when FinBardo started. It can be set once.';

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
    return 'At most $amount (still owed)';
  }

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
  String get recExpected => 'Expected (book)';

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
      'Saved as under investigation. Nothing is posted until VP Finance decides.';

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
  String get recResolveBody =>
      'The difference was explained. Nothing is posted.';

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
  String get personEmail => 'Email (optional)';

  @override
  String get personEmailInvalid => 'Enter a valid email';

  @override
  String get personPhone => 'Phone (optional)';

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
      'Balances are computed from posted records and can\'t be edited by hand.';

  @override
  String get pnlTitle => 'P&L report';

  @override
  String get pnlPeriod => 'Period';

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
  String get pnlPickRange => 'Pick dates';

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
  String get pnlEmptyTitle => 'Nothing posted in this period';

  @override
  String get pnlEmptyBody => 'Only Done income and expenses appear here.';

  @override
  String get pnlExcludedTitle => 'What is not counted';

  @override
  String get pnlExcludedBody =>
      'Only money that really came in or went out (Done records) is counted. Drafts, Pending reminders, transfers between Bank 1, Bank 2 and Petty Cash, handovers, reimbursements, advances not yet spent and obligations that are not paid yet are left out. Bank and cash balances are on the Treasury tab.';

  @override
  String get pnlAccountTotal => 'Total for the period';

  @override
  String get pnlNoEntries => 'No posted entries in this period';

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
  String get dashTreasury => 'Treasury';

  @override
  String get dashTreasuryTotal => 'Total in bank and cash';

  @override
  String get dashMembersTitle => 'With members (not in the total)';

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
  String get dashNet => 'Net';

  @override
  String get dashTrend => 'Net result, last 6 months';

  @override
  String dashTrendSemantics(String values) {
    return 'Net result by month: $values';
  }

  @override
  String get dashOpenPnl => 'Open P&L';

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
  String get dashComingSoonTitle => 'Coming soon';

  @override
  String get dashModNc => 'National Committee';

  @override
  String get dashModBudget => 'Semester budget';

  @override
  String get dashModScenarios => 'Event scenarios';

  @override
  String get dashModForecast => 'Cash-flow forecast';

  @override
  String get dashComingSoonBadge => 'Coming soon';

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
  String get opsMethodBank1 => 'Bank 1';

  @override
  String get opsMethodBank2 => 'Bank 2';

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
      'The GIS status went back (for example from approved to an earlier step).';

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
    return 'Cannot be less than what was already paid ($paid)';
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
    return 'More than what is still to pay ($amount)';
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
  String get opsCollectedBy => 'Collected by (optional)';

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
  String get attPdf => 'PDF';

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
      'Payments are posted, so proof can be added but never removed.';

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
      'Test builds only. Enter the address of the computer running FinBardo, on the same Wi-Fi as this phone.';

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
      'Set the server address first (tap Change below).';
}
