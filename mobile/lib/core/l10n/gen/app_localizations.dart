import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'gen/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[Locale('en')];

  /// No description provided for @appName.
  ///
  /// In en, this message translates to:
  /// **'FinBardo'**
  String get appName;

  /// No description provided for @tabDashboard.
  ///
  /// In en, this message translates to:
  /// **'Home'**
  String get tabDashboard;

  /// No description provided for @tabTransactions.
  ///
  /// In en, this message translates to:
  /// **'Transactions'**
  String get tabTransactions;

  /// No description provided for @tabTreasury.
  ///
  /// In en, this message translates to:
  /// **'Treasury'**
  String get tabTreasury;

  /// No description provided for @tabPeople.
  ///
  /// In en, this message translates to:
  /// **'People'**
  String get tabPeople;

  /// No description provided for @tabMore.
  ///
  /// In en, this message translates to:
  /// **'More'**
  String get tabMore;

  /// No description provided for @loginTitle.
  ///
  /// In en, this message translates to:
  /// **'Welcome back'**
  String get loginTitle;

  /// No description provided for @loginSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Sign in to manage your LC finances'**
  String get loginSubtitle;

  /// No description provided for @emailLabel.
  ///
  /// In en, this message translates to:
  /// **'Email'**
  String get emailLabel;

  /// No description provided for @passwordLabel.
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get passwordLabel;

  /// No description provided for @showPassword.
  ///
  /// In en, this message translates to:
  /// **'Show password'**
  String get showPassword;

  /// No description provided for @hidePassword.
  ///
  /// In en, this message translates to:
  /// **'Hide password'**
  String get hidePassword;

  /// No description provided for @signIn.
  ///
  /// In en, this message translates to:
  /// **'Sign in'**
  String get signIn;

  /// No description provided for @signOut.
  ///
  /// In en, this message translates to:
  /// **'Sign out'**
  String get signOut;

  /// No description provided for @signOutConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Sign out?'**
  String get signOutConfirmTitle;

  /// No description provided for @signOutConfirmBody.
  ///
  /// In en, this message translates to:
  /// **'You will need your email and password to sign in again.'**
  String get signOutConfirmBody;

  /// No description provided for @sessionExpired.
  ///
  /// In en, this message translates to:
  /// **'Your session has expired. Please sign in again.'**
  String get sessionExpired;

  /// No description provided for @errorEmailRequired.
  ///
  /// In en, this message translates to:
  /// **'Enter your email'**
  String get errorEmailRequired;

  /// No description provided for @errorEmailInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid email address'**
  String get errorEmailInvalid;

  /// No description provided for @errorPasswordRequired.
  ///
  /// In en, this message translates to:
  /// **'Enter your password'**
  String get errorPasswordRequired;

  /// No description provided for @signedInAs.
  ///
  /// In en, this message translates to:
  /// **'Signed in as {name}'**
  String signedInAs(String name);

  /// No description provided for @roleVpFinance.
  ///
  /// In en, this message translates to:
  /// **'VP Finance'**
  String get roleVpFinance;

  /// No description provided for @roleFinanceManager.
  ///
  /// In en, this message translates to:
  /// **'Finance Manager'**
  String get roleFinanceManager;

  /// No description provided for @errNetwork.
  ///
  /// In en, this message translates to:
  /// **'Can\'t reach the server. Check your connection and try again.'**
  String get errNetwork;

  /// No description provided for @errTimeout.
  ///
  /// In en, this message translates to:
  /// **'The server took too long to answer. Try again.'**
  String get errTimeout;

  /// No description provided for @errUnauthorized.
  ///
  /// In en, this message translates to:
  /// **'Invalid email or password.'**
  String get errUnauthorized;

  /// No description provided for @errForbidden.
  ///
  /// In en, this message translates to:
  /// **'You don\'t have permission to do this.'**
  String get errForbidden;

  /// No description provided for @errNotFound.
  ///
  /// In en, this message translates to:
  /// **'This item doesn\'t exist anymore.'**
  String get errNotFound;

  /// No description provided for @errConflict.
  ///
  /// In en, this message translates to:
  /// **'This conflicts with existing data.'**
  String get errConflict;

  /// No description provided for @errRateLimited.
  ///
  /// In en, this message translates to:
  /// **'Too many attempts. Wait a minute and try again.'**
  String get errRateLimited;

  /// No description provided for @errServer.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong on the server. Try again later.'**
  String get errServer;

  /// No description provided for @errUnknown.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong. Try again.'**
  String get errUnknown;

  /// No description provided for @errValidation.
  ///
  /// In en, this message translates to:
  /// **'Some information is not valid.'**
  String get errValidation;

  /// No description provided for @retry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get retry;

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @confirm.
  ///
  /// In en, this message translates to:
  /// **'Confirm'**
  String get confirm;

  /// No description provided for @loading.
  ///
  /// In en, this message translates to:
  /// **'Loading'**
  String get loading;

  /// No description provided for @comingSoon.
  ///
  /// In en, this message translates to:
  /// **'Coming soon'**
  String get comingSoon;

  /// No description provided for @comingSoonBody.
  ///
  /// In en, this message translates to:
  /// **'This screen is part of a next step.'**
  String get comingSoonBody;

  /// No description provided for @emptyListTitle.
  ///
  /// In en, this message translates to:
  /// **'Nothing here yet'**
  String get emptyListTitle;

  /// No description provided for @emptyListBody.
  ///
  /// In en, this message translates to:
  /// **'Items you add will appear here.'**
  String get emptyListBody;

  /// No description provided for @errorTitle.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load this'**
  String get errorTitle;

  /// No description provided for @moreUsers.
  ///
  /// In en, this message translates to:
  /// **'Users (VP only)'**
  String get moreUsers;

  /// No description provided for @moreDesignSystem.
  ///
  /// In en, this message translates to:
  /// **'Design system'**
  String get moreDesignSystem;

  /// No description provided for @moreVersion.
  ///
  /// In en, this message translates to:
  /// **'Version {version}'**
  String moreVersion(String version);

  /// No description provided for @transactionTitle.
  ///
  /// In en, this message translates to:
  /// **'Transaction'**
  String get transactionTitle;

  /// No description provided for @personTitle.
  ///
  /// In en, this message translates to:
  /// **'Person'**
  String get personTitle;

  /// No description provided for @detailPlaceholder.
  ///
  /// In en, this message translates to:
  /// **'Details for {id}'**
  String detailPlaceholder(String id);

  /// No description provided for @pressBackAgainToExit.
  ///
  /// In en, this message translates to:
  /// **'Press back again to exit'**
  String get pressBackAgainToExit;

  /// No description provided for @statusDraft.
  ///
  /// In en, this message translates to:
  /// **'Draft'**
  String get statusDraft;

  /// No description provided for @statusPending.
  ///
  /// In en, this message translates to:
  /// **'Pending'**
  String get statusPending;

  /// No description provided for @statusDone.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get statusDone;

  /// No description provided for @statusVoided.
  ///
  /// In en, this message translates to:
  /// **'Reversed'**
  String get statusVoided;

  /// No description provided for @statusSemantics.
  ///
  /// In en, this message translates to:
  /// **'Status: {status}'**
  String statusSemantics(String status);

  /// No description provided for @amountPositive.
  ///
  /// In en, this message translates to:
  /// **'plus {amount} dinars'**
  String amountPositive(String amount);

  /// No description provided for @amountNegative.
  ///
  /// In en, this message translates to:
  /// **'minus {amount} dinars'**
  String amountNegative(String amount);

  /// No description provided for @amountNeutral.
  ///
  /// In en, this message translates to:
  /// **'{amount} dinars'**
  String amountNeutral(String amount);

  /// No description provided for @amountLabel.
  ///
  /// In en, this message translates to:
  /// **'Amount'**
  String get amountLabel;

  /// No description provided for @errorAmountRequired.
  ///
  /// In en, this message translates to:
  /// **'Enter an amount'**
  String get errorAmountRequired;

  /// No description provided for @errorAmountInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter an amount with at most 3 decimals'**
  String get errorAmountInvalid;

  /// No description provided for @errorAmountPositive.
  ///
  /// In en, this message translates to:
  /// **'The amount must be more than 0'**
  String get errorAmountPositive;

  /// No description provided for @savedSuccess.
  ///
  /// In en, this message translates to:
  /// **'Saved'**
  String get savedSuccess;

  /// No description provided for @personTypeMember.
  ///
  /// In en, this message translates to:
  /// **'LC member'**
  String get personTypeMember;

  /// No description provided for @personTypeOther.
  ///
  /// In en, this message translates to:
  /// **'Other person'**
  String get personTypeOther;

  /// No description provided for @snackSuccess.
  ///
  /// In en, this message translates to:
  /// **'Success'**
  String get snackSuccess;

  /// No description provided for @snackError.
  ///
  /// In en, this message translates to:
  /// **'Error'**
  String get snackError;

  /// No description provided for @snackInfo.
  ///
  /// In en, this message translates to:
  /// **'Information'**
  String get snackInfo;

  /// No description provided for @txNew.
  ///
  /// In en, this message translates to:
  /// **'New transaction'**
  String get txNew;

  /// No description provided for @txEdit.
  ///
  /// In en, this message translates to:
  /// **'Edit transaction'**
  String get txEdit;

  /// No description provided for @txSave.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get txSave;

  /// No description provided for @txSaved.
  ///
  /// In en, this message translates to:
  /// **'Transaction saved'**
  String get txSaved;

  /// No description provided for @txTypeIncome.
  ///
  /// In en, this message translates to:
  /// **'Income'**
  String get txTypeIncome;

  /// No description provided for @txTypeExpense.
  ///
  /// In en, this message translates to:
  /// **'Expense'**
  String get txTypeExpense;

  /// No description provided for @txTypeLabel.
  ///
  /// In en, this message translates to:
  /// **'Type'**
  String get txTypeLabel;

  /// No description provided for @txRefund.
  ///
  /// In en, this message translates to:
  /// **'Refund / Discount'**
  String get txRefund;

  /// No description provided for @txDate.
  ///
  /// In en, this message translates to:
  /// **'Date'**
  String get txDate;

  /// No description provided for @txAccount.
  ///
  /// In en, this message translates to:
  /// **'Account'**
  String get txAccount;

  /// No description provided for @txAccountRequired.
  ///
  /// In en, this message translates to:
  /// **'Choose an account'**
  String get txAccountRequired;

  /// No description provided for @txAccountSearch.
  ///
  /// In en, this message translates to:
  /// **'Search accounts'**
  String get txAccountSearch;

  /// No description provided for @txAccountNone.
  ///
  /// In en, this message translates to:
  /// **'No account matches'**
  String get txAccountNone;

  /// No description provided for @txPaymentSource.
  ///
  /// In en, this message translates to:
  /// **'Payment source'**
  String get txPaymentSource;

  /// No description provided for @txPaymentSourceIncome.
  ///
  /// In en, this message translates to:
  /// **'Where the money went'**
  String get txPaymentSourceIncome;

  /// No description provided for @txPaymentSourceRefund.
  ///
  /// In en, this message translates to:
  /// **'Where the money came from'**
  String get txPaymentSourceRefund;

  /// No description provided for @txPaymentSourceExpense.
  ///
  /// In en, this message translates to:
  /// **'Who paid / from where'**
  String get txPaymentSourceExpense;

  /// No description provided for @srcBank1.
  ///
  /// In en, this message translates to:
  /// **'Bank 1'**
  String get srcBank1;

  /// No description provided for @srcBank2.
  ///
  /// In en, this message translates to:
  /// **'Bank 2'**
  String get srcBank2;

  /// No description provided for @srcPettyCash.
  ///
  /// In en, this message translates to:
  /// **'Petty Cash'**
  String get srcPettyCash;

  /// No description provided for @srcCollectedByMember.
  ///
  /// In en, this message translates to:
  /// **'Collected by a member'**
  String get srcCollectedByMember;

  /// No description provided for @srcRefundFromMemberHeld.
  ///
  /// In en, this message translates to:
  /// **'From money a member holds'**
  String get srcRefundFromMemberHeld;

  /// No description provided for @srcPersonalFunds.
  ///
  /// In en, this message translates to:
  /// **'Paid personally by a member'**
  String get srcPersonalFunds;

  /// No description provided for @srcMemberHeld.
  ///
  /// In en, this message translates to:
  /// **'From money a member holds'**
  String get srcMemberHeld;

  /// No description provided for @srcMemberAdvance.
  ///
  /// In en, this message translates to:
  /// **'From a member\'s advance'**
  String get srcMemberAdvance;

  /// No description provided for @txPayer.
  ///
  /// In en, this message translates to:
  /// **'Who paid'**
  String get txPayer;

  /// No description provided for @txRefundedTo.
  ///
  /// In en, this message translates to:
  /// **'Refunded to'**
  String get txRefundedTo;

  /// No description provided for @txReceivedBy.
  ///
  /// In en, this message translates to:
  /// **'Member who received it'**
  String get txReceivedBy;

  /// No description provided for @txPayee.
  ///
  /// In en, this message translates to:
  /// **'Recipient / supplier'**
  String get txPayee;

  /// No description provided for @txPaidBy.
  ///
  /// In en, this message translates to:
  /// **'Member who paid'**
  String get txPaidBy;

  /// No description provided for @txMemberRefundedFrom.
  ///
  /// In en, this message translates to:
  /// **'Member who paid the refund'**
  String get txMemberRefundedFrom;

  /// No description provided for @txPersonRequired.
  ///
  /// In en, this message translates to:
  /// **'Choose a person'**
  String get txPersonRequired;

  /// No description provided for @txMemberRequired.
  ///
  /// In en, this message translates to:
  /// **'Choose the member'**
  String get txMemberRequired;

  /// No description provided for @txSourceRequired.
  ///
  /// In en, this message translates to:
  /// **'Choose a payment source'**
  String get txSourceRequired;

  /// No description provided for @txDoneNeeds.
  ///
  /// In en, this message translates to:
  /// **'A Done record needs every field below; save it as Draft or Pending to finish later.'**
  String get txDoneNeeds;

  /// No description provided for @txStatus.
  ///
  /// In en, this message translates to:
  /// **'Status'**
  String get txStatus;

  /// No description provided for @txResponsible.
  ///
  /// In en, this message translates to:
  /// **'Responsible user'**
  String get txResponsible;

  /// No description provided for @txResponsibleLocked.
  ///
  /// In en, this message translates to:
  /// **'Only VP Finance can change this'**
  String get txResponsibleLocked;

  /// No description provided for @txDescription.
  ///
  /// In en, this message translates to:
  /// **'Description (optional)'**
  String get txDescription;

  /// No description provided for @txProof.
  ///
  /// In en, this message translates to:
  /// **'Receipt / proof'**
  String get txProof;

  /// No description provided for @txProofComingSoon.
  ///
  /// In en, this message translates to:
  /// **'Uploads are coming soon'**
  String get txProofComingSoon;

  /// No description provided for @txNotEditable.
  ///
  /// In en, this message translates to:
  /// **'This record can\'t be edited'**
  String get txNotEditable;

  /// No description provided for @txNotEditableBody.
  ///
  /// In en, this message translates to:
  /// **'Done records are final. Reverse it instead, then create a corrected one.'**
  String get txNotEditableBody;

  /// No description provided for @txReversed.
  ///
  /// In en, this message translates to:
  /// **'Reversed'**
  String get txReversed;

  /// No description provided for @txStatusReversed.
  ///
  /// In en, this message translates to:
  /// **'Reversed'**
  String get txStatusReversed;

  /// No description provided for @personSearch.
  ///
  /// In en, this message translates to:
  /// **'Search people'**
  String get personSearch;

  /// No description provided for @personQuickAdd.
  ///
  /// In en, this message translates to:
  /// **'Add \"{name}\"'**
  String personQuickAdd(String name);

  /// No description provided for @personAddAsMember.
  ///
  /// In en, this message translates to:
  /// **'Add as LC member'**
  String get personAddAsMember;

  /// No description provided for @personAddAsOther.
  ///
  /// In en, this message translates to:
  /// **'Add as other person'**
  String get personAddAsOther;

  /// No description provided for @personNone.
  ///
  /// In en, this message translates to:
  /// **'Nobody found'**
  String get personNone;

  /// No description provided for @personClear.
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get personClear;

  /// No description provided for @choose.
  ///
  /// In en, this message translates to:
  /// **'Choose'**
  String get choose;

  /// No description provided for @filterToday.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get filterToday;

  /// No description provided for @filterYesterday.
  ///
  /// In en, this message translates to:
  /// **'Yesterday'**
  String get filterYesterday;

  /// No description provided for @filterThisWeek.
  ///
  /// In en, this message translates to:
  /// **'This week'**
  String get filterThisWeek;

  /// No description provided for @filterThisMonth.
  ///
  /// In en, this message translates to:
  /// **'This month'**
  String get filterThisMonth;

  /// No description provided for @filterCustom.
  ///
  /// In en, this message translates to:
  /// **'Custom'**
  String get filterCustom;

  /// No description provided for @filterPreviousDay.
  ///
  /// In en, this message translates to:
  /// **'Previous day'**
  String get filterPreviousDay;

  /// No description provided for @filterNextDay.
  ///
  /// In en, this message translates to:
  /// **'Next day'**
  String get filterNextDay;

  /// No description provided for @filters.
  ///
  /// In en, this message translates to:
  /// **'Filters'**
  String get filters;

  /// No description provided for @filtersApply.
  ///
  /// In en, this message translates to:
  /// **'Apply'**
  String get filtersApply;

  /// No description provided for @filtersReset.
  ///
  /// In en, this message translates to:
  /// **'Reset'**
  String get filtersReset;

  /// No description provided for @filterAny.
  ///
  /// In en, this message translates to:
  /// **'Any'**
  String get filterAny;

  /// No description provided for @filterPerson.
  ///
  /// In en, this message translates to:
  /// **'Payer / payee'**
  String get filterPerson;

  /// No description provided for @filterProof.
  ///
  /// In en, this message translates to:
  /// **'Proof'**
  String get filterProof;

  /// No description provided for @filterProofYes.
  ///
  /// In en, this message translates to:
  /// **'With proof'**
  String get filterProofYes;

  /// No description provided for @filterProofNo.
  ///
  /// In en, this message translates to:
  /// **'Without proof'**
  String get filterProofNo;

  /// No description provided for @filterResponsibleMe.
  ///
  /// In en, this message translates to:
  /// **'Me'**
  String get filterResponsibleMe;

  /// No description provided for @search.
  ///
  /// In en, this message translates to:
  /// **'Search by person or description'**
  String get search;

  /// No description provided for @sortBy.
  ///
  /// In en, this message translates to:
  /// **'Sort'**
  String get sortBy;

  /// No description provided for @sortDateNewest.
  ///
  /// In en, this message translates to:
  /// **'Date (newest first)'**
  String get sortDateNewest;

  /// No description provided for @sortDateOldest.
  ///
  /// In en, this message translates to:
  /// **'Date (oldest first)'**
  String get sortDateOldest;

  /// No description provided for @sortAmountHigh.
  ///
  /// In en, this message translates to:
  /// **'Amount (highest first)'**
  String get sortAmountHigh;

  /// No description provided for @sortAmountLow.
  ///
  /// In en, this message translates to:
  /// **'Amount (lowest first)'**
  String get sortAmountLow;

  /// No description provided for @dayIncome.
  ///
  /// In en, this message translates to:
  /// **'In {amount}'**
  String dayIncome(String amount);

  /// No description provided for @dayExpense.
  ///
  /// In en, this message translates to:
  /// **'Out {amount}'**
  String dayExpense(String amount);

  /// No description provided for @dayNet.
  ///
  /// In en, this message translates to:
  /// **'Net {amount}'**
  String dayNet(String amount);

  /// No description provided for @txEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No transactions'**
  String get txEmptyTitle;

  /// No description provided for @txEmptyBody.
  ///
  /// In en, this message translates to:
  /// **'Nothing for these filters. Change the dates or add a transaction.'**
  String get txEmptyBody;

  /// No description provided for @txDetails.
  ///
  /// In en, this message translates to:
  /// **'Details'**
  String get txDetails;

  /// No description provided for @txMoneyImpact.
  ///
  /// In en, this message translates to:
  /// **'Money impact'**
  String get txMoneyImpact;

  /// No description provided for @txMoneyImpactNone.
  ///
  /// In en, this message translates to:
  /// **'No money moves until it is Done.'**
  String get txMoneyImpactNone;

  /// No description provided for @txHistory.
  ///
  /// In en, this message translates to:
  /// **'History'**
  String get txHistory;

  /// No description provided for @txJournal.
  ///
  /// In en, this message translates to:
  /// **'Journal entries'**
  String get txJournal;

  /// No description provided for @txMarkDone.
  ///
  /// In en, this message translates to:
  /// **'Mark as Done'**
  String get txMarkDone;

  /// No description provided for @txMarkDoneTitle.
  ///
  /// In en, this message translates to:
  /// **'Mark as Done?'**
  String get txMarkDoneTitle;

  /// No description provided for @txMarkDoneBody.
  ///
  /// In en, this message translates to:
  /// **'This records the money movement and can\'t be edited afterwards:\n{impact}'**
  String txMarkDoneBody(String impact);

  /// No description provided for @txMarkedDone.
  ///
  /// In en, this message translates to:
  /// **'Marked as Done'**
  String get txMarkedDone;

  /// No description provided for @txReverse.
  ///
  /// In en, this message translates to:
  /// **'Reverse'**
  String get txReverse;

  /// No description provided for @txReverseTitle.
  ///
  /// In en, this message translates to:
  /// **'Reverse this transaction?'**
  String get txReverseTitle;

  /// No description provided for @txReverseBody.
  ///
  /// In en, this message translates to:
  /// **'A reversal entry cancels its money impact. The original stays in the history.'**
  String get txReverseBody;

  /// No description provided for @txReverseReason.
  ///
  /// In en, this message translates to:
  /// **'Reason'**
  String get txReverseReason;

  /// No description provided for @txReverseReasonRequired.
  ///
  /// In en, this message translates to:
  /// **'A reason is required'**
  String get txReverseReasonRequired;

  /// No description provided for @txReversedDone.
  ///
  /// In en, this message translates to:
  /// **'Transaction reversed'**
  String get txReversedDone;

  /// No description provided for @impLocation.
  ///
  /// In en, this message translates to:
  /// **'{name}'**
  String impLocation(String name);

  /// No description provided for @impMemberHeld.
  ///
  /// In en, this message translates to:
  /// **'Held by {name}'**
  String impMemberHeld(String name);

  /// No description provided for @impMemberAdvance.
  ///
  /// In en, this message translates to:
  /// **'Advance to {name}'**
  String impMemberAdvance(String name);

  /// No description provided for @impOwedToMember.
  ///
  /// In en, this message translates to:
  /// **'Owed to {name}'**
  String impOwedToMember(String name);

  /// No description provided for @aMember.
  ///
  /// In en, this message translates to:
  /// **'a member'**
  String get aMember;

  /// No description provided for @auditCreate.
  ///
  /// In en, this message translates to:
  /// **'Created'**
  String get auditCreate;

  /// No description provided for @auditUpdate.
  ///
  /// In en, this message translates to:
  /// **'Updated'**
  String get auditUpdate;

  /// No description provided for @auditStatus.
  ///
  /// In en, this message translates to:
  /// **'Status changed'**
  String get auditStatus;

  /// No description provided for @auditReverse.
  ///
  /// In en, this message translates to:
  /// **'Reversed'**
  String get auditReverse;

  /// No description provided for @auditOther.
  ///
  /// In en, this message translates to:
  /// **'{action}'**
  String auditOther(String action);

  /// No description provided for @auditBy.
  ///
  /// In en, this message translates to:
  /// **'{action} by {name} · {when}'**
  String auditBy(String action, String name, String when);

  /// No description provided for @txTitle.
  ///
  /// In en, this message translates to:
  /// **'{type} · {account}'**
  String txTitle(String type, String account);

  /// No description provided for @txFlowTitle.
  ///
  /// In en, this message translates to:
  /// **'Money flow'**
  String get txFlowTitle;

  /// No description provided for @flowNotChosen.
  ///
  /// In en, this message translates to:
  /// **'Not chosen yet'**
  String get flowNotChosen;

  /// No description provided for @flowHeldNote.
  ///
  /// In en, this message translates to:
  /// **'Held for the LC until it is handed over'**
  String get flowHeldNote;

  /// No description provided for @flowOwesNote.
  ///
  /// In en, this message translates to:
  /// **'The LC owes {name}'**
  String flowOwesNote(String name);

  /// No description provided for @flowAdvanceNote.
  ///
  /// In en, this message translates to:
  /// **'From {name}\'s advance'**
  String flowAdvanceNote(String name);

  /// No description provided for @flowHeldSpendNote.
  ///
  /// In en, this message translates to:
  /// **'From money {name} holds for the LC'**
  String flowHeldSpendNote(String name);

  /// No description provided for @flowRefundNote.
  ///
  /// In en, this message translates to:
  /// **'Money going out of the LC'**
  String get flowRefundNote;

  /// No description provided for @flowPaidPersonally.
  ///
  /// In en, this message translates to:
  /// **'{from} paid {to}'**
  String flowPaidPersonally(String from, String to);

  /// No description provided for @semIncomeToLocation.
  ///
  /// In en, this message translates to:
  /// **'{from} paid {amount} into {to}'**
  String semIncomeToLocation(String from, String amount, String to);

  /// No description provided for @semIncomeHeld.
  ///
  /// In en, this message translates to:
  /// **'{from} paid {amount}, held by {to} for the LC'**
  String semIncomeHeld(String from, String amount, String to);

  /// No description provided for @semExpenseFromLocation.
  ///
  /// In en, this message translates to:
  /// **'{amount} paid from {from} to {to}'**
  String semExpenseFromLocation(String amount, String from, String to);

  /// No description provided for @semPaidPersonally.
  ///
  /// In en, this message translates to:
  /// **'{from} paid {to} {amount} personally. The LC owes {from}'**
  String semPaidPersonally(String from, String to, String amount);

  /// No description provided for @semFromHeld.
  ///
  /// In en, this message translates to:
  /// **'{from} paid {to} {amount} from money held for the LC'**
  String semFromHeld(String from, String to, String amount);

  /// No description provided for @semFromAdvance.
  ///
  /// In en, this message translates to:
  /// **'{from} paid {to} {amount} from their advance'**
  String semFromAdvance(String from, String to, String amount);

  /// No description provided for @semRefund.
  ///
  /// In en, this message translates to:
  /// **'{amount} refunded from {from} to {to}'**
  String semRefund(String amount, String from, String to);

  /// No description provided for @amountReversed.
  ///
  /// In en, this message translates to:
  /// **'{amount} dinars, reversed'**
  String amountReversed(String amount);

  /// No description provided for @txReversedBy.
  ///
  /// In en, this message translates to:
  /// **'Reversed by {name} · {when}'**
  String txReversedBy(String name, String when);

  /// No description provided for @txReversedNoActor.
  ///
  /// In en, this message translates to:
  /// **'This transaction was reversed'**
  String get txReversedNoActor;

  /// No description provided for @txReasonMissing.
  ///
  /// In en, this message translates to:
  /// **'No reason recorded'**
  String get txReasonMissing;

  /// No description provided for @txReversedHint.
  ///
  /// In en, this message translates to:
  /// **'Its money impact was cancelled by a reversal entry.'**
  String get txReversedHint;

  /// No description provided for @txAccounting.
  ///
  /// In en, this message translates to:
  /// **'Accounting details'**
  String get txAccounting;

  /// No description provided for @txAccountingHint.
  ///
  /// In en, this message translates to:
  /// **'Journal entries, for advanced users'**
  String get txAccountingHint;

  /// No description provided for @txDebit.
  ///
  /// In en, this message translates to:
  /// **'Debit'**
  String get txDebit;

  /// No description provided for @txCredit.
  ///
  /// In en, this message translates to:
  /// **'Credit'**
  String get txCredit;

  /// No description provided for @txReversalEntry.
  ///
  /// In en, this message translates to:
  /// **'Reversal entry'**
  String get txReversalEntry;

  /// No description provided for @txNote.
  ///
  /// In en, this message translates to:
  /// **'Note'**
  String get txNote;

  /// No description provided for @txProofAttached.
  ///
  /// In en, this message translates to:
  /// **'Attached'**
  String get txProofAttached;

  /// No description provided for @txBalanceEffect.
  ///
  /// In en, this message translates to:
  /// **'Effect on balances: {impact}'**
  String txBalanceEffect(String impact);

  /// No description provided for @auditCreatedAs.
  ///
  /// In en, this message translates to:
  /// **'Created as {status}'**
  String auditCreatedAs(String status);

  /// No description provided for @auditEdited.
  ///
  /// In en, this message translates to:
  /// **'Edited'**
  String get auditEdited;

  /// No description provided for @auditStatusFromTo.
  ///
  /// In en, this message translates to:
  /// **'{from} → {to}'**
  String auditStatusFromTo(String from, String to);

  /// No description provided for @auditReversedReason.
  ///
  /// In en, this message translates to:
  /// **'Reversed · {reason}'**
  String auditReversedReason(String reason);

  /// No description provided for @auditResponsibleChanged.
  ///
  /// In en, this message translates to:
  /// **'Responsible user changed'**
  String get auditResponsibleChanged;

  /// No description provided for @auditMeta.
  ///
  /// In en, this message translates to:
  /// **'{name} · {when}'**
  String auditMeta(String name, String when);

  /// No description provided for @expandSemantics.
  ///
  /// In en, this message translates to:
  /// **'{title}, {state}'**
  String expandSemantics(String title, String state);

  /// No description provided for @expanded.
  ///
  /// In en, this message translates to:
  /// **'expanded'**
  String get expanded;

  /// No description provided for @collapsed.
  ///
  /// In en, this message translates to:
  /// **'collapsed'**
  String get collapsed;

  /// No description provided for @sortTooltip.
  ///
  /// In en, this message translates to:
  /// **'Sort: {sort}'**
  String sortTooltip(String sort);

  /// No description provided for @txEditShort.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get txEditShort;

  /// No description provided for @txIfDone.
  ///
  /// In en, this message translates to:
  /// **'If marked as Done: {impact}'**
  String txIfDone(String impact);

  /// No description provided for @txDoneMissing.
  ///
  /// In en, this message translates to:
  /// **'Add {fields} to mark it as Done'**
  String txDoneMissing(String fields);

  /// No description provided for @txComplete.
  ///
  /// In en, this message translates to:
  /// **'Complete'**
  String get txComplete;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
