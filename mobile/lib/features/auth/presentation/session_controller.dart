import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/app_exception.dart';
import '../../../core/api/providers.dart';
import '../data/auth_api.dart';
import '../data/device_lock.dart';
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
  /// V26: with quick unlock on, the session waits behind [Locked] until [unlock].
  Future<void> restore() async {
    final tokens = await ref.read(tokenStoreProvider).read();
    if (tokens == null) {
      state = const SignedOut();
      return;
    }
    if (await ref.read(deviceLockProvider).isEnabled()) {
      state = const Locked();
      return;
    }
    await _resume();
  }

  /// V26: Face ID / fingerprint / passcode, then the stored session is used.
  /// Returns false (and stays [Locked]) when the check fails or is cancelled.
  Future<bool> unlock(String reason) async {
    if (state is! Locked) return false;
    if (!await ref.read(deviceLockProvider).authenticate(reason)) return false;
    await _resume();
    return true;
  }

  Future<void> _resume() async {
    final store = ref.read(tokenStoreProvider);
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
  /// [beforeEnter] runs after the tokens are saved and before the app opens
  /// (the login screen uses it to offer quick unlock while it is still on screen).
  Future<void> login(
    String email,
    String password, {
    Future<void> Function()? beforeEnter,
  }) async {
    final result = await ref.read(authApiProvider).login(email, password);
    await ref.read(tokenStoreProvider).write(result.tokens);
    if (beforeEnter != null) await beforeEnter();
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
