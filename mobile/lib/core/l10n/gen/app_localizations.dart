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

  /// No description provided for @tabOperations.
  ///
  /// In en, this message translates to:
  /// **'Operations'**
  String get tabOperations;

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

  /// No description provided for @loginTagline.
  ///
  /// In en, this message translates to:
  /// **'Clear, honest money for your LC.'**
  String get loginTagline;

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

  /// No description provided for @srcCash.
  ///
  /// In en, this message translates to:
  /// **'Cash'**
  String get srcCash;

  /// No description provided for @txOptional.
  ///
  /// In en, this message translates to:
  /// **'Optional'**
  String get txOptional;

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
  /// **'Collected by member'**
  String get txReceivedBy;

  /// No description provided for @txPayee.
  ///
  /// In en, this message translates to:
  /// **'Recipient / supplier'**
  String get txPayee;

  /// No description provided for @txPaidBy.
  ///
  /// In en, this message translates to:
  /// **'Paid by member'**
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

  /// No description provided for @txEmptyToday.
  ///
  /// In en, this message translates to:
  /// **'No transactions today'**
  String get txEmptyToday;

  /// No description provided for @txEmptyYesterday.
  ///
  /// In en, this message translates to:
  /// **'No transactions yesterday'**
  String get txEmptyYesterday;

  /// No description provided for @txEmptyWeek.
  ///
  /// In en, this message translates to:
  /// **'No transactions this week'**
  String get txEmptyWeek;

  /// No description provided for @txEmptyMonth.
  ///
  /// In en, this message translates to:
  /// **'No transactions this month'**
  String get txEmptyMonth;

  /// No description provided for @txEmptyHint.
  ///
  /// In en, this message translates to:
  /// **'Add one with the + button, or change the dates.'**
  String get txEmptyHint;

  /// No description provided for @txSummaryIn.
  ///
  /// In en, this message translates to:
  /// **'In'**
  String get txSummaryIn;

  /// No description provided for @txSummaryOut.
  ///
  /// In en, this message translates to:
  /// **'Out'**
  String get txSummaryOut;

  /// No description provided for @txSummaryNet.
  ///
  /// In en, this message translates to:
  /// **'Net'**
  String get txSummaryNet;

  /// No description provided for @txSummaryDoneOnly.
  ///
  /// In en, this message translates to:
  /// **'Done only'**
  String get txSummaryDoneOnly;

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

  /// No description provided for @locBank1.
  ///
  /// In en, this message translates to:
  /// **'Bank Account 1'**
  String get locBank1;

  /// No description provided for @locBank2.
  ///
  /// In en, this message translates to:
  /// **'Bank Account 2'**
  String get locBank2;

  /// No description provided for @locPettyCash.
  ///
  /// In en, this message translates to:
  /// **'Petty Cash'**
  String get locPettyCash;

  /// No description provided for @trTotal.
  ///
  /// In en, this message translates to:
  /// **'Treasury total'**
  String get trTotal;

  /// No description provided for @trTotalExplain.
  ///
  /// In en, this message translates to:
  /// **'Bank Account 1 + Bank Account 2 + Petty Cash. Money held by people is not included.'**
  String get trTotalExplain;

  /// No description provided for @trBankCaption.
  ///
  /// In en, this message translates to:
  /// **'Bank account'**
  String get trBankCaption;

  /// No description provided for @trPettyCashCaption.
  ///
  /// In en, this message translates to:
  /// **'Cash box — not a bank account'**
  String get trPettyCashCaption;

  /// No description provided for @trBookBalance.
  ///
  /// In en, this message translates to:
  /// **'Book balance {amount}'**
  String trBookBalance(String amount);

  /// No description provided for @trActions.
  ///
  /// In en, this message translates to:
  /// **'Operations'**
  String get trActions;

  /// No description provided for @trEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'Nothing recorded yet'**
  String get trEmptyTitle;

  /// No description provided for @trEmptyBody.
  ///
  /// In en, this message translates to:
  /// **'All three locations are at zero. VP Finance starts by setting each opening balance (open a location).'**
  String get trEmptyBody;

  /// No description provided for @trPeopleTitle.
  ///
  /// In en, this message translates to:
  /// **'Held by people — not in treasury'**
  String get trPeopleTitle;

  /// No description provided for @trPeopleExplain.
  ///
  /// In en, this message translates to:
  /// **'These balances are tracked per person and are never added to the treasury total.'**
  String get trPeopleExplain;

  /// No description provided for @trHeldTitle.
  ///
  /// In en, this message translates to:
  /// **'Money held by members'**
  String get trHeldTitle;

  /// No description provided for @trOwedTitle.
  ///
  /// In en, this message translates to:
  /// **'Owed to members'**
  String get trOwedTitle;

  /// No description provided for @trAdvancesTitle.
  ///
  /// In en, this message translates to:
  /// **'Outstanding advances'**
  String get trAdvancesTitle;

  /// No description provided for @trHeldExplain.
  ///
  /// In en, this message translates to:
  /// **'LC money members collected and have not handed over yet.'**
  String get trHeldExplain;

  /// No description provided for @trOwedExplain.
  ///
  /// In en, this message translates to:
  /// **'Expenses members paid with their own money that the LC has not reimbursed yet.'**
  String get trOwedExplain;

  /// No description provided for @trAdvancesExplain.
  ///
  /// In en, this message translates to:
  /// **'LC money given to members before they spend it, not yet settled.'**
  String get trAdvancesExplain;

  /// No description provided for @trNobody.
  ///
  /// In en, this message translates to:
  /// **'Nobody right now.'**
  String get trNobody;

  /// No description provided for @trSuspenseTitle.
  ///
  /// In en, this message translates to:
  /// **'Treasury corrections (suspense)'**
  String get trSuspenseTitle;

  /// No description provided for @trSuspenseBody.
  ///
  /// In en, this message translates to:
  /// **'Corrections recorded with a reason but not explained by a transaction yet. Find the cause, then record the real transaction and reverse the correction.'**
  String get trSuspenseBody;

  /// No description provided for @trLoansTitle.
  ///
  /// In en, this message translates to:
  /// **'Loans payable'**
  String get trLoansTitle;

  /// No description provided for @trLoansBody.
  ///
  /// In en, this message translates to:
  /// **'Money borrowed by the LC and not repaid yet. It is not income.'**
  String get trLoansBody;

  /// No description provided for @trNotInTotal.
  ///
  /// In en, this message translates to:
  /// **'{amount} — shown for control, not part of the treasury total.'**
  String trNotInTotal(String amount);

  /// No description provided for @opTransfer.
  ///
  /// In en, this message translates to:
  /// **'Transfer'**
  String get opTransfer;

  /// No description provided for @opDeposit.
  ///
  /// In en, this message translates to:
  /// **'Deposit'**
  String get opDeposit;

  /// No description provided for @opWithdrawal.
  ///
  /// In en, this message translates to:
  /// **'Withdrawal'**
  String get opWithdrawal;

  /// No description provided for @opHandover.
  ///
  /// In en, this message translates to:
  /// **'Handover'**
  String get opHandover;

  /// No description provided for @opReimburse.
  ///
  /// In en, this message translates to:
  /// **'Reimburse'**
  String get opReimburse;

  /// No description provided for @opAdvance.
  ///
  /// In en, this message translates to:
  /// **'Advance'**
  String get opAdvance;

  /// No description provided for @opAdvanceReturn.
  ///
  /// In en, this message translates to:
  /// **'Advance return'**
  String get opAdvanceReturn;

  /// No description provided for @opAdvanceSettle.
  ///
  /// In en, this message translates to:
  /// **'Settle advance'**
  String get opAdvanceSettle;

  /// No description provided for @opReturnAdvance.
  ///
  /// In en, this message translates to:
  /// **'Return advance'**
  String get opReturnAdvance;

  /// No description provided for @opOpeningBalance.
  ///
  /// In en, this message translates to:
  /// **'Opening balance'**
  String get opOpeningBalance;

  /// No description provided for @opReconcile.
  ///
  /// In en, this message translates to:
  /// **'Reconcile'**
  String get opReconcile;

  /// No description provided for @mvLoanReceived.
  ///
  /// In en, this message translates to:
  /// **'Loan received'**
  String get mvLoanReceived;

  /// No description provided for @mvLoanRepaid.
  ///
  /// In en, this message translates to:
  /// **'Loan repaid'**
  String get mvLoanRepaid;

  /// No description provided for @mvCorrectionIn.
  ///
  /// In en, this message translates to:
  /// **'Correction (in)'**
  String get mvCorrectionIn;

  /// No description provided for @mvCorrectionOut.
  ///
  /// In en, this message translates to:
  /// **'Correction (out)'**
  String get mvCorrectionOut;

  /// No description provided for @natureTransfer.
  ///
  /// In en, this message translates to:
  /// **'Transfer between LC locations'**
  String get natureTransfer;

  /// No description provided for @natureLoan.
  ///
  /// In en, this message translates to:
  /// **'Loan received'**
  String get natureLoan;

  /// No description provided for @natureLoanRepayment.
  ///
  /// In en, this message translates to:
  /// **'Loan repayment'**
  String get natureLoanRepayment;

  /// No description provided for @natureCorrection.
  ///
  /// In en, this message translates to:
  /// **'Correction'**
  String get natureCorrection;

  /// No description provided for @natureTransferHelp.
  ///
  /// In en, this message translates to:
  /// **'Moving LC money from one location to another.'**
  String get natureTransferHelp;

  /// No description provided for @natureLoanHelp.
  ///
  /// In en, this message translates to:
  /// **'Someone lends money to the LC. It is not income.'**
  String get natureLoanHelp;

  /// No description provided for @natureLoanRepaymentHelp.
  ///
  /// In en, this message translates to:
  /// **'The LC repays a loan. It is not an expense.'**
  String get natureLoanRepaymentHelp;

  /// No description provided for @natureCorrectionHelp.
  ///
  /// In en, this message translates to:
  /// **'An unexplained difference. Needs a reason; kept in suspense until explained.'**
  String get natureCorrectionHelp;

  /// No description provided for @flowSuspense.
  ///
  /// In en, this message translates to:
  /// **'Treasury corrections'**
  String get flowSuspense;

  /// No description provided for @flowOpeningEquity.
  ///
  /// In en, this message translates to:
  /// **'Opening balance'**
  String get flowOpeningEquity;

  /// No description provided for @flowTransfer.
  ///
  /// In en, this message translates to:
  /// **'{amount} moves from {from} to {to}.'**
  String flowTransfer(String amount, String from, String to);

  /// No description provided for @flowHandover.
  ///
  /// In en, this message translates to:
  /// **'{member} hands over {amount} into {to}.'**
  String flowHandover(String member, String amount, String to);

  /// No description provided for @flowReimburse.
  ///
  /// In en, this message translates to:
  /// **'{amount} leaves {from} to reimburse {member}.'**
  String flowReimburse(String amount, String from, String member);

  /// No description provided for @flowAdvance.
  ///
  /// In en, this message translates to:
  /// **'{amount} leaves {from} as an advance to {member}.'**
  String flowAdvance(String amount, String from, String member);

  /// No description provided for @flowAdvanceReturn.
  ///
  /// In en, this message translates to:
  /// **'{member} returns {amount} of unused advance into {to}.'**
  String flowAdvanceReturn(String member, String amount, String to);

  /// No description provided for @flowOpening.
  ///
  /// In en, this message translates to:
  /// **'{location} starts at {amount}.'**
  String flowOpening(String location, String amount);

  /// No description provided for @flowLoanIn.
  ///
  /// In en, this message translates to:
  /// **'{lender} lends {amount}, received into {to}.'**
  String flowLoanIn(String lender, String amount, String to);

  /// No description provided for @flowLoanOut.
  ///
  /// In en, this message translates to:
  /// **'{amount} leaves {from} to repay {lender}.'**
  String flowLoanOut(String amount, String from, String lender);

  /// No description provided for @flowCorrectionIn.
  ///
  /// In en, this message translates to:
  /// **'A {amount} correction increases {to}.'**
  String flowCorrectionIn(String amount, String to);

  /// No description provided for @flowCorrectionOut.
  ///
  /// In en, this message translates to:
  /// **'A {amount} correction decreases {from}.'**
  String flowCorrectionOut(String amount, String from);

  /// No description provided for @effectHeldDown.
  ///
  /// In en, this message translates to:
  /// **'Money held by {member} goes down by {amount}.'**
  String effectHeldDown(String member, String amount);

  /// No description provided for @effectOwedDown.
  ///
  /// In en, this message translates to:
  /// **'The amount owed to {member} goes down by {amount}.'**
  String effectOwedDown(String member, String amount);

  /// No description provided for @effectAdvanceUp.
  ///
  /// In en, this message translates to:
  /// **'{member}\'s outstanding advance goes up by {amount}. It is not an expense.'**
  String effectAdvanceUp(String member, String amount);

  /// No description provided for @effectAdvanceDown.
  ///
  /// In en, this message translates to:
  /// **'{member}\'s outstanding advance goes down by {amount}.'**
  String effectAdvanceDown(String member, String amount);

  /// No description provided for @effectLoanUp.
  ///
  /// In en, this message translates to:
  /// **'The loan owed to {lender} goes up by {amount}.'**
  String effectLoanUp(String lender, String amount);

  /// No description provided for @effectLoanDown.
  ///
  /// In en, this message translates to:
  /// **'The loan owed to {lender} goes down by {amount}.'**
  String effectLoanDown(String lender, String amount);

  /// No description provided for @confirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Confirm: {operation}'**
  String confirmTitle(String operation);

  /// No description provided for @confirmNoPnl.
  ///
  /// In en, this message translates to:
  /// **'No effect on profit & loss: this only moves money that is already recorded.'**
  String get confirmNoPnl;

  /// No description provided for @confirmSend.
  ///
  /// In en, this message translates to:
  /// **'Confirm and record'**
  String get confirmSend;

  /// No description provided for @d3Title.
  ///
  /// In en, this message translates to:
  /// **'Not enough money'**
  String get d3Title;

  /// No description provided for @d3Body.
  ///
  /// In en, this message translates to:
  /// **'Insufficient {what}: the book shows {book}, you asked for {requested}. Balances can never go below zero.'**
  String d3Body(String what, String book, String requested);

  /// No description provided for @bookHintTitle.
  ///
  /// In en, this message translates to:
  /// **'Income or expense?'**
  String get bookHintTitle;

  /// No description provided for @bookHintBody.
  ///
  /// In en, this message translates to:
  /// **'Real income and expenses are recorded in the transaction book, not here.'**
  String get bookHintBody;

  /// No description provided for @bookHintAction.
  ///
  /// In en, this message translates to:
  /// **'Open the transaction book'**
  String get bookHintAction;

  /// No description provided for @introTransfer.
  ///
  /// In en, this message translates to:
  /// **'Move money between Bank Account 1, Bank Account 2 and Petty Cash.'**
  String get introTransfer;

  /// No description provided for @introDeposit.
  ///
  /// In en, this message translates to:
  /// **'Money entering a location that is not income: a transfer, a loan or a correction.'**
  String get introDeposit;

  /// No description provided for @introWithdrawal.
  ///
  /// In en, this message translates to:
  /// **'Money leaving a location that is not an expense: a transfer, a loan repayment or a correction.'**
  String get introWithdrawal;

  /// No description provided for @introHandover.
  ///
  /// In en, this message translates to:
  /// **'A member hands over LC money they collected. It was already counted as income.'**
  String get introHandover;

  /// No description provided for @introAdvance.
  ///
  /// In en, this message translates to:
  /// **'Give LC money to a member before they spend it. It becomes an expense only when they record what they spent.'**
  String get introAdvance;

  /// No description provided for @introAdvanceReturn.
  ///
  /// In en, this message translates to:
  /// **'Return unused advance money to a location.'**
  String get introAdvanceReturn;

  /// No description provided for @introOpening.
  ///
  /// In en, this message translates to:
  /// **'The starting balance of this location. It can be set once; to change it, reverse it first.'**
  String get introOpening;

  /// No description provided for @introReimburse.
  ///
  /// In en, this message translates to:
  /// **'Pay back a member for expenses they paid with their own money. The expenses are already in profit & loss.'**
  String get introReimburse;

  /// No description provided for @settleExpensesTitle.
  ///
  /// In en, this message translates to:
  /// **'Expenses paid from the advance'**
  String get settleExpensesTitle;

  /// No description provided for @settleExpensesBody.
  ///
  /// In en, this message translates to:
  /// **'Record each one in the transaction book as a Done expense with payment source \"Member advance\". Then return the unused money here.'**
  String get settleExpensesBody;

  /// No description provided for @settleRecordExpense.
  ///
  /// In en, this message translates to:
  /// **'Record an expense'**
  String get settleRecordExpense;

  /// No description provided for @opMember.
  ///
  /// In en, this message translates to:
  /// **'Member'**
  String get opMember;

  /// No description provided for @opMemberRequired.
  ///
  /// In en, this message translates to:
  /// **'Choose a member'**
  String get opMemberRequired;

  /// No description provided for @opLender.
  ///
  /// In en, this message translates to:
  /// **'Lender'**
  String get opLender;

  /// No description provided for @opLenderRequired.
  ///
  /// In en, this message translates to:
  /// **'Choose the lender'**
  String get opLenderRequired;

  /// No description provided for @opFrom.
  ///
  /// In en, this message translates to:
  /// **'From'**
  String get opFrom;

  /// No description provided for @opTo.
  ///
  /// In en, this message translates to:
  /// **'To'**
  String get opTo;

  /// No description provided for @opLocationIn.
  ///
  /// In en, this message translates to:
  /// **'Into'**
  String get opLocationIn;

  /// No description provided for @opLocationOut.
  ///
  /// In en, this message translates to:
  /// **'Out of'**
  String get opLocationOut;

  /// No description provided for @opLocationRequired.
  ///
  /// In en, this message translates to:
  /// **'Choose a location'**
  String get opLocationRequired;

  /// No description provided for @opCounterFrom.
  ///
  /// In en, this message translates to:
  /// **'Coming from'**
  String get opCounterFrom;

  /// No description provided for @opCounterTo.
  ///
  /// In en, this message translates to:
  /// **'Going to'**
  String get opCounterTo;

  /// No description provided for @opNature.
  ///
  /// In en, this message translates to:
  /// **'What is it?'**
  String get opNature;

  /// No description provided for @opNatureRequired.
  ///
  /// In en, this message translates to:
  /// **'Choose what it is'**
  String get opNatureRequired;

  /// No description provided for @opReason.
  ///
  /// In en, this message translates to:
  /// **'Reason'**
  String get opReason;

  /// No description provided for @opReasonRequired.
  ///
  /// In en, this message translates to:
  /// **'A correction needs a reason'**
  String get opReasonRequired;

  /// No description provided for @opHolds.
  ///
  /// In en, this message translates to:
  /// **'Holds {amount}'**
  String opHolds(String amount);

  /// No description provided for @opAdvanceOpen.
  ///
  /// In en, this message translates to:
  /// **'Open advance {amount}'**
  String opAdvanceOpen(String amount);

  /// No description provided for @opOwed.
  ///
  /// In en, this message translates to:
  /// **'Owed {amount}'**
  String opOwed(String amount);

  /// No description provided for @opMoreThanHeld.
  ///
  /// In en, this message translates to:
  /// **'At most {amount} (what the member holds)'**
  String opMoreThanHeld(String amount);

  /// No description provided for @opMoreThanAdvance.
  ///
  /// In en, this message translates to:
  /// **'At most {amount} (the open advance)'**
  String opMoreThanAdvance(String amount);

  /// No description provided for @opNobodyHolds.
  ///
  /// In en, this message translates to:
  /// **'No member holds LC money right now.'**
  String get opNobodyHolds;

  /// No description provided for @opNobodyAdvance.
  ///
  /// In en, this message translates to:
  /// **'No member has an open advance.'**
  String get opNobodyAdvance;

  /// No description provided for @opNobodyOwed.
  ///
  /// In en, this message translates to:
  /// **'The LC owes no member right now.'**
  String get opNobodyOwed;

  /// No description provided for @opContinue.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get opContinue;

  /// No description provided for @opDone.
  ///
  /// In en, this message translates to:
  /// **'Recorded'**
  String get opDone;

  /// No description provided for @pickSameLocation.
  ///
  /// In en, this message translates to:
  /// **'Already chosen as the other location'**
  String get pickSameLocation;

  /// No description provided for @locBookBalance.
  ///
  /// In en, this message translates to:
  /// **'Current book balance'**
  String get locBookBalance;

  /// No description provided for @locReconcile.
  ///
  /// In en, this message translates to:
  /// **'Reconcile this location'**
  String get locReconcile;

  /// No description provided for @locHistory.
  ///
  /// In en, this message translates to:
  /// **'Movements'**
  String get locHistory;

  /// No description provided for @locThisMonth.
  ///
  /// In en, this message translates to:
  /// **'This month'**
  String get locThisMonth;

  /// No description provided for @locAllTime.
  ///
  /// In en, this message translates to:
  /// **'All time'**
  String get locAllTime;

  /// No description provided for @locNoMovements.
  ///
  /// In en, this message translates to:
  /// **'No movements'**
  String get locNoMovements;

  /// No description provided for @locNoMovementsMonth.
  ///
  /// In en, this message translates to:
  /// **'Nothing moved here this month.'**
  String get locNoMovementsMonth;

  /// No description provided for @locNoMovementsAll.
  ///
  /// In en, this message translates to:
  /// **'Nothing has moved here yet.'**
  String get locNoMovementsAll;

  /// No description provided for @locBalanceAfter.
  ///
  /// In en, this message translates to:
  /// **'Balance {amount}'**
  String locBalanceAfter(String amount);

  /// No description provided for @srcTransaction.
  ///
  /// In en, this message translates to:
  /// **'Transaction'**
  String get srcTransaction;

  /// No description provided for @srcMovement.
  ///
  /// In en, this message translates to:
  /// **'Treasury'**
  String get srcMovement;

  /// No description provided for @srcReconciliation.
  ///
  /// In en, this message translates to:
  /// **'Reconciliation'**
  String get srcReconciliation;

  /// No description provided for @srcOther.
  ///
  /// In en, this message translates to:
  /// **'Other'**
  String get srcOther;

  /// No description provided for @srcReversal.
  ///
  /// In en, this message translates to:
  /// **'Reversal'**
  String get srcReversal;

  /// No description provided for @openingIsSet.
  ///
  /// In en, this message translates to:
  /// **'Opening balance is set.'**
  String get openingIsSet;

  /// No description provided for @openingNotSet.
  ///
  /// In en, this message translates to:
  /// **'No opening balance yet'**
  String get openingNotSet;

  /// No description provided for @openingVpNote.
  ///
  /// In en, this message translates to:
  /// **'Enter the balance this location had when FinBardo started. It can be set once.'**
  String get openingVpNote;

  /// No description provided for @openingSet.
  ///
  /// In en, this message translates to:
  /// **'Set opening balance'**
  String get openingSet;

  /// No description provided for @openingFmNote.
  ///
  /// In en, this message translates to:
  /// **'Only VP Finance can set the opening balance. Ask them to set it before reconciling.'**
  String get openingFmNote;

  /// No description provided for @mvTitle.
  ///
  /// In en, this message translates to:
  /// **'Movement'**
  String get mvTitle;

  /// No description provided for @mvReverseTitle.
  ///
  /// In en, this message translates to:
  /// **'Reverse this movement?'**
  String get mvReverseTitle;

  /// No description provided for @mvReverseBody.
  ///
  /// In en, this message translates to:
  /// **'A reversal entry cancels it; the original stays in the history.'**
  String get mvReverseBody;

  /// No description provided for @mvReversed.
  ///
  /// In en, this message translates to:
  /// **'Movement reversed'**
  String get mvReversed;

  /// No description provided for @mvReversedAt.
  ///
  /// In en, this message translates to:
  /// **'Reversed on {when}'**
  String mvReversedAt(String when);

  /// No description provided for @mvReversedNoActor.
  ///
  /// In en, this message translates to:
  /// **'This movement was reversed'**
  String get mvReversedNoActor;

  /// No description provided for @mvFlowSemantics.
  ///
  /// In en, this message translates to:
  /// **'From {from} to {to}'**
  String mvFlowSemantics(String from, String to);

  /// No description provided for @mvAllocation.
  ///
  /// In en, this message translates to:
  /// **'Reimbursed expense'**
  String get mvAllocation;

  /// No description provided for @mvOpenExpense.
  ///
  /// In en, this message translates to:
  /// **'Open'**
  String get mvOpenExpense;

  /// No description provided for @mvRecordedBy.
  ///
  /// In en, this message translates to:
  /// **'Recorded by'**
  String get mvRecordedBy;

  /// No description provided for @mvEventCreated.
  ///
  /// In en, this message translates to:
  /// **'Recorded'**
  String get mvEventCreated;

  /// No description provided for @mvEventReversed.
  ///
  /// In en, this message translates to:
  /// **'Reversed'**
  String get mvEventReversed;

  /// No description provided for @reasonRequired.
  ///
  /// In en, this message translates to:
  /// **'Required'**
  String get reasonRequired;

  /// No description provided for @reimbExpenses.
  ///
  /// In en, this message translates to:
  /// **'Expenses being reimbursed'**
  String get reimbExpenses;

  /// No description provided for @reimbNone.
  ///
  /// In en, this message translates to:
  /// **'No unreimbursed expenses for this member.'**
  String get reimbNone;

  /// No description provided for @reimbPickOne.
  ///
  /// In en, this message translates to:
  /// **'Tick at least one expense'**
  String get reimbPickOne;

  /// No description provided for @reimbStillOwed.
  ///
  /// In en, this message translates to:
  /// **'Still owed {amount}'**
  String reimbStillOwed(String amount);

  /// No description provided for @reimbAmount.
  ///
  /// In en, this message translates to:
  /// **'Amount to reimburse'**
  String get reimbAmount;

  /// No description provided for @reimbMoreThanOwed.
  ///
  /// In en, this message translates to:
  /// **'At most {amount} (still owed)'**
  String reimbMoreThanOwed(String amount);

  /// No description provided for @reimbTotal.
  ///
  /// In en, this message translates to:
  /// **'Total'**
  String get reimbTotal;

  /// No description provided for @recListTitle.
  ///
  /// In en, this message translates to:
  /// **'Reconciliations'**
  String get recListTitle;

  /// No description provided for @recNew.
  ///
  /// In en, this message translates to:
  /// **'New check'**
  String get recNew;

  /// No description provided for @recTitle.
  ///
  /// In en, this message translates to:
  /// **'Reconciliation'**
  String get recTitle;

  /// No description provided for @recEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No checks yet'**
  String get recEmptyTitle;

  /// No description provided for @recEmptyBody.
  ///
  /// In en, this message translates to:
  /// **'Compare a bank statement or a cash count with the book.'**
  String get recEmptyBody;

  /// No description provided for @recIntro.
  ///
  /// In en, this message translates to:
  /// **'Compare the book with a bank statement or a physical cash count. A difference is never written off silently: it stays under investigation until VP Finance decides.'**
  String get recIntro;

  /// No description provided for @recLocation.
  ///
  /// In en, this message translates to:
  /// **'Location'**
  String get recLocation;

  /// No description provided for @recExpected.
  ///
  /// In en, this message translates to:
  /// **'Expected (book)'**
  String get recExpected;

  /// No description provided for @recCounted.
  ///
  /// In en, this message translates to:
  /// **'Counted / statement'**
  String get recCounted;

  /// No description provided for @recCountedCash.
  ///
  /// In en, this message translates to:
  /// **'Counted cash'**
  String get recCountedCash;

  /// No description provided for @recCountedStatement.
  ///
  /// In en, this message translates to:
  /// **'Statement balance'**
  String get recCountedStatement;

  /// No description provided for @recDifference.
  ///
  /// In en, this message translates to:
  /// **'Difference'**
  String get recDifference;

  /// No description provided for @recExplanation.
  ///
  /// In en, this message translates to:
  /// **'Explanation'**
  String get recExplanation;

  /// No description provided for @recEvidence.
  ///
  /// In en, this message translates to:
  /// **'Evidence'**
  String get recEvidence;

  /// No description provided for @recSave.
  ///
  /// In en, this message translates to:
  /// **'Save check'**
  String get recSave;

  /// No description provided for @recSaved.
  ///
  /// In en, this message translates to:
  /// **'Check saved'**
  String get recSaved;

  /// No description provided for @recMatch.
  ///
  /// In en, this message translates to:
  /// **'Matches the book'**
  String get recMatch;

  /// No description provided for @recMatchBody.
  ///
  /// In en, this message translates to:
  /// **'Nothing to investigate. It is closed as no loss.'**
  String get recMatchBody;

  /// No description provided for @recShortage.
  ///
  /// In en, this message translates to:
  /// **'Shortage of {amount}'**
  String recShortage(String amount);

  /// No description provided for @recShortageBankBody.
  ///
  /// In en, this message translates to:
  /// **'Saved as under investigation. Nothing is posted until VP Finance decides.'**
  String get recShortageBankBody;

  /// No description provided for @recShortageCashBody.
  ///
  /// In en, this message translates to:
  /// **'Saved as under investigation. If VP Finance confirms it, a {amount} Cash Shortage / Theft loss is posted and Petty Cash goes down by {amount}.'**
  String recShortageCashBody(String amount);

  /// No description provided for @recSurplus.
  ///
  /// In en, this message translates to:
  /// **'Surplus of {amount}'**
  String recSurplus(String amount);

  /// No description provided for @recSurplusBody.
  ///
  /// In en, this message translates to:
  /// **'Saved as under investigation until VP Finance decides.'**
  String get recSurplusBody;

  /// No description provided for @recUnderInvestigation.
  ///
  /// In en, this message translates to:
  /// **'Under investigation'**
  String get recUnderInvestigation;

  /// No description provided for @recConfirmedShortage.
  ///
  /// In en, this message translates to:
  /// **'Confirmed shortage'**
  String get recConfirmedShortage;

  /// No description provided for @recResolvedNoLoss.
  ///
  /// In en, this message translates to:
  /// **'Resolved, no loss'**
  String get recResolvedNoLoss;

  /// No description provided for @recReviewer.
  ///
  /// In en, this message translates to:
  /// **'Reviewer'**
  String get recReviewer;

  /// No description provided for @recReviewedBy.
  ///
  /// In en, this message translates to:
  /// **'Reviewed by {name}'**
  String recReviewedBy(String name);

  /// No description provided for @recResolution.
  ///
  /// In en, this message translates to:
  /// **'Resolution'**
  String get recResolution;

  /// No description provided for @recResolvedAt.
  ///
  /// In en, this message translates to:
  /// **'Decided on'**
  String get recResolvedAt;

  /// No description provided for @recFmNoteTitle.
  ///
  /// In en, this message translates to:
  /// **'Waiting for VP Finance'**
  String get recFmNoteTitle;

  /// No description provided for @recFmNoteBody.
  ///
  /// In en, this message translates to:
  /// **'Only VP Finance can confirm a shortage or close this check.'**
  String get recFmNoteBody;

  /// No description provided for @recConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Confirm the shortage?'**
  String get recConfirmTitle;

  /// No description provided for @recConfirmBody.
  ///
  /// In en, this message translates to:
  /// **'This posts a {amount} Cash Shortage / Theft loss and lowers {location} by {amount}. It cannot be undone except by a reversal.'**
  String recConfirmBody(String amount, String location);

  /// No description provided for @recConfirmAction.
  ///
  /// In en, this message translates to:
  /// **'Confirm shortage'**
  String get recConfirmAction;

  /// No description provided for @recResolveTitle.
  ///
  /// In en, this message translates to:
  /// **'Close with no loss?'**
  String get recResolveTitle;

  /// No description provided for @recResolveBody.
  ///
  /// In en, this message translates to:
  /// **'The difference was explained. Nothing is posted.'**
  String get recResolveBody;

  /// No description provided for @recResolveAction.
  ///
  /// In en, this message translates to:
  /// **'Resolve, no loss'**
  String get recResolveAction;

  /// No description provided for @recDecided.
  ///
  /// In en, this message translates to:
  /// **'Decision saved'**
  String get recDecided;

  /// No description provided for @trPeopleCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{Nobody} =1{1 person} other{{count} people}}'**
  String trPeopleCount(int count);

  /// No description provided for @peopleTabMembers.
  ///
  /// In en, this message translates to:
  /// **'LC Members'**
  String get peopleTabMembers;

  /// No description provided for @peopleTabOthers.
  ///
  /// In en, this message translates to:
  /// **'Other Persons'**
  String get peopleTabOthers;

  /// No description provided for @peopleAdd.
  ///
  /// In en, this message translates to:
  /// **'Add person'**
  String get peopleAdd;

  /// No description provided for @peopleEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No people yet'**
  String get peopleEmptyTitle;

  /// No description provided for @peopleEmptyBody.
  ///
  /// In en, this message translates to:
  /// **'Add someone with the Add person button.'**
  String get peopleEmptyBody;

  /// No description provided for @peopleNoMatch.
  ///
  /// In en, this message translates to:
  /// **'Nobody matches your search'**
  String get peopleNoMatch;

  /// No description provided for @peopleRowHolds.
  ///
  /// In en, this message translates to:
  /// **'Holds {amount}'**
  String peopleRowHolds(String amount);

  /// No description provided for @peopleRowAdvance.
  ///
  /// In en, this message translates to:
  /// **'Advance {amount}'**
  String peopleRowAdvance(String amount);

  /// No description provided for @peopleRowLcOwes.
  ///
  /// In en, this message translates to:
  /// **'LC owes {amount}'**
  String peopleRowLcOwes(String amount);

  /// No description provided for @peopleRowSettled.
  ///
  /// In en, this message translates to:
  /// **'Settled'**
  String get peopleRowSettled;

  /// No description provided for @peopleOpenCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{Everyone is settled} =1{1 person with an open balance} other{{count} people with open balances}}'**
  String peopleOpenCount(int count);

  /// No description provided for @badgeHolds.
  ///
  /// In en, this message translates to:
  /// **'Holds LC money'**
  String get badgeHolds;

  /// No description provided for @badgeAdvance.
  ///
  /// In en, this message translates to:
  /// **'Has an advance'**
  String get badgeAdvance;

  /// No description provided for @badgeLcOwes.
  ///
  /// In en, this message translates to:
  /// **'LC owes them'**
  String get badgeLcOwes;

  /// No description provided for @personEdit.
  ///
  /// In en, this message translates to:
  /// **'Edit person'**
  String get personEdit;

  /// No description provided for @personNew.
  ///
  /// In en, this message translates to:
  /// **'New person'**
  String get personNew;

  /// No description provided for @personName.
  ///
  /// In en, this message translates to:
  /// **'Full name'**
  String get personName;

  /// No description provided for @personNameRequired.
  ///
  /// In en, this message translates to:
  /// **'Enter a name'**
  String get personNameRequired;

  /// No description provided for @personType.
  ///
  /// In en, this message translates to:
  /// **'Type'**
  String get personType;

  /// No description provided for @personEmail.
  ///
  /// In en, this message translates to:
  /// **'Email (optional)'**
  String get personEmail;

  /// No description provided for @personEmailInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid email'**
  String get personEmailInvalid;

  /// No description provided for @personPhone.
  ///
  /// In en, this message translates to:
  /// **'Phone (optional)'**
  String get personPhone;

  /// No description provided for @personSave.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get personSave;

  /// No description provided for @personSaved.
  ///
  /// In en, this message translates to:
  /// **'Person saved'**
  String get personSaved;

  /// No description provided for @personContactNone.
  ///
  /// In en, this message translates to:
  /// **'No contact details'**
  String get personContactNone;

  /// No description provided for @stmtOwedToLc.
  ///
  /// In en, this message translates to:
  /// **'Owed to the LC'**
  String get stmtOwedToLc;

  /// No description provided for @stmtOwedByLc.
  ///
  /// In en, this message translates to:
  /// **'Owed by the LC'**
  String get stmtOwedByLc;

  /// No description provided for @stmtHeld.
  ///
  /// In en, this message translates to:
  /// **'LC money held, pending handover'**
  String get stmtHeld;

  /// No description provided for @stmtAdvance.
  ///
  /// In en, this message translates to:
  /// **'Advance outstanding'**
  String get stmtAdvance;

  /// No description provided for @stmtLcOwes.
  ///
  /// In en, this message translates to:
  /// **'The LC owes this person'**
  String get stmtLcOwes;

  /// No description provided for @stmtLoan.
  ///
  /// In en, this message translates to:
  /// **'Loan the LC must repay'**
  String get stmtLoan;

  /// No description provided for @stmtAllSettled.
  ///
  /// In en, this message translates to:
  /// **'All settled'**
  String get stmtAllSettled;

  /// No description provided for @stmtAllSettledBody.
  ///
  /// In en, this message translates to:
  /// **'No LC money held, no open advance, and nothing owed either way.'**
  String get stmtAllSettledBody;

  /// No description provided for @stmtTotals.
  ///
  /// In en, this message translates to:
  /// **'Totals'**
  String get stmtTotals;

  /// No description provided for @stmtPaidToLc.
  ///
  /// In en, this message translates to:
  /// **'Paid to the LC'**
  String get stmtPaidToLc;

  /// No description provided for @stmtReceivedFromLc.
  ///
  /// In en, this message translates to:
  /// **'Received from the LC'**
  String get stmtReceivedFromLc;

  /// No description provided for @stmtPaidPersonally.
  ///
  /// In en, this message translates to:
  /// **'Paid personally for the LC'**
  String get stmtPaidPersonally;

  /// No description provided for @stmtHistory.
  ///
  /// In en, this message translates to:
  /// **'History'**
  String get stmtHistory;

  /// No description provided for @stmtFilterAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get stmtFilterAll;

  /// No description provided for @stmtFilterSettled.
  ///
  /// In en, this message translates to:
  /// **'Settled'**
  String get stmtFilterSettled;

  /// No description provided for @stmtFilterUnsettled.
  ///
  /// In en, this message translates to:
  /// **'Unsettled'**
  String get stmtFilterUnsettled;

  /// No description provided for @stmtNoHistory.
  ///
  /// In en, this message translates to:
  /// **'Nothing here yet'**
  String get stmtNoHistory;

  /// No description provided for @stmtSettled.
  ///
  /// In en, this message translates to:
  /// **'Settled'**
  String get stmtSettled;

  /// No description provided for @stmtUnsettled.
  ///
  /// In en, this message translates to:
  /// **'Unsettled'**
  String get stmtUnsettled;

  /// No description provided for @stmtPartial.
  ///
  /// In en, this message translates to:
  /// **'Partly settled'**
  String get stmtPartial;

  /// No description provided for @stmtReversal.
  ///
  /// In en, this message translates to:
  /// **'Reversal'**
  String get stmtReversal;

  /// No description provided for @stmtNewTransaction.
  ///
  /// In en, this message translates to:
  /// **'New transaction'**
  String get stmtNewTransaction;

  /// No description provided for @stmtActions.
  ///
  /// In en, this message translates to:
  /// **'Quick actions'**
  String get stmtActions;

  /// No description provided for @stmtReadOnly.
  ///
  /// In en, this message translates to:
  /// **'Balances are computed from posted records and can\'t be edited by hand.'**
  String get stmtReadOnly;

  /// No description provided for @pnlTitle.
  ///
  /// In en, this message translates to:
  /// **'P&L report'**
  String get pnlTitle;

  /// No description provided for @pnlPeriod.
  ///
  /// In en, this message translates to:
  /// **'Period'**
  String get pnlPeriod;

  /// No description provided for @pnlPeriodMonth.
  ///
  /// In en, this message translates to:
  /// **'Month'**
  String get pnlPeriodMonth;

  /// No description provided for @pnlPeriodSemester.
  ///
  /// In en, this message translates to:
  /// **'Semester'**
  String get pnlPeriodSemester;

  /// No description provided for @pnlPeriodYear.
  ///
  /// In en, this message translates to:
  /// **'Year'**
  String get pnlPeriodYear;

  /// No description provided for @pnlPeriodCustom.
  ///
  /// In en, this message translates to:
  /// **'Custom'**
  String get pnlPeriodCustom;

  /// No description provided for @pnlPeriodSheetTitle.
  ///
  /// In en, this message translates to:
  /// **'Choose a period'**
  String get pnlPeriodSheetTitle;

  /// No description provided for @pnlPeriodApply.
  ///
  /// In en, this message translates to:
  /// **'Show P&L'**
  String get pnlPeriodApply;

  /// No description provided for @pnlPrevious.
  ///
  /// In en, this message translates to:
  /// **'Previous'**
  String get pnlPrevious;

  /// No description provided for @pnlNext.
  ///
  /// In en, this message translates to:
  /// **'Next'**
  String get pnlNext;

  /// No description provided for @pnlNoSemesters.
  ///
  /// In en, this message translates to:
  /// **'No semesters set up yet'**
  String get pnlNoSemesters;

  /// No description provided for @pnlPickRange.
  ///
  /// In en, this message translates to:
  /// **'Pick dates'**
  String get pnlPickRange;

  /// No description provided for @pnlGrossRevenue.
  ///
  /// In en, this message translates to:
  /// **'Gross revenue'**
  String get pnlGrossRevenue;

  /// No description provided for @pnlContraRevenue.
  ///
  /// In en, this message translates to:
  /// **'Refunds & discounts'**
  String get pnlContraRevenue;

  /// No description provided for @pnlContraExplain.
  ///
  /// In en, this message translates to:
  /// **'Money given back to customers. It is subtracted from gross revenue.'**
  String get pnlContraExplain;

  /// No description provided for @pnlNetRevenue.
  ///
  /// In en, this message translates to:
  /// **'Net revenue'**
  String get pnlNetRevenue;

  /// No description provided for @pnlTotalExpenses.
  ///
  /// In en, this message translates to:
  /// **'Total expenses'**
  String get pnlTotalExpenses;

  /// No description provided for @pnlSurplus.
  ///
  /// In en, this message translates to:
  /// **'Surplus'**
  String get pnlSurplus;

  /// No description provided for @pnlDeficit.
  ///
  /// In en, this message translates to:
  /// **'Deficit'**
  String get pnlDeficit;

  /// No description provided for @pnlBreakEven.
  ///
  /// In en, this message translates to:
  /// **'Break-even'**
  String get pnlBreakEven;

  /// No description provided for @pnlRevenue.
  ///
  /// In en, this message translates to:
  /// **'Revenue'**
  String get pnlRevenue;

  /// No description provided for @pnlDirectCosts.
  ///
  /// In en, this message translates to:
  /// **'Direct costs'**
  String get pnlDirectCosts;

  /// No description provided for @pnlExpenses.
  ///
  /// In en, this message translates to:
  /// **'Expenses'**
  String get pnlExpenses;

  /// No description provided for @pnlOverhead.
  ///
  /// In en, this message translates to:
  /// **'Overhead'**
  String get pnlOverhead;

  /// No description provided for @pnlAffiliation.
  ///
  /// In en, this message translates to:
  /// **'Affiliation fees'**
  String get pnlAffiliation;

  /// No description provided for @pnlLosses.
  ///
  /// In en, this message translates to:
  /// **'Losses'**
  String get pnlLosses;

  /// No description provided for @pnlEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'Nothing posted in this period'**
  String get pnlEmptyTitle;

  /// No description provided for @pnlEmptyBody.
  ///
  /// In en, this message translates to:
  /// **'Only Done income and expenses appear here.'**
  String get pnlEmptyBody;

  /// No description provided for @pnlExcludedTitle.
  ///
  /// In en, this message translates to:
  /// **'What is not counted'**
  String get pnlExcludedTitle;

  /// No description provided for @pnlExcludedBody.
  ///
  /// In en, this message translates to:
  /// **'Only money that really came in or went out (Done records) is counted. Drafts, Pending reminders, transfers between Bank 1, Bank 2 and Petty Cash, handovers, reimbursements, advances not yet spent and obligations that are not paid yet are left out. Bank and cash balances are on the Treasury tab.'**
  String get pnlExcludedBody;

  /// No description provided for @pnlAccountTotal.
  ///
  /// In en, this message translates to:
  /// **'Total for the period'**
  String get pnlAccountTotal;

  /// No description provided for @pnlNoEntries.
  ///
  /// In en, this message translates to:
  /// **'No posted entries in this period'**
  String get pnlNoEntries;

  /// No description provided for @pnlReversal.
  ///
  /// In en, this message translates to:
  /// **'Reversal'**
  String get pnlReversal;

  /// No description provided for @pnlSourceTransaction.
  ///
  /// In en, this message translates to:
  /// **'Transaction'**
  String get pnlSourceTransaction;

  /// No description provided for @pnlSourceMovement.
  ///
  /// In en, this message translates to:
  /// **'Treasury movement'**
  String get pnlSourceMovement;

  /// No description provided for @pnlSourceReconciliation.
  ///
  /// In en, this message translates to:
  /// **'Reconciliation'**
  String get pnlSourceReconciliation;

  /// No description provided for @dashHello.
  ///
  /// In en, this message translates to:
  /// **'Hello, {name}'**
  String dashHello(String name);

  /// No description provided for @dashTreasury.
  ///
  /// In en, this message translates to:
  /// **'Treasury'**
  String get dashTreasury;

  /// No description provided for @dashTreasuryTotal.
  ///
  /// In en, this message translates to:
  /// **'Total in bank and cash'**
  String get dashTreasuryTotal;

  /// No description provided for @dashMembersTitle.
  ///
  /// In en, this message translates to:
  /// **'With members (not in the total)'**
  String get dashMembersTitle;

  /// No description provided for @dashHeldByMembers.
  ///
  /// In en, this message translates to:
  /// **'Held by members'**
  String get dashHeldByMembers;

  /// No description provided for @dashOwedToMembers.
  ///
  /// In en, this message translates to:
  /// **'Owed to members'**
  String get dashOwedToMembers;

  /// No description provided for @dashThisMonth.
  ///
  /// In en, this message translates to:
  /// **'This month · {month}'**
  String dashThisMonth(String month);

  /// No description provided for @dashIncome.
  ///
  /// In en, this message translates to:
  /// **'Income'**
  String get dashIncome;

  /// No description provided for @dashExpenses.
  ///
  /// In en, this message translates to:
  /// **'Expenses'**
  String get dashExpenses;

  /// No description provided for @dashNet.
  ///
  /// In en, this message translates to:
  /// **'Net'**
  String get dashNet;

  /// No description provided for @dashTrend.
  ///
  /// In en, this message translates to:
  /// **'Net result, last 6 months'**
  String get dashTrend;

  /// No description provided for @dashTrendSemantics.
  ///
  /// In en, this message translates to:
  /// **'Net result by month: {values}'**
  String dashTrendSemantics(String values);

  /// No description provided for @dashOpenPnl.
  ///
  /// In en, this message translates to:
  /// **'Open P&L'**
  String get dashOpenPnl;

  /// No description provided for @dashAttention.
  ///
  /// In en, this message translates to:
  /// **'Needs attention'**
  String get dashAttention;

  /// No description provided for @dashAllClear.
  ///
  /// In en, this message translates to:
  /// **'Nothing needs attention'**
  String get dashAllClear;

  /// No description provided for @dashAttnHeld.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 member holds LC money} other{{count} members hold LC money}}'**
  String dashAttnHeld(int count);

  /// No description provided for @dashAttnOwed.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{The LC owes 1 member} other{The LC owes {count} members}}'**
  String dashAttnOwed(int count);

  /// No description provided for @dashAttnAdvances.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 advance outstanding} other{{count} advances outstanding}}'**
  String dashAttnAdvances(int count);

  /// No description provided for @dashAttnRecs.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 reconciliation under investigation} other{{count} reconciliations under investigation}}'**
  String dashAttnRecs(int count);

  /// No description provided for @dashAttnStale.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 Draft or Pending item older than {days} days} other{{count} Draft or Pending items older than {days} days}}'**
  String dashAttnStale(int count, int days);

  /// No description provided for @dashQuickActions.
  ///
  /// In en, this message translates to:
  /// **'Quick actions'**
  String get dashQuickActions;

  /// No description provided for @dashNewTransaction.
  ///
  /// In en, this message translates to:
  /// **'New transaction'**
  String get dashNewTransaction;

  /// No description provided for @dashTransfer.
  ///
  /// In en, this message translates to:
  /// **'Transfer'**
  String get dashTransfer;

  /// No description provided for @dashReconcile.
  ///
  /// In en, this message translates to:
  /// **'Reconcile'**
  String get dashReconcile;

  /// No description provided for @dashComingSoonTitle.
  ///
  /// In en, this message translates to:
  /// **'Coming soon'**
  String get dashComingSoonTitle;

  /// No description provided for @dashModNc.
  ///
  /// In en, this message translates to:
  /// **'National Committee'**
  String get dashModNc;

  /// No description provided for @dashModBudget.
  ///
  /// In en, this message translates to:
  /// **'Semester budget'**
  String get dashModBudget;

  /// No description provided for @dashModScenarios.
  ///
  /// In en, this message translates to:
  /// **'Event scenarios'**
  String get dashModScenarios;

  /// No description provided for @dashModForecast.
  ///
  /// In en, this message translates to:
  /// **'Cash-flow forecast'**
  String get dashModForecast;

  /// No description provided for @dashComingSoonBadge.
  ///
  /// In en, this message translates to:
  /// **'Coming soon'**
  String get dashComingSoonBadge;

  /// No description provided for @morePnl.
  ///
  /// In en, this message translates to:
  /// **'P&L report'**
  String get morePnl;

  /// No description provided for @profileTitle.
  ///
  /// In en, this message translates to:
  /// **'Profile'**
  String get profileTitle;

  /// No description provided for @profileSync.
  ///
  /// In en, this message translates to:
  /// **'GIS sync'**
  String get profileSync;

  /// No description provided for @dashExchangeTitle.
  ///
  /// In en, this message translates to:
  /// **'Exchange amounts due'**
  String get dashExchangeTitle;

  /// No description provided for @dashExchangeOutstanding.
  ///
  /// In en, this message translates to:
  /// **'STILL TO COLLECT'**
  String get dashExchangeOutstanding;

  /// No description provided for @dashExchangeUnpaid.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{Nobody unpaid} =1{1 unpaid} other{{count} unpaid}}'**
  String dashExchangeUnpaid(int count);

  /// No description provided for @dashExchangeReview.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 needs review} other{{count} need review}}'**
  String dashExchangeReview(int count);

  /// No description provided for @opsOgx.
  ///
  /// In en, this message translates to:
  /// **'OGX'**
  String get opsOgx;

  /// No description provided for @opsIcx.
  ///
  /// In en, this message translates to:
  /// **'ICX'**
  String get opsIcx;

  /// No description provided for @opsUnknown.
  ///
  /// In en, this message translates to:
  /// **'Unknown'**
  String get opsUnknown;

  /// No description provided for @opsDurationShort.
  ///
  /// In en, this message translates to:
  /// **'Short'**
  String get opsDurationShort;

  /// No description provided for @opsDurationMid.
  ///
  /// In en, this message translates to:
  /// **'Mid'**
  String get opsDurationMid;

  /// No description provided for @opsDurationLong.
  ///
  /// In en, this message translates to:
  /// **'Long'**
  String get opsDurationLong;

  /// No description provided for @opsStatusToBeSet.
  ///
  /// In en, this message translates to:
  /// **'To be set'**
  String get opsStatusToBeSet;

  /// No description provided for @opsStatusUnpaid.
  ///
  /// In en, this message translates to:
  /// **'Unpaid'**
  String get opsStatusUnpaid;

  /// No description provided for @opsStatusPartial.
  ///
  /// In en, this message translates to:
  /// **'Partial'**
  String get opsStatusPartial;

  /// No description provided for @opsStatusPaid.
  ///
  /// In en, this message translates to:
  /// **'Paid'**
  String get opsStatusPaid;

  /// No description provided for @opsMethodBank1.
  ///
  /// In en, this message translates to:
  /// **'Bank 1'**
  String get opsMethodBank1;

  /// No description provided for @opsMethodBank2.
  ///
  /// In en, this message translates to:
  /// **'Bank 2'**
  String get opsMethodBank2;

  /// No description provided for @opsMethodCash.
  ///
  /// In en, this message translates to:
  /// **'Cash'**
  String get opsMethodCash;

  /// No description provided for @opsPettyCash.
  ///
  /// In en, this message translates to:
  /// **'Petty Cash'**
  String get opsPettyCash;

  /// No description provided for @opsReviewUnknownProgramme.
  ///
  /// In en, this message translates to:
  /// **'GIS sent a programme the app does not know.'**
  String get opsReviewUnknownProgramme;

  /// No description provided for @opsReviewUnknownDuration.
  ///
  /// In en, this message translates to:
  /// **'GIS sent a duration the app does not know.'**
  String get opsReviewUnknownDuration;

  /// No description provided for @opsReviewStatusRegressed.
  ///
  /// In en, this message translates to:
  /// **'The GIS status went back (for example from approved to an earlier step).'**
  String get opsReviewStatusRegressed;

  /// No description provided for @opsReviewFeeToBeSet.
  ///
  /// In en, this message translates to:
  /// **'There is no fee for this category yet: VP Finance sets the amount due.'**
  String get opsReviewFeeToBeSet;

  /// No description provided for @opsNeedsReview.
  ///
  /// In en, this message translates to:
  /// **'Needs review'**
  String get opsNeedsReview;

  /// No description provided for @opsSearch.
  ///
  /// In en, this message translates to:
  /// **'Search by name'**
  String get opsSearch;

  /// No description provided for @opsSumDue.
  ///
  /// In en, this message translates to:
  /// **'Total due'**
  String get opsSumDue;

  /// No description provided for @opsSumPaid.
  ///
  /// In en, this message translates to:
  /// **'Paid'**
  String get opsSumPaid;

  /// No description provided for @opsSumOutstanding.
  ///
  /// In en, this message translates to:
  /// **'Outstanding'**
  String get opsSumOutstanding;

  /// No description provided for @opsEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No participants'**
  String get opsEmptyTitle;

  /// No description provided for @opsEmptyBody.
  ///
  /// In en, this message translates to:
  /// **'Participants appear here after a GIS sync.'**
  String get opsEmptyBody;

  /// No description provided for @opsEmptyFiltered.
  ///
  /// In en, this message translates to:
  /// **'Nobody matches these filters.'**
  String get opsEmptyFiltered;

  /// No description provided for @opsFilterCategory.
  ///
  /// In en, this message translates to:
  /// **'Category'**
  String get opsFilterCategory;

  /// No description provided for @opsFilterDuration.
  ///
  /// In en, this message translates to:
  /// **'Duration'**
  String get opsFilterDuration;

  /// No description provided for @opsFilterStatus.
  ///
  /// In en, this message translates to:
  /// **'Payment status'**
  String get opsFilterStatus;

  /// No description provided for @opsFilterNeedsReview.
  ///
  /// In en, this message translates to:
  /// **'Needs review only'**
  String get opsFilterNeedsReview;

  /// No description provided for @opsSyncNow.
  ///
  /// In en, this message translates to:
  /// **'Sync now'**
  String get opsSyncNow;

  /// No description provided for @opsSyncDone.
  ///
  /// In en, this message translates to:
  /// **'Sync finished'**
  String get opsSyncDone;

  /// No description provided for @opsSyncNever.
  ///
  /// In en, this message translates to:
  /// **'Never synced with AIESEC GIS yet'**
  String get opsSyncNever;

  /// No description provided for @opsSyncLast.
  ///
  /// In en, this message translates to:
  /// **'Last sync: {time}'**
  String opsSyncLast(String time);

  /// No description provided for @opsSyncResult.
  ///
  /// In en, this message translates to:
  /// **'{added} new, {updated} updated, {flagged} to review'**
  String opsSyncResult(int added, int updated, int flagged);

  /// No description provided for @opsSyncFailed.
  ///
  /// In en, this message translates to:
  /// **'The last sync failed. Nothing was changed.'**
  String get opsSyncFailed;

  /// No description provided for @opsSyncDisabled.
  ///
  /// In en, this message translates to:
  /// **'The GIS sync is turned off on the server. Ask the administrator to turn it on.'**
  String get opsSyncDisabled;

  /// No description provided for @opsParticipant.
  ///
  /// In en, this message translates to:
  /// **'Participant'**
  String get opsParticipant;

  /// No description provided for @opsAmounts.
  ///
  /// In en, this message translates to:
  /// **'Amount due'**
  String get opsAmounts;

  /// No description provided for @opsAmountDue.
  ///
  /// In en, this message translates to:
  /// **'Amount due'**
  String get opsAmountDue;

  /// No description provided for @opsContract.
  ///
  /// In en, this message translates to:
  /// **'Contract signed'**
  String get opsContract;

  /// No description provided for @opsContractUnknown.
  ///
  /// In en, this message translates to:
  /// **'Not recorded yet.'**
  String get opsContractUnknown;

  /// No description provided for @opsYes.
  ///
  /// In en, this message translates to:
  /// **'Yes'**
  String get opsYes;

  /// No description provided for @opsNo.
  ///
  /// In en, this message translates to:
  /// **'No'**
  String get opsNo;

  /// No description provided for @opsOk.
  ///
  /// In en, this message translates to:
  /// **'OK'**
  String get opsOk;

  /// No description provided for @opsSave.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get opsSave;

  /// No description provided for @opsSetAmountDue.
  ///
  /// In en, this message translates to:
  /// **'Set amount due'**
  String get opsSetAmountDue;

  /// No description provided for @opsCorrectAmountDue.
  ///
  /// In en, this message translates to:
  /// **'Correct amount due'**
  String get opsCorrectAmountDue;

  /// No description provided for @opsSetAmountDueBody.
  ///
  /// In en, this message translates to:
  /// **'Only VP Finance can change it. The reason is kept in the audit log.'**
  String get opsSetAmountDueBody;

  /// No description provided for @opsAmountBelowPaid.
  ///
  /// In en, this message translates to:
  /// **'Cannot be less than what was already paid ({paid})'**
  String opsAmountBelowPaid(String paid);

  /// No description provided for @opsAmountDueSaved.
  ///
  /// In en, this message translates to:
  /// **'Amount due saved'**
  String get opsAmountDueSaved;

  /// No description provided for @opsReason.
  ///
  /// In en, this message translates to:
  /// **'Reason'**
  String get opsReason;

  /// No description provided for @opsRecordPayment.
  ///
  /// In en, this message translates to:
  /// **'Record payment'**
  String get opsRecordPayment;

  /// No description provided for @opsRecordOutstanding.
  ///
  /// In en, this message translates to:
  /// **'Still to pay: {amount}'**
  String opsRecordOutstanding(String amount);

  /// No description provided for @opsAmountTooHigh.
  ///
  /// In en, this message translates to:
  /// **'More than what is still to pay ({amount})'**
  String opsAmountTooHigh(String amount);

  /// No description provided for @opsRecordDisabledVp.
  ///
  /// In en, this message translates to:
  /// **'The amount due is not set yet. Set it first, then record payments.'**
  String get opsRecordDisabledVp;

  /// No description provided for @opsRecordDisabledFm.
  ///
  /// In en, this message translates to:
  /// **'The amount due is not set yet. VP Finance has to set it before payments can be recorded.'**
  String get opsRecordDisabledFm;

  /// No description provided for @opsRecordDisabledPaid.
  ///
  /// In en, this message translates to:
  /// **'Fully paid: nothing left to collect.'**
  String get opsRecordDisabledPaid;

  /// No description provided for @opsMethod.
  ///
  /// In en, this message translates to:
  /// **'Paid into'**
  String get opsMethod;

  /// No description provided for @opsCollectedBy.
  ///
  /// In en, this message translates to:
  /// **'Collected by (optional)'**
  String get opsCollectedBy;

  /// No description provided for @opsCollectedByHelp.
  ///
  /// In en, this message translates to:
  /// **'The LC member who holds this cash. Leave empty if it went straight into Petty Cash.'**
  String get opsCollectedByHelp;

  /// No description provided for @opsCollectedByNone.
  ///
  /// In en, this message translates to:
  /// **'Nobody: straight into Petty Cash'**
  String get opsCollectedByNone;

  /// No description provided for @opsCollectedByClear.
  ///
  /// In en, this message translates to:
  /// **'Remove member'**
  String get opsCollectedByClear;

  /// No description provided for @opsConfirmSentence.
  ///
  /// In en, this message translates to:
  /// **'{amount} paid by {participant} goes into {place}.'**
  String opsConfirmSentence(String amount, String participant, String place);

  /// No description provided for @opsConfirmSentenceMember.
  ///
  /// In en, this message translates to:
  /// **'{amount} paid by {participant} is now held by {member}.'**
  String opsConfirmSentenceMember(
    String amount,
    String participant,
    String member,
  );

  /// No description provided for @opsConfirmMemberEffect.
  ///
  /// In en, this message translates to:
  /// **'{member} holds this LC cash until they hand it over.'**
  String opsConfirmMemberEffect(String member);

  /// No description provided for @opsConfirmRevenue.
  ///
  /// In en, this message translates to:
  /// **'Counted once as exchange revenue in the P&L.'**
  String get opsConfirmRevenue;

  /// No description provided for @opsPaymentRecorded.
  ///
  /// In en, this message translates to:
  /// **'Payment recorded'**
  String get opsPaymentRecorded;

  /// No description provided for @opsPayments.
  ///
  /// In en, this message translates to:
  /// **'Payments'**
  String get opsPayments;

  /// No description provided for @opsNoPayments.
  ///
  /// In en, this message translates to:
  /// **'No payments yet.'**
  String get opsNoPayments;

  /// No description provided for @opsHeldBy.
  ///
  /// In en, this message translates to:
  /// **'held by {member}'**
  String opsHeldBy(String member);

  /// No description provided for @opsReverse.
  ///
  /// In en, this message translates to:
  /// **'Reverse'**
  String get opsReverse;

  /// No description provided for @opsReverseTitle.
  ///
  /// In en, this message translates to:
  /// **'Reverse this payment?'**
  String get opsReverseTitle;

  /// No description provided for @opsReverseBody.
  ///
  /// In en, this message translates to:
  /// **'The {amount} payment stays in the history, marked as reversed, and every balance goes back.'**
  String opsReverseBody(String amount);

  /// No description provided for @opsReversed.
  ///
  /// In en, this message translates to:
  /// **'Payment reversed'**
  String get opsReversed;

  /// No description provided for @opsReversalReason.
  ///
  /// In en, this message translates to:
  /// **'Reason: {reason}'**
  String opsReversalReason(String reason);

  /// No description provided for @opsReverseRefusedTitle.
  ///
  /// In en, this message translates to:
  /// **'This payment cannot be reversed'**
  String get opsReverseRefusedTitle;

  /// No description provided for @opsReverseRefusedBody.
  ///
  /// In en, this message translates to:
  /// **'The cash was already handed over or spent: {holder} now holds only {book} TND. Reverse the handover first, or record a correction.'**
  String opsReverseRefusedBody(String holder, String book);

  /// No description provided for @opsHandoverFrom.
  ///
  /// In en, this message translates to:
  /// **'Hand over cash from {member}'**
  String opsHandoverFrom(String member);

  /// No description provided for @opsFromGis.
  ///
  /// In en, this message translates to:
  /// **'From AIESEC GIS'**
  String get opsFromGis;

  /// No description provided for @opsFromGisNote.
  ///
  /// In en, this message translates to:
  /// **'Read-only: these details come from AIESEC GIS and change with the next sync.'**
  String get opsFromGisNote;

  /// No description provided for @opsOpportunity.
  ///
  /// In en, this message translates to:
  /// **'Opportunity'**
  String get opsOpportunity;

  /// No description provided for @opsProgramme.
  ///
  /// In en, this message translates to:
  /// **'Programme'**
  String get opsProgramme;

  /// No description provided for @opsDuration.
  ///
  /// In en, this message translates to:
  /// **'Duration'**
  String get opsDuration;

  /// No description provided for @opsGisStatus.
  ///
  /// In en, this message translates to:
  /// **'GIS status'**
  String get opsGisStatus;

  /// No description provided for @opsHostLc.
  ///
  /// In en, this message translates to:
  /// **'Host LC'**
  String get opsHostLc;

  /// No description provided for @opsHomeLc.
  ///
  /// In en, this message translates to:
  /// **'Home LC'**
  String get opsHomeLc;

  /// No description provided for @opsApproved.
  ///
  /// In en, this message translates to:
  /// **'Approved'**
  String get opsApproved;

  /// No description provided for @opsRealized.
  ///
  /// In en, this message translates to:
  /// **'Realized'**
  String get opsRealized;

  /// No description provided for @opsSlot.
  ///
  /// In en, this message translates to:
  /// **'Dates'**
  String get opsSlot;

  /// No description provided for @opsApplicationId.
  ///
  /// In en, this message translates to:
  /// **'Application ID'**
  String get opsApplicationId;

  /// No description provided for @opsOpenPerson.
  ///
  /// In en, this message translates to:
  /// **'Open person profile'**
  String get opsOpenPerson;

  /// No description provided for @opsBadge.
  ///
  /// In en, this message translates to:
  /// **'Operations'**
  String get opsBadge;

  /// No description provided for @opsTxRowTitle.
  ///
  /// In en, this message translates to:
  /// **'Exchange payment: {participant}'**
  String opsTxRowTitle(String participant);

  /// No description provided for @opsPersonSection.
  ///
  /// In en, this message translates to:
  /// **'Exchange participation'**
  String get opsPersonSection;

  /// No description provided for @attAdd.
  ///
  /// In en, this message translates to:
  /// **'Add receipt'**
  String get attAdd;

  /// No description provided for @attPickerTitle.
  ///
  /// In en, this message translates to:
  /// **'Add a receipt'**
  String get attPickerTitle;

  /// No description provided for @attPickerMessage.
  ///
  /// In en, this message translates to:
  /// **'JPG, PNG or PDF, up to 10 MB. Proof is optional: it never blocks saving or Done.'**
  String get attPickerMessage;

  /// No description provided for @attTakePhoto.
  ///
  /// In en, this message translates to:
  /// **'Take a photo'**
  String get attTakePhoto;

  /// No description provided for @attTakePhotoHint.
  ///
  /// In en, this message translates to:
  /// **'Opens the camera'**
  String get attTakePhotoHint;

  /// No description provided for @attChooseImage.
  ///
  /// In en, this message translates to:
  /// **'Choose a picture'**
  String get attChooseImage;

  /// No description provided for @attChooseImageHint.
  ///
  /// In en, this message translates to:
  /// **'From the gallery'**
  String get attChooseImageHint;

  /// No description provided for @attChoosePdf.
  ///
  /// In en, this message translates to:
  /// **'Choose a PDF'**
  String get attChoosePdf;

  /// No description provided for @attChoosePdfHint.
  ///
  /// In en, this message translates to:
  /// **'From your files'**
  String get attChoosePdfHint;

  /// No description provided for @attUploading.
  ///
  /// In en, this message translates to:
  /// **'Uploading… {percent}%'**
  String attUploading(int percent);

  /// No description provided for @attUploadFailed.
  ///
  /// In en, this message translates to:
  /// **'Upload failed'**
  String get attUploadFailed;

  /// No description provided for @attUploaded.
  ///
  /// In en, this message translates to:
  /// **'Receipt added'**
  String get attUploaded;

  /// No description provided for @attWrongType.
  ///
  /// In en, this message translates to:
  /// **'Only JPG, PNG or PDF files can be attached.'**
  String get attWrongType;

  /// No description provided for @attTooBig.
  ///
  /// In en, this message translates to:
  /// **'This file is larger than 10 MB. Take a photo instead, or use a smaller PDF.'**
  String get attTooBig;

  /// No description provided for @attCameraDenied.
  ///
  /// In en, this message translates to:
  /// **'Camera access is off. Allow it in your phone\'s Settings to photograph receipts, or choose a file instead.'**
  String get attCameraDenied;

  /// No description provided for @attPhotosDenied.
  ///
  /// In en, this message translates to:
  /// **'Photo access is off. Allow it in your phone\'s Settings, or take a photo instead.'**
  String get attPhotosDenied;

  /// No description provided for @attNone.
  ///
  /// In en, this message translates to:
  /// **'No receipt yet'**
  String get attNone;

  /// No description provided for @attAddOnly.
  ///
  /// In en, this message translates to:
  /// **'This record is Done: proof can be added, but not removed.'**
  String get attAddOnly;

  /// No description provided for @attRemove.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get attRemove;

  /// No description provided for @attRemoveTitle.
  ///
  /// In en, this message translates to:
  /// **'Remove this receipt?'**
  String get attRemoveTitle;

  /// No description provided for @attRemoveBody.
  ///
  /// In en, this message translates to:
  /// **'The file is deleted. This is only possible while the record is Draft or Pending.'**
  String get attRemoveBody;

  /// No description provided for @attRemoved.
  ///
  /// In en, this message translates to:
  /// **'Receipt removed'**
  String get attRemoved;

  /// No description provided for @attQueued.
  ///
  /// In en, this message translates to:
  /// **'Uploaded when you save'**
  String get attQueued;

  /// No description provided for @attSavedUploadFailed.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Saved, but 1 receipt could not be uploaded. Add it again from the transaction.} other{Saved, but {count} receipts could not be uploaded. Add them again from the transaction.}}'**
  String attSavedUploadFailed(int count);

  /// No description provided for @attOpenFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t open the file. Try again.'**
  String get attOpenFailed;

  /// No description provided for @attPdf.
  ///
  /// In en, this message translates to:
  /// **'PDF'**
  String get attPdf;

  /// No description provided for @attProofCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{Proof} other{Proof ({count})}}'**
  String attProofCount(int count);

  /// No description provided for @attPaymentProofTitle.
  ///
  /// In en, this message translates to:
  /// **'Payment proof'**
  String get attPaymentProofTitle;

  /// No description provided for @attPaymentProofMessage.
  ///
  /// In en, this message translates to:
  /// **'Payments are posted, so proof can be added but never removed.'**
  String get attPaymentProofMessage;

  /// No description provided for @attClose.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get attClose;

  /// No description provided for @attOpen.
  ///
  /// In en, this message translates to:
  /// **'Open {name}'**
  String attOpen(String name);

  /// No description provided for @serverAddressTitle.
  ///
  /// In en, this message translates to:
  /// **'Server address'**
  String get serverAddressTitle;

  /// No description provided for @serverAddressHelp.
  ///
  /// In en, this message translates to:
  /// **'Test builds only. Enter the address of the computer running FinBardo, on the same Wi-Fi as this phone.'**
  String get serverAddressHelp;

  /// No description provided for @serverAddressLabel.
  ///
  /// In en, this message translates to:
  /// **'Address'**
  String get serverAddressLabel;

  /// No description provided for @serverAddressHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. http://192.168.1.20:3000'**
  String get serverAddressHint;

  /// No description provided for @serverAddressInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter an address like http://192.168.1.20:3000'**
  String get serverAddressInvalid;

  /// No description provided for @serverAddressTest.
  ///
  /// In en, this message translates to:
  /// **'Test connection'**
  String get serverAddressTest;

  /// No description provided for @serverAddressOk.
  ///
  /// In en, this message translates to:
  /// **'Connected: the server and its database answer.'**
  String get serverAddressOk;

  /// No description provided for @serverAddressUnreachable.
  ///
  /// In en, this message translates to:
  /// **'Can\'t reach the server. Check the address, the Wi-Fi and the PC firewall.'**
  String get serverAddressUnreachable;

  /// No description provided for @serverAddressSave.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get serverAddressSave;

  /// No description provided for @serverAddressReset.
  ///
  /// In en, this message translates to:
  /// **'Use the default'**
  String get serverAddressReset;

  /// No description provided for @serverAddressSaved.
  ///
  /// In en, this message translates to:
  /// **'Server address saved'**
  String get serverAddressSaved;

  /// No description provided for @serverAddressCurrent.
  ///
  /// In en, this message translates to:
  /// **'Server: {address}'**
  String serverAddressCurrent(String address);

  /// No description provided for @serverAddressNotSet.
  ///
  /// In en, this message translates to:
  /// **'Server: not set'**
  String get serverAddressNotSet;

  /// No description provided for @serverAddressChange.
  ///
  /// In en, this message translates to:
  /// **'Change'**
  String get serverAddressChange;

  /// No description provided for @serverAddressRequired.
  ///
  /// In en, this message translates to:
  /// **'Set the server address first (tap Change below).'**
  String get serverAddressRequired;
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
