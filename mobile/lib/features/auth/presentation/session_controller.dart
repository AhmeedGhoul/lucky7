import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/app_exception.dart';
import '../../../core/api/providers.dart';
import '../data/auth_api.dart';
import '../domain/session.dart';
import '../domain/user.dart';

final authApiProvider = Provider<AuthApi>(
  (ref) => AuthApi(ref.watch(dioProvider)),
);

final sessionProvider = NotifierProvider<SessionController, SessionState>(
  SessionController.new,
);

/// The logged-in user, or null. Use anywhere: `ref.watch(currentUserProvider)`.
final currentUserProvider = Provider<User?>((ref) {
  final s = ref.watch(sessionProvider);
  return s is SignedIn ? s.user : null;
});

/// V15: false for a Viewer. Every button that changes data checks it (the backend refuses too).
final canEditProvider = Provider<bool>(
  (ref) => ref.watch(currentUserProvider)?.canEdit ?? false,
);

final isVpProvider = Provider<bool>(
  (ref) => ref.watch(currentUserProvider)?.isVp ?? false,
);

class SessionController extends Notifier<SessionState> {
  @override
  SessionState build() => const SessionUnknown();

  /// Splash: restores the session from the stored token (refreshing it if needed).
  Future<void> restore() async {
    final store = ref.read(tokenStoreProvider);
    final tokens = await store.read();
    if (tokens == null) {
      state = const SignedOut();
      return;
    }
    try {
      state = SignedIn(await ref.read(authApiProvider).me());
    } on AppException catch (e) {
      // Offline etc.: keep the tokens, but we can't prove the session; ask to log in
      // only if the server said no. For network errors we still go to login (no offline mode yet).
      if (e.kind == AppErrorKind.unauthorized) await store.clear();
      state = const SignedOut();
    }
  }

  /// Throws [AppException] on failure (the login screen shows it).
  Future<void> login(String email, String password) async {
    final result = await ref.read(authApiProvider).login(email, password);
    await ref.read(tokenStoreProvider).write(result.tokens);
    state = SignedIn(result.user);
  }

  /// Always ends signed out, even if the server can't be reached.
  Future<void> logout() async {
    final store = ref.read(tokenStoreProvider);
    final tokens = store.cached ?? await store.read();
    try {
      if (tokens != null) {
        await ref.read(authApiProvider).logout(tokens.refreshToken);
      }
    } on AppException {
      // Ignore: the refresh token expires on its own; local sign-out must always work.
    } finally {
      await store.clear();
      state = const SignedOut();
    }
  }

  /// Called by the API client when the refresh token is rejected.
  void sessionExpired() {
    if (state is SignedIn) state = const SignedOut(expired: true);
  }
}
