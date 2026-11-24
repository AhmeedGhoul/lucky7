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
  /// **'Lucky7'**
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
  /// **'Count it before you play it.'**
  String get loginTagline;

  /// No description provided for @loginDeedLabel.
  ///
  /// In en, this message translates to:
  /// **'LC FINANCE · TITLE DEED'**
  String get loginDeedLabel;

  /// No description provided for @loginFooter.
  ///
  /// In en, this message translates to:
  /// **'AIESEC in Bardo · every dinar on the board'**
  String get loginFooter;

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

  /// No description provided for @conflictsTitle.
  ///
  /// In en, this message translates to:
  /// **'Conflicts'**
  String get conflictsTitle;

  /// No description provided for @conflictsOpen.
  ///
  /// In en, this message translates to:
  /// **'Waiting'**
  String get conflictsOpen;

  /// No description provided for @conflictsDecided.
  ///
  /// In en, this message translates to:
  /// **'Decided'**
  String get conflictsDecided;

  /// No description provided for @conflictsNoneOpen.
  ///
  /// In en, this message translates to:
  /// **'No conflicts. Every change made offline reached the server.'**
  String get conflictsNoneOpen;

  /// No description provided for @conflictsNoneDecided.
  ///
  /// In en, this message translates to:
  /// **'No decided conflicts yet.'**
  String get conflictsNoneDecided;

  /// No description provided for @conflictsIntro.
  ///
  /// In en, this message translates to:
  /// **'A change made offline clashed with a newer version saved by someone else. The newer version stays until a decision is made.'**
  String get conflictsIntro;

  /// No description provided for @conflictsIntroVp.
  ///
  /// In en, this message translates to:
  /// **'Changes made offline that clashed with a newer version. You see everyone\'s; the person\'s phone carries out your decision the next time it syncs.'**
  String get conflictsIntroVp;

  /// No description provided for @conflictBy.
  ///
  /// In en, this message translates to:
  /// **'Made offline by {name}'**
  String conflictBy(String name);

  /// No description provided for @conflictWith.
  ///
  /// In en, this message translates to:
  /// **'Clashed with the version {name} saved on {time}'**
  String conflictWith(String name, String time);

  /// No description provided for @conflictWithUnknown.
  ///
  /// In en, this message translates to:
  /// **'Clashed with a newer version on the server'**
  String get conflictWithUnknown;

  /// No description provided for @conflictKeepCurrent.
  ///
  /// In en, this message translates to:
  /// **'Keep the current version'**
  String get conflictKeepCurrent;

  /// No description provided for @conflictApplyTheirs.
  ///
  /// In en, this message translates to:
  /// **'Apply {name}\'s change'**
  String conflictApplyTheirs(String name);

  /// No description provided for @conflictApplyMine.
  ///
  /// In en, this message translates to:
  /// **'Apply my change'**
  String get conflictApplyMine;

  /// No description provided for @conflictVpDecides.
  ///
  /// In en, this message translates to:
  /// **'This clashed with someone else\'s change: VP Finance decides whether yours is applied. You can keep their version.'**
  String get conflictVpDecides;

  /// No description provided for @conflictDecidedKeep.
  ///
  /// In en, this message translates to:
  /// **'Current version kept by {name}'**
  String conflictDecidedKeep(String name);

  /// No description provided for @conflictDecidedApply.
  ///
  /// In en, this message translates to:
  /// **'Offline change applied by {name}'**
  String conflictDecidedApply(String name);

  /// No description provided for @conflictDecidedDone.
  ///
  /// In en, this message translates to:
  /// **'Decided. The phone that made the change carries it out.'**
  String get conflictDecidedDone;

  /// No description provided for @conflictAlreadyDecided.
  ///
  /// In en, this message translates to:
  /// **'Already decided by someone else: that decision is carried out.'**
  String get conflictAlreadyDecided;

  /// No description provided for @conflictsMenuOpen.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{No conflicts} =1{1 waits for a decision} other{{count} wait for a decision}}'**
  String conflictsMenuOpen(int count);

  /// No description provided for @syncAllSaved.
  ///
  /// In en, this message translates to:
  /// **'Everything is saved on the server.'**
  String get syncAllSaved;

  /// No description provided for @unlockNoServer.
  ///
  /// In en, this message translates to:
  /// **'Unlocked, but the server can\'t be reached and this phone has nothing saved to open with yet. Check the internet, then try again.'**
  String get unlockNoServer;

  /// No description provided for @bgAttentionTitle.
  ///
  /// In en, this message translates to:
  /// **'Lucky7: a change needs your decision'**
  String get bgAttentionTitle;

  /// No description provided for @bgAttentionBody.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 change made on this phone could not be saved as it was} other{{count} changes made on this phone could not be saved as they were}}. Open the app to review.'**
  String bgAttentionBody(int count);

  /// No description provided for @txDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get txDelete;

  /// No description provided for @txDeleteTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete this transaction?'**
  String get txDeleteTitle;

  /// No description provided for @txDeleteBody.
  ///
  /// In en, this message translates to:
  /// **'It is removed for good. Nothing was posted, so no total changes. This can\'t be undone.'**
  String get txDeleteBody;

  /// No description provided for @txDeleteDoneTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete this Done transaction?'**
  String get txDeleteDoneTitle;

  /// No description provided for @txDeleteDoneBody.
  ///
  /// In en, this message translates to:
  /// **'It is reversed first, so balances and the P&L go back exactly as before, then removed from every list. The journal keeps both entries and the audit log keeps a copy. This can\'t be undone.'**
  String get txDeleteDoneBody;

  /// No description provided for @txDeleteReason.
  ///
  /// In en, this message translates to:
  /// **'Why delete it?'**
  String get txDeleteReason;

  /// No description provided for @txDeleted.
  ///
  /// In en, this message translates to:
  /// **'Transaction deleted'**
  String get txDeleted;

  /// No description provided for @txCorrect.
  ///
  /// In en, this message translates to:
  /// **'Correct'**
  String get txCorrect;

  /// No description provided for @txCorrectTitle.
  ///
  /// In en, this message translates to:
  /// **'Correct transaction'**
  String get txCorrectTitle;

  /// No description provided for @txCorrectReasonTitle.
  ///
  /// In en, this message translates to:
  /// **'Why correct it?'**
  String get txCorrectReasonTitle;

  /// No description provided for @txCorrectReasonBody.
  ///
  /// In en, this message translates to:
  /// **'The current version is reversed and the corrected one is posted, in one step. Balances and the P&L show only the corrected figures; the history keeps both.'**
  String get txCorrectReasonBody;

  /// No description provided for @txCorrected.
  ///
  /// In en, this message translates to:
  /// **'Transaction corrected'**
  String get txCorrected;

  /// No description provided for @apprNotAppliedTitle.
  ///
  /// In en, this message translates to:
  /// **'Not applied'**
  String get apprNotAppliedTitle;

  /// No description provided for @apprNotAppliedBody.
  ///
  /// In en, this message translates to:
  /// **'{reason} The request is still waiting: fix the cause (for example set the opening balances in Treasury), then approve again, or reject it.'**
  String apprNotAppliedBody(String reason);

  /// No description provided for @apprOk.
  ///
  /// In en, this message translates to:
  /// **'OK'**
  String get apprOk;

  /// No description provided for @opsReviewLeftAccepted.
  ///
  /// In en, this message translates to:
  /// **'Paid while accepted, then left GIS\'s accepted list without being approved: a refund to look at.'**
  String get opsReviewLeftAccepted;

  /// No description provided for @accTitle.
  ///
  /// In en, this message translates to:
  /// **'Accepted · forecast'**
  String get accTitle;

  /// No description provided for @accIntro.
  ///
  /// In en, this message translates to:
  /// **'Accepted in GIS this month (date marked accepted by host), not yet approved. Record payments and the contract here: when GIS approves them, they move to the main list with everything already linked.'**
  String get accIntro;

  /// No description provided for @accCardTitle.
  ///
  /// In en, this message translates to:
  /// **'Accepted this month · forecast'**
  String get accCardTitle;

  /// No description provided for @accCardBody.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{No one accepted this month yet} =1{1 accepted} other{{count} accepted}}'**
  String accCardBody(int count);

  /// No description provided for @accExpected.
  ///
  /// In en, this message translates to:
  /// **'Expected fees'**
  String get accExpected;

  /// No description provided for @accPaid.
  ///
  /// In en, this message translates to:
  /// **'Paid already'**
  String get accPaid;

  /// No description provided for @accCount.
  ///
  /// In en, this message translates to:
  /// **'Accepted'**
  String get accCount;

  /// No description provided for @accAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get accAll;

  /// No description provided for @accEmpty.
  ///
  /// In en, this message translates to:
  /// **'No one accepted in this programme this month.'**
  String get accEmpty;

  /// No description provided for @accStageHost.
  ///
  /// In en, this message translates to:
  /// **'Accepted by host'**
  String get accStageHost;

  /// No description provided for @accStageEp.
  ///
  /// In en, this message translates to:
  /// **'EP accepted the offer'**
  String get accStageEp;

  /// No description provided for @accStageHome.
  ///
  /// In en, this message translates to:
  /// **'Accepted by home'**
  String get accStageHome;

  /// No description provided for @accLeftTitle.
  ///
  /// In en, this message translates to:
  /// **'No longer accepted, paid something'**
  String get accLeftTitle;

  /// No description provided for @accLeftBody.
  ///
  /// In en, this message translates to:
  /// **'They left GIS\'s accepted list without being approved. Check whether a refund is due.'**
  String get accLeftBody;

  /// No description provided for @accAcceptedOn.
  ///
  /// In en, this message translates to:
  /// **'{stage} · {date}'**
  String accAcceptedOn(String stage, String date);

  /// No description provided for @accRefreshed.
  ///
  /// In en, this message translates to:
  /// **'Checked with GIS {time}'**
  String accRefreshed(String time);

  /// No description provided for @accNotRefreshed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t reach GIS: showing the last known list.'**
  String get accNotRefreshed;

  /// No description provided for @accParticipantNote.
  ///
  /// In en, this message translates to:
  /// **'Accepted in GIS, not yet approved. Payments and the contract you record now stay with them when GIS approves them.'**
  String get accParticipantNote;

  /// No description provided for @txWhoseMoney.
  ///
  /// In en, this message translates to:
  /// **'Whose money paid it?'**
  String get txWhoseMoney;

  /// No description provided for @txWhoseMoneyGiven.
  ///
  /// In en, this message translates to:
  /// **'LC money given to them'**
  String get txWhoseMoneyGiven;

  /// No description provided for @txWhoseMoneyOwn.
  ///
  /// In en, this message translates to:
  /// **'Their own money'**
  String get txWhoseMoneyOwn;

  /// No description provided for @txWhoseMoneyGivenHelp.
  ///
  /// In en, this message translates to:
  /// **'Paid out of the LC money {name} holds ({amount} TND). The LC owes them nothing.'**
  String txWhoseMoneyGivenHelp(String name, String amount);

  /// No description provided for @txWhoseMoneyOwnHelp.
  ///
  /// In en, this message translates to:
  /// **'{name} paid personally: the LC owes it back to them.'**
  String txWhoseMoneyOwnHelp(String name);

  /// No description provided for @syncSavedOnPhone.
  ///
  /// In en, this message translates to:
  /// **'Saved on this phone. It will be sent when the server answers.'**
  String get syncSavedOnPhone;

  /// No description provided for @syncTxWaitingBody.
  ///
  /// In en, this message translates to:
  /// **'Not on the server yet: it is not counted in any total or balance until the server accepts it.'**
  String get syncTxWaitingBody;

  /// No description provided for @syncTxReviewBody.
  ///
  /// In en, this message translates to:
  /// **'This change is kept on this phone until you decide what to do with it.'**
  String get syncTxReviewBody;

  /// No description provided for @syncNotCounted.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 change waiting to sync is} other{{count} changes waiting to sync are}} not counted here yet.'**
  String syncNotCounted(int count);

  /// No description provided for @syncWaiting.
  ///
  /// In en, this message translates to:
  /// **'Waiting to sync'**
  String get syncWaiting;

  /// No description provided for @syncRefused.
  ///
  /// In en, this message translates to:
  /// **'Not saved'**
  String get syncRefused;

  /// No description provided for @syncConflict.
  ///
  /// In en, this message translates to:
  /// **'Changed elsewhere'**
  String get syncConflict;

  /// No description provided for @syncBarWaiting.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 change waiting to sync} other{{count} changes waiting to sync}}'**
  String syncBarWaiting(int count);

  /// No description provided for @syncBarAttention.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 change needs your attention} other{{count} changes need your attention}}'**
  String syncBarAttention(int count);

  /// No description provided for @syncBarOpen.
  ///
  /// In en, this message translates to:
  /// **'Review'**
  String get syncBarOpen;

  /// No description provided for @syncScreenTitle.
  ///
  /// In en, this message translates to:
  /// **'Changes on this phone'**
  String get syncScreenTitle;

  /// No description provided for @syncScreenEmpty.
  ///
  /// In en, this message translates to:
  /// **'Everything is saved on the server.'**
  String get syncScreenEmpty;

  /// No description provided for @syncScreenIntro.
  ///
  /// In en, this message translates to:
  /// **'These changes are kept on this phone and sent in order as soon as the server answers.'**
  String get syncScreenIntro;

  /// No description provided for @syncSendNow.
  ///
  /// In en, this message translates to:
  /// **'Send now'**
  String get syncSendNow;

  /// No description provided for @syncRetry.
  ///
  /// In en, this message translates to:
  /// **'Send again'**
  String get syncRetry;

  /// No description provided for @syncDiscard.
  ///
  /// In en, this message translates to:
  /// **'Discard'**
  String get syncDiscard;

  /// No description provided for @syncDiscardConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Discard this change?'**
  String get syncDiscardConfirmTitle;

  /// No description provided for @syncDiscardConfirmBody.
  ///
  /// In en, this message translates to:
  /// **'It is deleted from this phone and never sent. This can\'t be undone.'**
  String get syncDiscardConfirmBody;

  /// No description provided for @syncKeepServer.
  ///
  /// In en, this message translates to:
  /// **'Keep their version'**
  String get syncKeepServer;

  /// No description provided for @syncApplyMine.
  ///
  /// In en, this message translates to:
  /// **'Apply mine again'**
  String get syncApplyMine;

  /// No description provided for @syncConflictBody.
  ///
  /// In en, this message translates to:
  /// **'Someone changed this record on the server after you opened it. Their version is kept until you choose.'**
  String get syncConflictBody;

  /// No description provided for @syncRefusedBody.
  ///
  /// In en, this message translates to:
  /// **'The server didn\'t accept it: {reason}'**
  String syncRefusedBody(String reason);

  /// No description provided for @syncRefusedNoReason.
  ///
  /// In en, this message translates to:
  /// **'The server didn\'t accept it.'**
  String get syncRefusedNoReason;

  /// No description provided for @syncSaved.
  ///
  /// In en, this message translates to:
  /// **'Saved {time}'**
  String syncSaved(String time);

  /// No description provided for @signOutPendingTitle.
  ///
  /// In en, this message translates to:
  /// **'Changes not sent yet'**
  String get signOutPendingTitle;

  /// No description provided for @signOutPendingBody.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 change on this phone has} other{{count} changes on this phone have}} not reached the server yet. Signing out deletes {count, plural, =1{it} other{them}}.'**
  String signOutPendingBody(int count);

  /// No description provided for @netLive.
  ///
  /// In en, this message translates to:
  /// **'Live'**
  String get netLive;

  /// No description provided for @netOffline.
  ///
  /// In en, this message translates to:
  /// **'Offline'**
  String get netOffline;

  /// No description provided for @netWaking.
  ///
  /// In en, this message translates to:
  /// **'Waking up'**
  String get netWaking;

  /// No description provided for @netBadgeLabel.
  ///
  /// In en, this message translates to:
  /// **'Connection: {state}. Tap to check again.'**
  String netBadgeLabel(String state);

  /// No description provided for @netOfflineTitle.
  ///
  /// In en, this message translates to:
  /// **'You\'re offline'**
  String get netOfflineTitle;

  /// No description provided for @netWakingTitle.
  ///
  /// In en, this message translates to:
  /// **'Server is waking up'**
  String get netWakingTitle;

  /// No description provided for @netSavedData.
  ///
  /// In en, this message translates to:
  /// **'Showing data saved on this phone.'**
  String get netSavedData;

  /// No description provided for @netSavedAt.
  ///
  /// In en, this message translates to:
  /// **'Saved {time}.'**
  String netSavedAt(String time);

  /// No description provided for @netBackOnline.
  ///
  /// In en, this message translates to:
  /// **'Back online. Data is up to date.'**
  String get netBackOnline;

  /// No description provided for @netRetry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get netRetry;

  /// No description provided for @splashWakingTitle.
  ///
  /// In en, this message translates to:
  /// **'Waking up the server…'**
  String get splashWakingTitle;

  /// No description provided for @splashWakingBody.
  ///
  /// In en, this message translates to:
  /// **'The free server sleeps when nobody uses it. The first start can take up to a minute.'**
  String get splashWakingBody;

  /// No description provided for @splashUnreachableTitle.
  ///
  /// In en, this message translates to:
  /// **'Can\'t reach the server'**
  String get splashUnreachableTitle;

  /// No description provided for @splashUnreachableBody.
  ///
  /// In en, this message translates to:
  /// **'Check your internet connection, then try again.'**
  String get splashUnreachableBody;

  /// No description provided for @splashRetry.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get splashRetry;

  /// No description provided for @splashContinue.
  ///
  /// In en, this message translates to:
  /// **'Continue anyway'**
  String get splashContinue;

  /// No description provided for @unlockTitle.
  ///
  /// In en, this message translates to:
  /// **'Welcome back'**
  String get unlockTitle;

  /// No description provided for @unlockBody.
  ///
  /// In en, this message translates to:
  /// **'Unlock Lucky7 with Face ID, your fingerprint or your phone passcode.'**
  String get unlockBody;

  /// No description provided for @unlockButton.
  ///
  /// In en, this message translates to:
  /// **'Unlock'**
  String get unlockButton;

  /// No description provided for @unlockUsePassword.
  ///
  /// In en, this message translates to:
  /// **'Use email and password'**
  String get unlockUsePassword;

  /// No description provided for @unlockFailed.
  ///
  /// In en, this message translates to:
  /// **'Not unlocked. Try again, or sign in with your email and password.'**
  String get unlockFailed;

  /// No description provided for @unlockReason.
  ///
  /// In en, this message translates to:
  /// **'Unlock Lucky7'**
  String get unlockReason;

  /// No description provided for @quickUnlockTitle.
  ///
  /// In en, this message translates to:
  /// **'Quick unlock'**
  String get quickUnlockTitle;

  /// No description provided for @quickUnlockSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Face ID, fingerprint or phone passcode instead of your password'**
  String get quickUnlockSubtitle;

  /// No description provided for @quickUnlockOfferTitle.
  ///
  /// In en, this message translates to:
  /// **'Turn on quick unlock?'**
  String get quickUnlockOfferTitle;

  /// No description provided for @quickUnlockOfferBody.
  ///
  /// In en, this message translates to:
  /// **'Next time, open Lucky7 with Face ID, your fingerprint or your phone passcode instead of typing your password. You stay signed in as long as you open the app at least once every 30 days.'**
  String get quickUnlockOfferBody;

  /// No description provided for @quickUnlockOfferYes.
  ///
  /// In en, this message translates to:
  /// **'Turn on'**
  String get quickUnlockOfferYes;

  /// No description provided for @quickUnlockEnableReason.
  ///
  /// In en, this message translates to:
  /// **'Turn on quick unlock for Lucky7'**
  String get quickUnlockEnableReason;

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

  /// No description provided for @roleViewer.
  ///
  /// In en, this message translates to:
  /// **'Viewer'**
  String get roleViewer;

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
  /// **'Users'**
  String get moreUsers;

  /// No description provided for @apprTitle.
  ///
  /// In en, this message translates to:
  /// **'Approvals'**
  String get apprTitle;

  /// No description provided for @apprMine.
  ///
  /// In en, this message translates to:
  /// **'My approval requests'**
  String get apprMine;

  /// No description provided for @apprWaiting.
  ///
  /// In en, this message translates to:
  /// **'Waiting'**
  String get apprWaiting;

  /// No description provided for @apprDecided.
  ///
  /// In en, this message translates to:
  /// **'Decided'**
  String get apprDecided;

  /// No description provided for @apprNoneWaiting.
  ///
  /// In en, this message translates to:
  /// **'Nothing waits for approval'**
  String get apprNoneWaiting;

  /// No description provided for @apprNoneDecided.
  ///
  /// In en, this message translates to:
  /// **'No decision yet'**
  String get apprNoneDecided;

  /// No description provided for @apprStatusWaiting.
  ///
  /// In en, this message translates to:
  /// **'Waiting for VP Finance'**
  String get apprStatusWaiting;

  /// No description provided for @apprStatusApproved.
  ///
  /// In en, this message translates to:
  /// **'Approved'**
  String get apprStatusApproved;

  /// No description provided for @apprStatusRejected.
  ///
  /// In en, this message translates to:
  /// **'Rejected'**
  String get apprStatusRejected;

  /// No description provided for @apprStatusCancelled.
  ///
  /// In en, this message translates to:
  /// **'Cancelled'**
  String get apprStatusCancelled;

  /// No description provided for @apprAskedBy.
  ///
  /// In en, this message translates to:
  /// **'Asked by {name} · {when}'**
  String apprAskedBy(String name, String when);

  /// No description provided for @apprNote.
  ///
  /// In en, this message translates to:
  /// **'VP Finance: {note}'**
  String apprNote(String note);

  /// No description provided for @apprApprove.
  ///
  /// In en, this message translates to:
  /// **'Approve'**
  String get apprApprove;

  /// No description provided for @apprReject.
  ///
  /// In en, this message translates to:
  /// **'Reject'**
  String get apprReject;

  /// No description provided for @apprRejectTitle.
  ///
  /// In en, this message translates to:
  /// **'Reject this change?'**
  String get apprRejectTitle;

  /// No description provided for @apprRejectBody.
  ///
  /// In en, this message translates to:
  /// **'Nothing is applied. The Finance Manager sees your note.'**
  String get apprRejectBody;

  /// No description provided for @apprRejectNote.
  ///
  /// In en, this message translates to:
  /// **'Why? The Finance Manager will see it'**
  String get apprRejectNote;

  /// No description provided for @apprCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel my request'**
  String get apprCancel;

  /// No description provided for @apprDoneApproved.
  ///
  /// In en, this message translates to:
  /// **'Approved and applied'**
  String get apprDoneApproved;

  /// No description provided for @apprDoneRejected.
  ///
  /// In en, this message translates to:
  /// **'Rejected'**
  String get apprDoneRejected;

  /// No description provided for @apprDoneCancelled.
  ///
  /// In en, this message translates to:
  /// **'Request cancelled'**
  String get apprDoneCancelled;

  /// No description provided for @apprWaitingBanner.
  ///
  /// In en, this message translates to:
  /// **'Waiting for VP Finance'**
  String get apprWaitingBanner;

  /// No description provided for @apprSent.
  ///
  /// In en, this message translates to:
  /// **'Sent to VP Finance for approval. Nothing changes until it is approved.'**
  String get apprSent;

  /// No description provided for @apprHomeCard.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 change waits for your approval} other{{count} changes wait for your approval}}'**
  String apprHomeCard(int count);

  /// No description provided for @usersIntro.
  ///
  /// In en, this message translates to:
  /// **'Who can use Lucky7 and what they may do. Accounts are never deleted: turn access off instead.'**
  String get usersIntro;

  /// No description provided for @usersAdd.
  ///
  /// In en, this message translates to:
  /// **'Add user'**
  String get usersAdd;

  /// No description provided for @usersEdit.
  ///
  /// In en, this message translates to:
  /// **'Edit user'**
  String get usersEdit;

  /// No description provided for @usersSaved.
  ///
  /// In en, this message translates to:
  /// **'User saved'**
  String get usersSaved;

  /// No description provided for @usersEmail.
  ///
  /// In en, this message translates to:
  /// **'Sign-in email'**
  String get usersEmail;

  /// No description provided for @usersEmailInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid email'**
  String get usersEmailInvalid;

  /// No description provided for @usersPassword.
  ///
  /// In en, this message translates to:
  /// **'First password'**
  String get usersPassword;

  /// No description provided for @usersPasswordHelp.
  ///
  /// In en, this message translates to:
  /// **'At least 12 characters. Give it to the person privately.'**
  String get usersPasswordHelp;

  /// No description provided for @usersPasswordShort.
  ///
  /// In en, this message translates to:
  /// **'At least 12 characters'**
  String get usersPasswordShort;

  /// No description provided for @usersRole.
  ///
  /// In en, this message translates to:
  /// **'Role'**
  String get usersRole;

  /// No description provided for @usersRoleVpShort.
  ///
  /// In en, this message translates to:
  /// **'VP'**
  String get usersRoleVpShort;

  /// No description provided for @usersRoleFmShort.
  ///
  /// In en, this message translates to:
  /// **'Manager'**
  String get usersRoleFmShort;

  /// No description provided for @usersRoleViewerShort.
  ///
  /// In en, this message translates to:
  /// **'Viewer'**
  String get usersRoleViewerShort;

  /// No description provided for @usersRoleVpHelp.
  ///
  /// In en, this message translates to:
  /// **'VP Finance: sees and does everything, manages users and approves the managers\' changes.'**
  String get usersRoleVpHelp;

  /// No description provided for @usersRoleFmHelp.
  ///
  /// In en, this message translates to:
  /// **'Finance Manager: records everything; what moves money waits for VP Finance\'s approval.'**
  String get usersRoleFmHelp;

  /// No description provided for @usersRoleViewerHelp.
  ///
  /// In en, this message translates to:
  /// **'Viewer: sees everything, changes nothing.'**
  String get usersRoleViewerHelp;

  /// No description provided for @usersSelfNote.
  ///
  /// In en, this message translates to:
  /// **'This is your own account: your role and access can\'t be changed here.'**
  String get usersSelfNote;

  /// No description provided for @usersActive.
  ///
  /// In en, this message translates to:
  /// **'Can sign in'**
  String get usersActive;

  /// No description provided for @usersActiveHelp.
  ///
  /// In en, this message translates to:
  /// **'Turn off to block this account. Its history stays.'**
  String get usersActiveHelp;

  /// No description provided for @usersInactive.
  ///
  /// In en, this message translates to:
  /// **'No access'**
  String get usersInactive;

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
  /// **'UIB'**
  String get srcBank1;

  /// No description provided for @srcBank2.
  ///
  /// In en, this message translates to:
  /// **'Attijari'**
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
  /// **'LC money given to a member'**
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
  /// **'Description'**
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

  /// No description provided for @sortDateNewest.
  ///
  /// In en, this message translates to:
  /// **'Newest first'**
  String get sortDateNewest;

  /// No description provided for @sortDateOldest.
  ///
  /// In en, this message translates to:
  /// **'Oldest first'**
  String get sortDateOldest;

  /// No description provided for @sortAmountHigh.
  ///
  /// In en, this message translates to:
  /// **'Highest amount first'**
  String get sortAmountHigh;

  /// No description provided for @sortAmountLow.
  ///
  /// In en, this message translates to:
  /// **'Lowest amount first'**
  String get sortAmountLow;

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

  /// No description provided for @txSummaryPending.
  ///
  /// In en, this message translates to:
  /// **'Pending, not counted yet: {income} in, {expense} out'**
  String txSummaryPending(String income, String expense);

  /// No description provided for @txSummaryNet.
  ///
  /// In en, this message translates to:
  /// **'Net'**
  String get txSummaryNet;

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
  /// **'Accounting detail'**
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
  /// **'UIB'**
  String get locBank1;

  /// No description provided for @locBank2.
  ///
  /// In en, this message translates to:
  /// **'Attijari'**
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
  /// **'UIB + Attijari + Petty Cash. Money held by people is not included.'**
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

  /// No description provided for @trActivity.
  ///
  /// In en, this message translates to:
  /// **'Activity'**
  String get trActivity;

  /// No description provided for @trActivityEmpty.
  ///
  /// In en, this message translates to:
  /// **'No treasury operation yet'**
  String get trActivityEmpty;

  /// No description provided for @trActivityEmptyBody.
  ///
  /// In en, this message translates to:
  /// **'Deposits, withdrawals, transfers, handovers and reimbursements appear here, newest first.'**
  String get trActivityEmptyBody;

  /// No description provided for @trActivityBy.
  ///
  /// In en, this message translates to:
  /// **'{date} · by {name}'**
  String trActivityBy(String date, String name);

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
  /// **'All three places are at zero. VP Finance starts by opening each one and setting its opening balance.'**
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
  /// **'Money given to members'**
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
  /// **'Treasury corrections'**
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
  /// **'Member hands over'**
  String get opHandover;

  /// No description provided for @opReimburse.
  ///
  /// In en, this message translates to:
  /// **'Reimburse'**
  String get opReimburse;

  /// No description provided for @opAdvance.
  ///
  /// In en, this message translates to:
  /// **'Give to a member'**
  String get opAdvance;

  /// No description provided for @opAdvanceReturn.
  ///
  /// In en, this message translates to:
  /// **'Advance return'**
  String get opAdvanceReturn;

  /// No description provided for @opAdvanceSettle.
  ///
  /// In en, this message translates to:
  /// **'Member returns money'**
  String get opAdvanceSettle;

  /// No description provided for @opReturnAdvance.
  ///
  /// In en, this message translates to:
  /// **'Member returns money'**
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
  /// **'Correction in'**
  String get mvCorrectionIn;

  /// No description provided for @mvCorrectionOut.
  ///
  /// In en, this message translates to:
  /// **'Correction out'**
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
  /// **'A difference nobody can explain yet. It needs a reason and stays apart until it is explained.'**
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
  /// **'Move money between UIB, Attijari and Petty Cash.'**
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
  /// **'Give LC money to a member who will spend it for the LC. It is not an expense yet: when they pay, record the expense with Cash, the member, and \"LC money given to them\". Money left over comes back with \"Member returns money\".'**
  String get introAdvance;

  /// No description provided for @introAdvanceReturn.
  ///
  /// In en, this message translates to:
  /// **'The member gives back LC money they did not spend.'**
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
  /// **'Record each one as a Done expense: Cash, the member, and \"LC money given to them\". Then return the unused money here.'**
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

  /// No description provided for @opCashDepositHelp.
  ///
  /// In en, this message translates to:
  /// **'Cash taken from Petty Cash and put into this bank account. No income, no P&L effect.'**
  String get opCashDepositHelp;

  /// No description provided for @opCashWithdrawalHelp.
  ///
  /// In en, this message translates to:
  /// **'Cash taken out of this bank account into Petty Cash. No expense, no P&L effect.'**
  String get opCashWithdrawalHelp;

  /// No description provided for @opMoreThanBalance.
  ///
  /// In en, this message translates to:
  /// **'{location} only has {amount}'**
  String opMoreThanBalance(String location, String amount);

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
  /// **'At most {amount}: what the member holds'**
  String opMoreThanHeld(String amount);

  /// No description provided for @opMoreThanAdvance.
  ///
  /// In en, this message translates to:
  /// **'At most {amount}: the open advance'**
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
  /// **'Enter the balance this location had when Lucky7 started. It can be set once.'**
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
  /// **'At most {amount}: what is still owed'**
  String reimbMoreThanOwed(String amount);

  /// No description provided for @reimbPayNow.
  ///
  /// In en, this message translates to:
  /// **'Amount you pay now'**
  String get reimbPayNow;

  /// No description provided for @reimbPayNowHelp.
  ///
  /// In en, this message translates to:
  /// **'Pay part or all of it: the amount is split over the expenses below, oldest first. You can still change each line.'**
  String get reimbPayNowHelp;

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
  /// **'Expected in the books'**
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
  /// **'Saved as under investigation. Nothing changes until VP Finance decides.'**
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
  /// **'The difference was explained. Nothing changes.'**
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
  /// **'Email'**
  String get personEmail;

  /// No description provided for @personEmailInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid email'**
  String get personEmailInvalid;

  /// No description provided for @personPhone.
  ///
  /// In en, this message translates to:
  /// **'Phone'**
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
  /// **'Balances come from the recorded money and can’t be edited by hand.'**
  String get stmtReadOnly;

  /// No description provided for @pnlTitle.
  ///
  /// In en, this message translates to:
  /// **'P&L report'**
  String get pnlTitle;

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
  /// **'Nothing recorded in this period'**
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
  /// **'Only money that really came in or went out is counted. Drafts, reminders, moves between UIB, Attijari and Petty Cash, handovers, reimbursements and amounts not paid yet are left out.'**
  String get pnlExcludedBody;

  /// No description provided for @pnlAccountTotal.
  ///
  /// In en, this message translates to:
  /// **'Total for the period'**
  String get pnlAccountTotal;

  /// No description provided for @pnlNoEntries.
  ///
  /// In en, this message translates to:
  /// **'Nothing recorded in this period'**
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

  /// No description provided for @dashTreasuryTotal.
  ///
  /// In en, this message translates to:
  /// **'Total in bank and cash'**
  String get dashTreasuryTotal;

  /// No description provided for @dashMembersTitle.
  ///
  /// In en, this message translates to:
  /// **'With members'**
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

  /// No description provided for @opsStatusReapproved.
  ///
  /// In en, this message translates to:
  /// **'Re-approved'**
  String get opsStatusReapproved;

  /// No description provided for @dashPayNc.
  ///
  /// In en, this message translates to:
  /// **'Pay DM'**
  String get dashPayNc;

  /// No description provided for @dashAddTodo.
  ///
  /// In en, this message translates to:
  /// **'Add To-Do'**
  String get dashAddTodo;

  /// No description provided for @dashOperations.
  ///
  /// In en, this message translates to:
  /// **'Operations'**
  String get dashOperations;

  /// No description provided for @dashStatistics.
  ///
  /// In en, this message translates to:
  /// **'Statistics'**
  String get dashStatistics;

  /// No description provided for @opsReapprovedMark.
  ///
  /// In en, this message translates to:
  /// **'Re-approved exchange participant'**
  String get opsReapprovedMark;

  /// No description provided for @opsReapprovedTitle.
  ///
  /// In en, this message translates to:
  /// **'Re-approved'**
  String get opsReapprovedTitle;

  /// No description provided for @opsReapprovedConfirm.
  ///
  /// In en, this message translates to:
  /// **'This participant was re-approved. They owe nothing and this APD is not counted in the DM amount.'**
  String get opsReapprovedConfirm;

  /// No description provided for @opsReapprovedBody.
  ///
  /// In en, this message translates to:
  /// **'Owes nothing. Not counted in the DM amount.'**
  String get opsReapprovedBody;

  /// No description provided for @opsReapprovedBy.
  ///
  /// In en, this message translates to:
  /// **'Marked by {name} on {date}'**
  String opsReapprovedBy(String name, String date);

  /// No description provided for @opsReportedToNc.
  ///
  /// In en, this message translates to:
  /// **'Reported to the DM?'**
  String get opsReportedToNc;

  /// No description provided for @opsNotReportedTitle.
  ///
  /// In en, this message translates to:
  /// **'Not reported yet'**
  String get opsNotReportedTitle;

  /// No description provided for @opsNotReportedBody.
  ///
  /// In en, this message translates to:
  /// **'You will get a notification until you answer Yes.'**
  String get opsNotReportedBody;

  /// No description provided for @opsReapprovedUndo.
  ///
  /// In en, this message translates to:
  /// **'Undo re-approved'**
  String get opsReapprovedUndo;

  /// No description provided for @opsReapprovedUndoTitle.
  ///
  /// In en, this message translates to:
  /// **'Undo re-approved?'**
  String get opsReapprovedUndoTitle;

  /// No description provided for @opsReapprovedUndoConfirm.
  ///
  /// In en, this message translates to:
  /// **'The amount due goes back to what it was, and this APD counts again in the DM amount.'**
  String get opsReapprovedUndoConfirm;

  /// No description provided for @opsReapprovedSaved.
  ///
  /// In en, this message translates to:
  /// **'Saved'**
  String get opsReapprovedSaved;

  /// No description provided for @opsRecordDisabledReapproved.
  ///
  /// In en, this message translates to:
  /// **'Re-approved: nothing to collect.'**
  String get opsRecordDisabledReapproved;

  /// No description provided for @opsMethodBank1.
  ///
  /// In en, this message translates to:
  /// **'UIB'**
  String get opsMethodBank1;

  /// No description provided for @opsMethodBank2.
  ///
  /// In en, this message translates to:
  /// **'Attijari'**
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
  /// **'The GIS status went back to an earlier step, for example from approved to accepted.'**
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

  /// No description provided for @opsFilterMonth.
  ///
  /// In en, this message translates to:
  /// **'Month'**
  String get opsFilterMonth;

  /// No description provided for @opsThisMonth.
  ///
  /// In en, this message translates to:
  /// **'This month'**
  String get opsThisMonth;

  /// No description provided for @opsLastMonth.
  ///
  /// In en, this message translates to:
  /// **'Last month'**
  String get opsLastMonth;

  /// No description provided for @opsAllMonths.
  ///
  /// In en, this message translates to:
  /// **'All months'**
  String get opsAllMonths;

  /// No description provided for @opsPrevMonth.
  ///
  /// In en, this message translates to:
  /// **'Previous month'**
  String get opsPrevMonth;

  /// No description provided for @opsNextMonth.
  ///
  /// In en, this message translates to:
  /// **'Next month'**
  String get opsNextMonth;

  /// No description provided for @opsProgrammeOther.
  ///
  /// In en, this message translates to:
  /// **'Other'**
  String get opsProgrammeOther;

  /// No description provided for @opsMonthLoading.
  ///
  /// In en, this message translates to:
  /// **'Loading {month} from AIESEC GIS…'**
  String opsMonthLoading(String month);

  /// No description provided for @opsMonthLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'{month} could not be loaded from AIESEC GIS. You see what was already loaded.'**
  String opsMonthLoadFailed(String month);

  /// No description provided for @opsMonthNote.
  ///
  /// In en, this message translates to:
  /// **'Approved for OGX, realized for ICX, in this month'**
  String get opsMonthNote;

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
  /// **'At least {paid}: already paid'**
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
  /// **'At most {amount}: still to pay'**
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

  /// No description provided for @opsMethodHelp.
  ///
  /// In en, this message translates to:
  /// **'UIB or Attijari: a bank transfer, or virement. Cash: paid in cash.'**
  String get opsMethodHelp;

  /// No description provided for @opsPaymentDescription.
  ///
  /// In en, this message translates to:
  /// **'Description'**
  String get opsPaymentDescription;

  /// No description provided for @opsPaymentDescriptionHint.
  ///
  /// In en, this message translates to:
  /// **'Anything useful, e.g. first instalment'**
  String get opsPaymentDescriptionHint;

  /// No description provided for @opsContractHolder.
  ///
  /// In en, this message translates to:
  /// **'Contract kept by'**
  String get opsContractHolder;

  /// No description provided for @opsContractHolderNone.
  ///
  /// In en, this message translates to:
  /// **'Nobody chosen'**
  String get opsContractHolderNone;

  /// No description provided for @opsContractHolderPick.
  ///
  /// In en, this message translates to:
  /// **'Who keeps the contract?'**
  String get opsContractHolderPick;

  /// No description provided for @opsContractHolderClear.
  ///
  /// In en, this message translates to:
  /// **'Remove person'**
  String get opsContractHolderClear;

  /// No description provided for @opsCollectedBy.
  ///
  /// In en, this message translates to:
  /// **'Collected by'**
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

  /// No description provided for @opsApplicantId.
  ///
  /// In en, this message translates to:
  /// **'Applicant ID'**
  String get opsApplicantId;

  /// No description provided for @opsOpportunityId.
  ///
  /// In en, this message translates to:
  /// **'Opportunity ID'**
  String get opsOpportunityId;

  /// No description provided for @opsCreatedAt.
  ///
  /// In en, this message translates to:
  /// **'Application created'**
  String get opsCreatedAt;

  /// No description provided for @opsSlotStart.
  ///
  /// In en, this message translates to:
  /// **'Slot start'**
  String get opsSlotStart;

  /// No description provided for @opsExperienceEnd.
  ///
  /// In en, this message translates to:
  /// **'Experience ends'**
  String get opsExperienceEnd;

  /// No description provided for @opsOpenPnl.
  ///
  /// In en, this message translates to:
  /// **'See in the P&L'**
  String get opsOpenPnl;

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
  /// **'Payments are final, so proof can be added but never removed.'**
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
  /// **'Test builds only. Enter the address of the computer running Lucky7, on the same Wi-Fi as this phone.'**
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
  /// **'Set the server address first: tap Change below.'**
  String get serverAddressRequired;

  /// No description provided for @ncTitle.
  ///
  /// In en, this message translates to:
  /// **'DM'**
  String get ncTitle;

  /// No description provided for @ncYearPrevious.
  ///
  /// In en, this message translates to:
  /// **'Previous year'**
  String get ncYearPrevious;

  /// No description provided for @ncYearNext.
  ///
  /// In en, this message translates to:
  /// **'Next year'**
  String get ncYearNext;

  /// No description provided for @ncHelp.
  ///
  /// In en, this message translates to:
  /// **'Each month the LC owes the DM 798.180 TND plus a fee for every outgoing APD and every incoming realization counted from GIS. Only a payment is an expense.'**
  String get ncHelp;

  /// No description provided for @ncNoMonths.
  ///
  /// In en, this message translates to:
  /// **'No month to show for {year}.'**
  String ncNoMonths(String year);

  /// No description provided for @ncOwedIn.
  ///
  /// In en, this message translates to:
  /// **'Owed in {year}'**
  String ncOwedIn(String year);

  /// No description provided for @ncPaid.
  ///
  /// In en, this message translates to:
  /// **'Paid'**
  String get ncPaid;

  /// No description provided for @ncLeft.
  ///
  /// In en, this message translates to:
  /// **'Left to pay'**
  String get ncLeft;

  /// No description provided for @ncDue.
  ///
  /// In en, this message translates to:
  /// **'Amount due'**
  String get ncDue;

  /// No description provided for @ncPayBy.
  ///
  /// In en, this message translates to:
  /// **'Pay by {date}'**
  String ncPayBy(String date);

  /// No description provided for @ncPayByLabel.
  ///
  /// In en, this message translates to:
  /// **'Pay by'**
  String get ncPayByLabel;

  /// No description provided for @ncPaidOn.
  ///
  /// In en, this message translates to:
  /// **'Paid on {dates}'**
  String ncPaidOn(String dates);

  /// No description provided for @ncLate.
  ///
  /// In en, this message translates to:
  /// **'Late'**
  String get ncLate;

  /// No description provided for @ncStatusNotCalculated.
  ///
  /// In en, this message translates to:
  /// **'Not calculated'**
  String get ncStatusNotCalculated;

  /// No description provided for @ncStatusUnpaid.
  ///
  /// In en, this message translates to:
  /// **'Not paid'**
  String get ncStatusUnpaid;

  /// No description provided for @ncStatusPartial.
  ///
  /// In en, this message translates to:
  /// **'Paid in part'**
  String get ncStatusPartial;

  /// No description provided for @ncStatusPaid.
  ///
  /// In en, this message translates to:
  /// **'Paid'**
  String get ncStatusPaid;

  /// No description provided for @ncLineFixed.
  ///
  /// In en, this message translates to:
  /// **'Fixed payment'**
  String get ncLineFixed;

  /// No description provided for @ncChangePayBy.
  ///
  /// In en, this message translates to:
  /// **'Change the pay-by date'**
  String get ncChangePayBy;

  /// No description provided for @ncPayByChanged.
  ///
  /// In en, this message translates to:
  /// **'Pay-by date changed'**
  String get ncPayByChanged;

  /// No description provided for @ncChanged.
  ///
  /// In en, this message translates to:
  /// **'GIS counts changed since this month was calculated. Recalculate to update the amount.'**
  String get ncChanged;

  /// No description provided for @ncUnpriced.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 participant could not be counted (no programme or no duration). Check it in Operations.} other{{count} participants could not be counted (no programme or no duration). Check them in Operations.}}'**
  String ncUnpriced(int count);

  /// No description provided for @ncHowTitle.
  ///
  /// In en, this message translates to:
  /// **'How it was calculated'**
  String get ncHowTitle;

  /// No description provided for @ncHowTitleLive.
  ///
  /// In en, this message translates to:
  /// **'Estimate from GIS'**
  String get ncHowTitleLive;

  /// No description provided for @ncCalculatedBy.
  ///
  /// In en, this message translates to:
  /// **'Calculated by {name}'**
  String ncCalculatedBy(String name);

  /// No description provided for @ncCalculate.
  ///
  /// In en, this message translates to:
  /// **'Calculate from GIS'**
  String get ncCalculate;

  /// No description provided for @ncRecalculate.
  ///
  /// In en, this message translates to:
  /// **'Recalculate from GIS'**
  String get ncRecalculate;

  /// No description provided for @ncCalculated.
  ///
  /// In en, this message translates to:
  /// **'Month calculated'**
  String get ncCalculated;

  /// No description provided for @ncPaymentsTitle.
  ///
  /// In en, this message translates to:
  /// **'Payments'**
  String get ncPaymentsTitle;

  /// No description provided for @ncNoPayments.
  ///
  /// In en, this message translates to:
  /// **'No payment yet.'**
  String get ncNoPayments;

  /// No description provided for @ncReverseTitle.
  ///
  /// In en, this message translates to:
  /// **'Reverse this payment?'**
  String get ncReverseTitle;

  /// No description provided for @ncReverseBody.
  ///
  /// In en, this message translates to:
  /// **'The expense and the money leaving the bank are cancelled with a reversal. The payment stays in the history.'**
  String get ncReverseBody;

  /// No description provided for @ncReverse.
  ///
  /// In en, this message translates to:
  /// **'Reverse'**
  String get ncReverse;

  /// No description provided for @ncReversed.
  ///
  /// In en, this message translates to:
  /// **'Payment reversed'**
  String get ncReversed;

  /// No description provided for @ncReversedLabel.
  ///
  /// In en, this message translates to:
  /// **'Reversed: {reason}'**
  String ncReversedLabel(String reason);

  /// No description provided for @ncRecordPayment.
  ///
  /// In en, this message translates to:
  /// **'Record payment'**
  String get ncRecordPayment;

  /// No description provided for @ncPaymentSaved.
  ///
  /// In en, this message translates to:
  /// **'Payment recorded'**
  String get ncPaymentSaved;

  /// No description provided for @ncPayHelp.
  ///
  /// In en, this message translates to:
  /// **'{amount} left for this month. A part payment pays the fixed amount first.'**
  String ncPayHelp(String amount);

  /// No description provided for @ncPayFrom.
  ///
  /// In en, this message translates to:
  /// **'Paid from'**
  String get ncPayFrom;

  /// No description provided for @todoTitle.
  ///
  /// In en, this message translates to:
  /// **'To-Do'**
  String get todoTitle;

  /// No description provided for @todoAdd.
  ///
  /// In en, this message translates to:
  /// **'New item'**
  String get todoAdd;

  /// No description provided for @todoEdit.
  ///
  /// In en, this message translates to:
  /// **'Edit item'**
  String get todoEdit;

  /// No description provided for @todoMine.
  ///
  /// In en, this message translates to:
  /// **'Mine'**
  String get todoMine;

  /// No description provided for @todoEveryone.
  ///
  /// In en, this message translates to:
  /// **'Everyone'**
  String get todoEveryone;

  /// No description provided for @todoEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'Nothing to do'**
  String get todoEmptyTitle;

  /// No description provided for @todoEmptyBody.
  ///
  /// In en, this message translates to:
  /// **'Write down a purchase to make, money to collect or anything to remember.'**
  String get todoEmptyBody;

  /// No description provided for @todoLate.
  ///
  /// In en, this message translates to:
  /// **'Late'**
  String get todoLate;

  /// No description provided for @todoToday.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get todoToday;

  /// No description provided for @todoUpcoming.
  ///
  /// In en, this message translates to:
  /// **'Coming up'**
  String get todoUpcoming;

  /// No description provided for @todoNoDate.
  ///
  /// In en, this message translates to:
  /// **'No date'**
  String get todoNoDate;

  /// No description provided for @todoShowDone.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Show 1 done item} other{Show {count} done items}}'**
  String todoShowDone(int count);

  /// No description provided for @todoHideDone.
  ///
  /// In en, this message translates to:
  /// **'Hide done items'**
  String get todoHideDone;

  /// No description provided for @todoDue.
  ///
  /// In en, this message translates to:
  /// **'Due {date}'**
  String todoDue(String date);

  /// No description provided for @todoPriorityLow.
  ///
  /// In en, this message translates to:
  /// **'Low'**
  String get todoPriorityLow;

  /// No description provided for @todoPriorityMedium.
  ///
  /// In en, this message translates to:
  /// **'Medium'**
  String get todoPriorityMedium;

  /// No description provided for @todoPriorityHigh.
  ///
  /// In en, this message translates to:
  /// **'High'**
  String get todoPriorityHigh;

  /// No description provided for @todoStatusTodo.
  ///
  /// In en, this message translates to:
  /// **'To do'**
  String get todoStatusTodo;

  /// No description provided for @todoStatusInProgress.
  ///
  /// In en, this message translates to:
  /// **'In progress'**
  String get todoStatusInProgress;

  /// No description provided for @todoStatusDone.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get todoStatusDone;

  /// No description provided for @todoSaved.
  ///
  /// In en, this message translates to:
  /// **'Saved'**
  String get todoSaved;

  /// No description provided for @todoDeleted.
  ///
  /// In en, this message translates to:
  /// **'Deleted'**
  String get todoDeleted;

  /// No description provided for @todoDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get todoDelete;

  /// No description provided for @todoNoMoneyHelp.
  ///
  /// In en, this message translates to:
  /// **'A reminder only: no money is recorded. When it happens, record a transaction.'**
  String get todoNoMoneyHelp;

  /// No description provided for @todoFieldTitle.
  ///
  /// In en, this message translates to:
  /// **'What to do'**
  String get todoFieldTitle;

  /// No description provided for @todoFieldTitleHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. Collect 250 TND from Sami'**
  String get todoFieldTitleHint;

  /// No description provided for @todoTitleRequired.
  ///
  /// In en, this message translates to:
  /// **'Write what to do'**
  String get todoTitleRequired;

  /// No description provided for @todoFieldDescription.
  ///
  /// In en, this message translates to:
  /// **'Details'**
  String get todoFieldDescription;

  /// No description provided for @todoFieldDue.
  ///
  /// In en, this message translates to:
  /// **'Due date'**
  String get todoFieldDue;

  /// No description provided for @todoFieldPriority.
  ///
  /// In en, this message translates to:
  /// **'Priority'**
  String get todoFieldPriority;

  /// No description provided for @todoFieldStatus.
  ///
  /// In en, this message translates to:
  /// **'Status'**
  String get todoFieldStatus;

  /// No description provided for @todoFieldAmount.
  ///
  /// In en, this message translates to:
  /// **'Expected amount'**
  String get todoFieldAmount;

  /// No description provided for @todoFieldAmountHelp.
  ///
  /// In en, this message translates to:
  /// **'An estimate to remember. It is not recorded anywhere.'**
  String get todoFieldAmountHelp;

  /// No description provided for @todoFieldPerson.
  ///
  /// In en, this message translates to:
  /// **'Person'**
  String get todoFieldPerson;

  /// No description provided for @todoFieldPersonHelp.
  ///
  /// In en, this message translates to:
  /// **'Who it is about, e.g. who to collect money from.'**
  String get todoFieldPersonHelp;

  /// No description provided for @todoNoPerson.
  ///
  /// In en, this message translates to:
  /// **'Nobody'**
  String get todoNoPerson;

  /// No description provided for @todoFieldResponsible.
  ///
  /// In en, this message translates to:
  /// **'Responsible'**
  String get todoFieldResponsible;

  /// No description provided for @notifTitle.
  ///
  /// In en, this message translates to:
  /// **'Notifications'**
  String get notifTitle;

  /// No description provided for @notifEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'All good'**
  String get notifEmptyTitle;

  /// No description provided for @notifEmptyBody.
  ///
  /// In en, this message translates to:
  /// **'Nothing needs your attention right now.'**
  String get notifEmptyBody;

  /// No description provided for @statsTitle.
  ///
  /// In en, this message translates to:
  /// **'Statistics'**
  String get statsTitle;

  /// No description provided for @statsMonths.
  ///
  /// In en, this message translates to:
  /// **'{count} months'**
  String statsMonths(int count);

  /// No description provided for @statsIncomeVsExpenses.
  ///
  /// In en, this message translates to:
  /// **'Income and expenses by month'**
  String get statsIncomeVsExpenses;

  /// No description provided for @statsIncome.
  ///
  /// In en, this message translates to:
  /// **'Income'**
  String get statsIncome;

  /// No description provided for @statsExpenses.
  ///
  /// In en, this message translates to:
  /// **'Expenses'**
  String get statsExpenses;

  /// No description provided for @statsNet.
  ///
  /// In en, this message translates to:
  /// **'Net result'**
  String get statsNet;

  /// No description provided for @statsAverages.
  ///
  /// In en, this message translates to:
  /// **'Monthly average'**
  String get statsAverages;

  /// No description provided for @statsBest.
  ///
  /// In en, this message translates to:
  /// **'Best month'**
  String get statsBest;

  /// No description provided for @statsWorst.
  ///
  /// In en, this message translates to:
  /// **'Weakest month'**
  String get statsWorst;

  /// No description provided for @statsApdsTitle.
  ///
  /// In en, this message translates to:
  /// **'APDs and realizations by month'**
  String get statsApdsTitle;

  /// No description provided for @statsApdsRealizations.
  ///
  /// In en, this message translates to:
  /// **'{apds} APD · {realizations} realized'**
  String statsApdsRealizations(int apds, int realizations);

  /// No description provided for @statsTopExpenses.
  ///
  /// In en, this message translates to:
  /// **'Where the money goes'**
  String get statsTopExpenses;

  /// No description provided for @statsTopIncome.
  ///
  /// In en, this message translates to:
  /// **'Where the money comes from'**
  String get statsTopIncome;

  /// No description provided for @statsCollection.
  ///
  /// In en, this message translates to:
  /// **'Exchange money collected'**
  String get statsCollection;

  /// No description provided for @statsCollected.
  ///
  /// In en, this message translates to:
  /// **'{collected} of {expected} · {rate}%'**
  String statsCollected(String collected, String expected, String rate);

  /// No description provided for @statsNothing.
  ///
  /// In en, this message translates to:
  /// **'Nothing in this period.'**
  String get statsNothing;

  /// No description provided for @statsNc.
  ///
  /// In en, this message translates to:
  /// **'DM {year}'**
  String statsNc(String year);

  /// No description provided for @statsChartSemantics.
  ///
  /// In en, this message translates to:
  /// **'Income and expenses by month: {months}'**
  String statsChartSemantics(String months);

  /// No description provided for @dashTodoNone.
  ///
  /// In en, this message translates to:
  /// **'Nothing to do. Add a reminder.'**
  String get dashTodoNone;

  /// No description provided for @dashTodoOpen.
  ///
  /// In en, this message translates to:
  /// **'{open} open · {overdue} late · {today} today'**
  String dashTodoOpen(int open, int overdue, int today);

  /// No description provided for @dashNcNothing.
  ///
  /// In en, this message translates to:
  /// **'Nothing left to pay'**
  String get dashNcNothing;

  /// No description provided for @dashNcLeft.
  ///
  /// In en, this message translates to:
  /// **'{amount} left to pay'**
  String dashNcLeft(String amount);

  /// No description provided for @dashStatsHint.
  ///
  /// In en, this message translates to:
  /// **'Trends, averages and where the money goes'**
  String get dashStatsHint;

  /// No description provided for @exportTitle.
  ///
  /// In en, this message translates to:
  /// **'Export data'**
  String get exportTitle;

  /// No description provided for @exportMenuHint.
  ///
  /// In en, this message translates to:
  /// **'An Excel file by email, for any period'**
  String get exportMenuHint;

  /// No description provided for @exportIntro.
  ///
  /// In en, this message translates to:
  /// **'Pick a period, what to include and any filters. Lucky7 builds an Excel file and opens your mail app with the file attached.'**
  String get exportIntro;

  /// No description provided for @exportPeriod.
  ///
  /// In en, this message translates to:
  /// **'Period'**
  String get exportPeriod;

  /// No description provided for @exportThisMonth.
  ///
  /// In en, this message translates to:
  /// **'This month'**
  String get exportThisMonth;

  /// No description provided for @exportLastMonth.
  ///
  /// In en, this message translates to:
  /// **'Last month'**
  String get exportLastMonth;

  /// No description provided for @exportThisYear.
  ///
  /// In en, this message translates to:
  /// **'This year'**
  String get exportThisYear;

  /// No description provided for @exportLastYear.
  ///
  /// In en, this message translates to:
  /// **'Last year'**
  String get exportLastYear;

  /// No description provided for @exportCustom.
  ///
  /// In en, this message translates to:
  /// **'Choose dates'**
  String get exportCustom;

  /// No description provided for @exportFrom.
  ///
  /// In en, this message translates to:
  /// **'From {date}'**
  String exportFrom(String date);

  /// No description provided for @exportTo.
  ///
  /// In en, this message translates to:
  /// **'To {date}'**
  String exportTo(String date);

  /// No description provided for @exportWhat.
  ///
  /// In en, this message translates to:
  /// **'What to include'**
  String get exportWhat;

  /// No description provided for @exportEverything.
  ///
  /// In en, this message translates to:
  /// **'Everything'**
  String get exportEverything;

  /// No description provided for @exportEverythingHelp.
  ///
  /// In en, this message translates to:
  /// **'Every section, one sheet each, with a summary first.'**
  String get exportEverythingHelp;

  /// No description provided for @exportSecSummary.
  ///
  /// In en, this message translates to:
  /// **'Summary'**
  String get exportSecSummary;

  /// No description provided for @exportSecTransactions.
  ///
  /// In en, this message translates to:
  /// **'Transactions'**
  String get exportSecTransactions;

  /// No description provided for @exportSecJournal.
  ///
  /// In en, this message translates to:
  /// **'Journal lines'**
  String get exportSecJournal;

  /// No description provided for @exportSecPnl.
  ///
  /// In en, this message translates to:
  /// **'P&L'**
  String get exportSecPnl;

  /// No description provided for @exportSecTreasury.
  ///
  /// In en, this message translates to:
  /// **'Treasury operations'**
  String get exportSecTreasury;

  /// No description provided for @exportSecPeople.
  ///
  /// In en, this message translates to:
  /// **'People and balances'**
  String get exportSecPeople;

  /// No description provided for @exportSecExchange.
  ///
  /// In en, this message translates to:
  /// **'Exchange and payments'**
  String get exportSecExchange;

  /// No description provided for @exportSecDm.
  ///
  /// In en, this message translates to:
  /// **'DM months and payments'**
  String get exportSecDm;

  /// No description provided for @exportSecTodos.
  ///
  /// In en, this message translates to:
  /// **'To-Do'**
  String get exportSecTodos;

  /// No description provided for @exportSecAccounts.
  ///
  /// In en, this message translates to:
  /// **'Chart of Accounts'**
  String get exportSecAccounts;

  /// No description provided for @exportFilters.
  ///
  /// In en, this message translates to:
  /// **'Filters'**
  String get exportFilters;

  /// No description provided for @exportFiltersOn.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Filters · 1 on} other{Filters · {count} on}}'**
  String exportFiltersOn(int count);

  /// No description provided for @exportType.
  ///
  /// In en, this message translates to:
  /// **'Type'**
  String get exportType;

  /// No description provided for @exportIncome.
  ///
  /// In en, this message translates to:
  /// **'Income'**
  String get exportIncome;

  /// No description provided for @exportExpense.
  ///
  /// In en, this message translates to:
  /// **'Expense'**
  String get exportExpense;

  /// No description provided for @exportStatus.
  ///
  /// In en, this message translates to:
  /// **'Status'**
  String get exportStatus;

  /// No description provided for @exportDone.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get exportDone;

  /// No description provided for @exportPending.
  ///
  /// In en, this message translates to:
  /// **'Pending'**
  String get exportPending;

  /// No description provided for @exportDraft.
  ///
  /// In en, this message translates to:
  /// **'Draft'**
  String get exportDraft;

  /// No description provided for @exportReversed.
  ///
  /// In en, this message translates to:
  /// **'Reversed'**
  String get exportReversed;

  /// No description provided for @exportPlace.
  ///
  /// In en, this message translates to:
  /// **'Bank or cash'**
  String get exportPlace;

  /// No description provided for @exportBank1.
  ///
  /// In en, this message translates to:
  /// **'UIB'**
  String get exportBank1;

  /// No description provided for @exportBank2.
  ///
  /// In en, this message translates to:
  /// **'Attijari'**
  String get exportBank2;

  /// No description provided for @exportPettyCash.
  ///
  /// In en, this message translates to:
  /// **'Petty Cash'**
  String get exportPettyCash;

  /// No description provided for @exportDirection.
  ///
  /// In en, this message translates to:
  /// **'Exchange'**
  String get exportDirection;

  /// No description provided for @exportAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get exportAll;

  /// No description provided for @exportAccount.
  ///
  /// In en, this message translates to:
  /// **'Account'**
  String get exportAccount;

  /// No description provided for @exportAllAccounts.
  ///
  /// In en, this message translates to:
  /// **'All accounts'**
  String get exportAllAccounts;

  /// No description provided for @exportPerson.
  ///
  /// In en, this message translates to:
  /// **'Person'**
  String get exportPerson;

  /// No description provided for @exportAllPeople.
  ///
  /// In en, this message translates to:
  /// **'Everyone'**
  String get exportAllPeople;

  /// No description provided for @exportSend.
  ///
  /// In en, this message translates to:
  /// **'Export and send by email'**
  String get exportSend;

  /// No description provided for @exportSendHelp.
  ///
  /// In en, this message translates to:
  /// **'Choose Gmail or any mail app, then the person to send it to.'**
  String get exportSendHelp;

  /// No description provided for @exportReady.
  ///
  /// In en, this message translates to:
  /// **'Excel file ready'**
  String get exportReady;

  /// No description provided for @exportMailSubject.
  ///
  /// In en, this message translates to:
  /// **'Lucky7 export, {from} to {to}'**
  String exportMailSubject(String from, String to);

  /// No description provided for @pnlCashTitle.
  ///
  /// In en, this message translates to:
  /// **'Bank and cash on {date}'**
  String pnlCashTitle(String date);

  /// No description provided for @pnlCashTotal.
  ///
  /// In en, this message translates to:
  /// **'Total'**
  String get pnlCashTotal;

  /// No description provided for @budgetTitle.
  ///
  /// In en, this message translates to:
  /// **'Budget'**
  String get budgetTitle;

  /// No description provided for @budgetImport.
  ///
  /// In en, this message translates to:
  /// **'Import a budget'**
  String get budgetImport;

  /// No description provided for @budgetEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No budget yet'**
  String get budgetEmptyTitle;

  /// No description provided for @budgetEmptyBody.
  ///
  /// In en, this message translates to:
  /// **'Import the semester budget from Excel or PDF. Lucky7 then compares it with what really comes in and goes out.'**
  String get budgetEmptyBody;

  /// No description provided for @budgetTerm.
  ///
  /// In en, this message translates to:
  /// **'Term {term}'**
  String budgetTerm(String term);

  /// No description provided for @budgetResultSoFar.
  ///
  /// In en, this message translates to:
  /// **'Result so far'**
  String get budgetResultSoFar;

  /// No description provided for @budgetPlannedSoFar.
  ///
  /// In en, this message translates to:
  /// **'The plan expected {amount} by now'**
  String budgetPlannedSoFar(String amount);

  /// No description provided for @budgetAheadOfPlan.
  ///
  /// In en, this message translates to:
  /// **'Ahead of plan'**
  String get budgetAheadOfPlan;

  /// No description provided for @budgetBehindPlan.
  ///
  /// In en, this message translates to:
  /// **'Behind plan'**
  String get budgetBehindPlan;

  /// No description provided for @budgetElapsed.
  ///
  /// In en, this message translates to:
  /// **'{percent}% of the semester done'**
  String budgetElapsed(int percent);

  /// No description provided for @budgetRevenue.
  ///
  /// In en, this message translates to:
  /// **'Revenue'**
  String get budgetRevenue;

  /// No description provided for @budgetCosts.
  ///
  /// In en, this message translates to:
  /// **'Costs'**
  String get budgetCosts;

  /// No description provided for @budgetOfPlanned.
  ///
  /// In en, this message translates to:
  /// **'of {amount} planned'**
  String budgetOfPlanned(String amount);

  /// No description provided for @budgetRevenueGood.
  ///
  /// In en, this message translates to:
  /// **'On track: the plan expected {amount} by now.'**
  String budgetRevenueGood(String amount);

  /// No description provided for @budgetRevenueBad.
  ///
  /// In en, this message translates to:
  /// **'Behind: the plan expected {amount} by now.'**
  String budgetRevenueBad(String amount);

  /// No description provided for @budgetCostsGood.
  ///
  /// In en, this message translates to:
  /// **'Good job: under the {amount} planned by now.'**
  String budgetCostsGood(String amount);

  /// No description provided for @budgetCostsBad.
  ///
  /// In en, this message translates to:
  /// **'Careful: above the {amount} planned by now.'**
  String budgetCostsBad(String amount);

  /// No description provided for @budgetAdvice.
  ///
  /// In en, this message translates to:
  /// **'Advice'**
  String get budgetAdvice;

  /// No description provided for @budgetShowAll.
  ///
  /// In en, this message translates to:
  /// **'Show all {count}'**
  String budgetShowAll(int count);

  /// No description provided for @budgetShowLess.
  ///
  /// In en, this message translates to:
  /// **'Show less'**
  String get budgetShowLess;

  /// No description provided for @budgetByMonth.
  ///
  /// In en, this message translates to:
  /// **'Month by month'**
  String get budgetByMonth;

  /// No description provided for @budgetPlanned.
  ///
  /// In en, this message translates to:
  /// **'Planned'**
  String get budgetPlanned;

  /// No description provided for @budgetActual.
  ///
  /// In en, this message translates to:
  /// **'Actual'**
  String get budgetActual;

  /// No description provided for @budgetChartSemantics.
  ///
  /// In en, this message translates to:
  /// **'Actual against planned by month: {details}'**
  String budgetChartSemantics(String details);

  /// No description provided for @budgetRevenueAccounts.
  ///
  /// In en, this message translates to:
  /// **'Revenue accounts'**
  String get budgetRevenueAccounts;

  /// No description provided for @budgetCostAccounts.
  ///
  /// In en, this message translates to:
  /// **'Cost accounts'**
  String get budgetCostAccounts;

  /// No description provided for @budgetActualOfPlanned.
  ///
  /// In en, this message translates to:
  /// **'{actual} of {planned}'**
  String budgetActualOfPlanned(String actual, String planned);

  /// No description provided for @budgetStatusNoPlan.
  ///
  /// In en, this message translates to:
  /// **'No plan'**
  String get budgetStatusNoPlan;

  /// No description provided for @budgetStatusOnTrack.
  ///
  /// In en, this message translates to:
  /// **'On track'**
  String get budgetStatusOnTrack;

  /// No description provided for @budgetStatusAhead.
  ///
  /// In en, this message translates to:
  /// **'Ahead'**
  String get budgetStatusAhead;

  /// No description provided for @budgetStatusReached.
  ///
  /// In en, this message translates to:
  /// **'Target reached'**
  String get budgetStatusReached;

  /// No description provided for @budgetStatusBehind.
  ///
  /// In en, this message translates to:
  /// **'Behind'**
  String get budgetStatusBehind;

  /// No description provided for @budgetStatusNear.
  ///
  /// In en, this message translates to:
  /// **'Close to the limit'**
  String get budgetStatusNear;

  /// No description provided for @budgetStatusFast.
  ///
  /// In en, this message translates to:
  /// **'Spending fast'**
  String get budgetStatusFast;

  /// No description provided for @budgetStatusOver.
  ///
  /// In en, this message translates to:
  /// **'Over budget'**
  String get budgetStatusOver;

  /// No description provided for @budgetStatusUnplanned.
  ///
  /// In en, this message translates to:
  /// **'No budget'**
  String get budgetStatusUnplanned;

  /// No description provided for @budgetEditTitle.
  ///
  /// In en, this message translates to:
  /// **'Planned for {month}'**
  String budgetEditTitle(String month);

  /// No description provided for @budgetEditReason.
  ///
  /// In en, this message translates to:
  /// **'Why is it changing?'**
  String get budgetEditReason;

  /// No description provided for @budgetEditSave.
  ///
  /// In en, this message translates to:
  /// **'Save the amount'**
  String get budgetEditSave;

  /// No description provided for @budgetEdited.
  ///
  /// In en, this message translates to:
  /// **'Budget updated'**
  String get budgetEdited;

  /// No description provided for @budgetHistory.
  ///
  /// In en, this message translates to:
  /// **'History'**
  String get budgetHistory;

  /// No description provided for @budgetHistoryNone.
  ///
  /// In en, this message translates to:
  /// **'No change yet.'**
  String get budgetHistoryNone;

  /// No description provided for @budgetHistoryImport.
  ///
  /// In en, this message translates to:
  /// **'Imported'**
  String get budgetHistoryImport;

  /// No description provided for @budgetImportIntro.
  ///
  /// In en, this message translates to:
  /// **'Use the AIESEC budget template: one row per account, one column per month, in Excel (.xlsx) or a PDF of the same table. Empty cells count as 0.'**
  String get budgetImportIntro;

  /// No description provided for @budgetImportTerm.
  ///
  /// In en, this message translates to:
  /// **'Which term?'**
  String get budgetImportTerm;

  /// No description provided for @budgetPickFile.
  ///
  /// In en, this message translates to:
  /// **'Choose the budget file'**
  String get budgetPickFile;

  /// No description provided for @budgetPickAnother.
  ///
  /// In en, this message translates to:
  /// **'Choose another file'**
  String get budgetPickAnother;

  /// No description provided for @budgetUnmatched.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 row was not recognised} other{{count} rows were not recognised}}'**
  String budgetUnmatched(int count);

  /// No description provided for @budgetReplaces.
  ///
  /// In en, this message translates to:
  /// **'This replaces the budget of {semester}'**
  String budgetReplaces(String semester);

  /// No description provided for @budgetReplacesBody.
  ///
  /// In en, this message translates to:
  /// **'The old amounts stay in the history.'**
  String get budgetReplacesBody;

  /// No description provided for @budgetPreviewMonth.
  ///
  /// In en, this message translates to:
  /// **'Revenue {revenue} · Costs {costs}'**
  String budgetPreviewMonth(String revenue, String costs);

  /// No description provided for @budgetPreviewLines.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 account} other{{count} accounts}}'**
  String budgetPreviewLines(int count);

  /// No description provided for @budgetPreviewMonths.
  ///
  /// In en, this message translates to:
  /// **'{from} to {to}'**
  String budgetPreviewMonths(String from, String to);

  /// No description provided for @budgetPreviewMatched.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 account read} other{{count} accounts read}}'**
  String budgetPreviewMatched(int count);

  /// No description provided for @budgetSave.
  ///
  /// In en, this message translates to:
  /// **'Save the budget'**
  String get budgetSave;

  /// No description provided for @budgetSaved.
  ///
  /// In en, this message translates to:
  /// **'Budget saved'**
  String get budgetSaved;

  /// No description provided for @dashBudgetNone.
  ///
  /// In en, this message translates to:
  /// **'Import the semester budget'**
  String get dashBudgetNone;

  /// No description provided for @dashBudgetLine.
  ///
  /// In en, this message translates to:
  /// **'Revenue {revenue} of {revenuePlanned} · Costs {costs} of {costsPlanned}'**
  String dashBudgetLine(
    String revenue,
    String revenuePlanned,
    String costs,
    String costsPlanned,
  );

  /// No description provided for @pnlPeriodTerm.
  ///
  /// In en, this message translates to:
  /// **'Term'**
  String get pnlPeriodTerm;

  /// No description provided for @exportThisTerm.
  ///
  /// In en, this message translates to:
  /// **'This term'**
  String get exportThisTerm;

  /// No description provided for @budgetSemesterTitle.
  ///
  /// In en, this message translates to:
  /// **'Semester budget'**
  String get budgetSemesterTitle;

  /// No description provided for @budgetMenuHint.
  ///
  /// In en, this message translates to:
  /// **'Planned against real, with advice'**
  String get budgetMenuHint;

  /// No description provided for @errAndMore.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{…and 1 more problem} other{…and {count} more problems}}'**
  String errAndMore(int count);

  /// No description provided for @budgetSemesterN.
  ///
  /// In en, this message translates to:
  /// **'Semester {number}'**
  String budgetSemesterN(int number);

  /// No description provided for @budgetNoneFor.
  ///
  /// In en, this message translates to:
  /// **'No budget for {semester}, term {term}'**
  String budgetNoneFor(String semester, String term);

  /// No description provided for @budgetTermPrevious.
  ///
  /// In en, this message translates to:
  /// **'Previous term'**
  String get budgetTermPrevious;

  /// No description provided for @budgetTermNext.
  ///
  /// In en, this message translates to:
  /// **'Next term'**
  String get budgetTermNext;

  /// No description provided for @budgetTermDates.
  ///
  /// In en, this message translates to:
  /// **'1 Feb {from} to 31 Jan {to}'**
  String budgetTermDates(int from, int to);

  /// No description provided for @budgetStepWhich.
  ///
  /// In en, this message translates to:
  /// **'Which term and semester?'**
  String get budgetStepWhich;

  /// No description provided for @budgetStepFile.
  ///
  /// In en, this message translates to:
  /// **'Choose the file (Excel or PDF)'**
  String get budgetStepFile;

  /// No description provided for @budgetStepCheck.
  ///
  /// In en, this message translates to:
  /// **'Check what was read, then save'**
  String get budgetStepCheck;

  /// No description provided for @budgetReading.
  ///
  /// In en, this message translates to:
  /// **'Reading the file…'**
  String get budgetReading;

  /// No description provided for @budgetReadFailed.
  ///
  /// In en, this message translates to:
  /// **'This file could not be read'**
  String get budgetReadFailed;

  /// No description provided for @budgetSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'The budget was not saved'**
  String get budgetSaveFailed;

  /// No description provided for @budgetSaveFor.
  ///
  /// In en, this message translates to:
  /// **'Save as {semester}'**
  String budgetSaveFor(String semester);

  /// No description provided for @budgetOpenPnl.
  ///
  /// In en, this message translates to:
  /// **'Open the P&L for this semester'**
  String get budgetOpenPnl;

  /// No description provided for @budgetSeeInPnl.
  ///
  /// In en, this message translates to:
  /// **'See the records in the P&L'**
  String get budgetSeeInPnl;

  /// No description provided for @budgetWholeSemester.
  ///
  /// In en, this message translates to:
  /// **'Whole semester'**
  String get budgetWholeSemester;

  /// No description provided for @budgetResultIn.
  ///
  /// In en, this message translates to:
  /// **'Result in {month}'**
  String budgetResultIn(String month);

  /// No description provided for @budgetMonthElapsed.
  ///
  /// In en, this message translates to:
  /// **'{percent}% of the month done'**
  String budgetMonthElapsed(int percent);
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
