import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:local_auth/local_auth.dart';

/// V26 quick unlock: Face ID / Touch ID / fingerprint, with the phone passcode as
/// fallback. It only unlocks a session that is already stored on this phone (the
/// refresh token); it never replaces the server login and never sees the password.
abstract class DeviceLock {
  /// True when the phone can check its owner (biometrics or at least a passcode).
  Future<bool> isAvailable();

  /// Shows the system prompt. False when cancelled, failed or not possible.
  Future<bool> authenticate(String reason);

  /// Whether the user turned quick unlock on for this phone.
  Future<bool> isEnabled();
  Future<void> setEnabled(bool enabled);

  /// The "turn on quick unlock?" question after a password login is asked once.
  Future<bool> wasOffered();
  Future<void> markOffered();
}

final deviceLockProvider = Provider<DeviceLock>((ref) => LocalDeviceLock());

class LocalDeviceLock implements DeviceLock {
  LocalDeviceLock([LocalAuthentication? auth, FlutterSecureStorage? storage])
    : _auth = auth ?? LocalAuthentication(),
      _storage = storage ?? const FlutterSecureStorage();

  static const _enabledKey = 'finbardo.quickUnlock';
  static const _offeredKey = 'finbardo.quickUnlockOffered';
  final LocalAuthentication _auth;
  final FlutterSecureStorage _storage;

  @override
  Future<bool> isAvailable() async {
    try {
      return await _auth.isDeviceSupported();
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  @override
  Future<bool> authenticate(String reason) async {
    try {
      return await _auth.authenticate(
        localizedReason: reason,
        // Face ID / fingerprint first, the phone passcode when they fail or are off.
        biometricOnly: false,
        persistAcrossBackgrounding: true,
      );
    } on LocalAuthException {
      return false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  @override
  Future<bool> isEnabled() => _readFlag(_enabledKey, 'on');

  /// A storage failure counts as "off": start-up must never get stuck here.
  Future<bool> _readFlag(String key, String value) async {
    try {
      return await _storage.read(key: key) == value;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  @override
  Future<void> setEnabled(bool enabled) => enabled
      ? _storage.write(key: _enabledKey, value: 'on')
      : _storage.delete(key: _enabledKey);

  @override
  Future<bool> wasOffered() => _readFlag(_offeredKey, 'yes');

  @override
  Future<void> markOffered() => _storage.write(key: _offeredKey, value: 'yes');
}

/// For tests and the responsive matrix: no platform channel.
class MemoryDeviceLock implements DeviceLock {
  MemoryDeviceLock({
    this.available = true,
    this.enabled = false,
    this.offered = false,
    this.succeeds = true,
  });

  bool available;
  bool enabled;
  bool offered;
  bool succeeds;
  int prompts = 0;

  @override
  Future<bool> isAvailable() async => available;
  @override
  Future<bool> authenticate(String reason) async {
    prompts++;
    return available && succeeds;
  }

  @override
  Future<bool> isEnabled() async => enabled;
  @override
  Future<void> setEnabled(bool value) async => enabled = value;
  @override
  Future<bool> wasOffered() async => offered;
  @override
  Future<void> markOffered() async => offered = true;
}
