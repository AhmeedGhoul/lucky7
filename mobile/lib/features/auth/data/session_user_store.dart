import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../domain/user.dart';

/// V30: who is signed in on this phone (name, email, role; never the password), kept next to
/// the tokens in the Keychain / Android Keystore. With it the app opens at once after Face ID /
/// passcode, without asking the server first; the server is asked in the background.
abstract class SessionUserStore {
  Future<User?> read();
  Future<void> write(User user);
  Future<void> clear();
}

class SecureSessionUserStore implements SessionUserStore {
  SecureSessionUserStore([FlutterSecureStorage? storage])
    : _storage = storage ?? const FlutterSecureStorage();

  static const _key = 'finbardo.sessionUser';
  final FlutterSecureStorage _storage;

  @override
  Future<User?> read() async {
    try {
      final raw = await _storage.read(key: _key);
      return raw == null
          ? null
          : User.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return null; // unreadable or unknown: ask the server as before
    }
  }

  @override
  Future<void> write(User user) async {
    try {
      await _storage.write(key: _key, value: jsonEncode(user.toJson()));
    } catch (_) {}
  }

  @override
  Future<void> clear() async {
    try {
      await _storage.delete(key: _key);
    } catch (_) {}
  }
}

class MemorySessionUserStore implements SessionUserStore {
  MemorySessionUserStore([this.user]);
  User? user;

  @override
  Future<User?> read() async => user;
  @override
  Future<void> write(User user) async => this.user = user;
  @override
  Future<void> clear() async => user = null;
}

final sessionUserStoreProvider = Provider<SessionUserStore>(
  (ref) => SecureSessionUserStore(),
);
