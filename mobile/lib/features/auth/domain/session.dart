import 'user.dart';

/// Where the app is with authentication. The router redirects based on this.
sealed class SessionState {
  const SessionState();
}

/// Startup: we haven't checked the stored token yet (splash screen).
class SessionUnknown extends SessionState {
  const SessionUnknown();
}

class SignedOut extends SessionState {
  const SignedOut({this.expired = false});

  /// True when we were logged out because the session could not be renewed.
  final bool expired;
}

class SignedIn extends SessionState {
  const SignedIn(this.user);
  final User user;
}
