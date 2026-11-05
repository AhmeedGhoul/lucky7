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
  String get tabDashboard => 'Dashboard';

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
  String get statusVoided => 'Voided';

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
}
