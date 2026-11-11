import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'env.dart';

/// DEBUG BUILDS ONLY: the backend address can be changed on the login screen, so one
/// test APK works against any computer on the same Wi-Fi. Release builds always use
/// the `--dart-define=API_BASE_URL` value and ignore anything saved here.

/// Parses what the user typed: `192.168.1.20:3000` becomes `http://192.168.1.20:3000`.
/// Returns null when it is not a usable http(s) address.
Uri? parseServerAddress(String input) {
  var text = input.trim();
  if (text.isEmpty || RegExp(r'\s').hasMatch(text)) return null;
  if (!text.contains('://')) text = 'http://$text';
  final uri = Uri.tryParse(text);
  if (uri == null || uri.host.isEmpty) return null;
  if (uri.scheme != 'http' && uri.scheme != 'https') return null;
  if (uri.hasQuery || uri.hasFragment || uri.userInfo.isNotEmpty) return null;
  final path = uri.path.replaceAll(RegExp(r'/+$'), '');
  return uri.replace(path: path);
}

/// Where the chosen address is kept on the phone.
abstract class ServerAddressStore {
  Future<String?> read();
  Future<void> write(String value);
  Future<void> clear();
}

class SecureServerAddressStore implements ServerAddressStore {
  SecureServerAddressStore([FlutterSecureStorage? storage])
    : _storage = storage ?? const FlutterSecureStorage();

  static const _key = 'finbardo.debugServerAddress';
  final FlutterSecureStorage _storage;

  @override
  Future<String?> read() => _storage.read(key: _key);

  @override
  Future<void> write(String value) => _storage.write(key: _key, value: value);

  @override
  Future<void> clear() => _storage.delete(key: _key);
}

/// For tests.
class MemoryServerAddressStore implements ServerAddressStore {
  MemoryServerAddressStore([this.value]);
  String? value;

  @override
  Future<String?> read() async => value;

  @override
  Future<void> write(String value) async => this.value = value;

  @override
  Future<void> clear() async => value = null;
}

/// Reads the saved address once at startup (debug builds only; null in release).
Future<Uri?> loadSavedServerAddress(ServerAddressStore store) async {
  if (!kDebugMode) return null;
  try {
    final raw = await store.read();
    return raw == null ? null : parseServerAddress(raw);
  } catch (_) {
    return null; // unreadable storage: fall back to the build default
  }
}

class ServerAddress {
  const ServerAddress({this.saved, this.fallback});

  /// Chosen on this phone (debug builds only).
  final Uri? saved;

  /// From `--dart-define=API_BASE_URL`, if any.
  final Uri? fallback;

  Uri? get effective => saved ?? fallback;
  bool get isCustom => saved != null;
}

final serverAddressStoreProvider = Provider<ServerAddressStore>(
  (ref) => SecureServerAddressStore(),
);

/// Overridden in `main()` with the value read before `runApp`.
final savedServerAddressProvider = Provider<Uri?>((ref) => null);

/// The `--dart-define` default. Overridable in tests.
final defaultServerAddressProvider = Provider<Uri?>(
  (ref) => Env.defaultApiBaseUrl(),
);

class ServerAddressController extends Notifier<ServerAddress> {
  @override
  ServerAddress build() => ServerAddress(
    saved: kDebugMode ? ref.watch(savedServerAddressProvider) : null,
    fallback: ref.watch(defaultServerAddressProvider),
  );

  Future<void> save(Uri address) async {
    if (!kDebugMode) return;
    await ref.read(serverAddressStoreProvider).write(address.toString());
    state = ServerAddress(saved: address, fallback: state.fallback);
  }

  Future<void> reset() async {
    await ref.read(serverAddressStoreProvider).clear();
    state = ServerAddress(fallback: state.fallback);
  }
}

final serverAddressProvider =
    NotifierProvider<ServerAddressController, ServerAddress>(
      ServerAddressController.new,
    );

/// Calls `GET /health` on [base]; true when the API and its database answer "ok".
typedef ServerCheck = Future<bool> Function(Uri base);

final serverCheckProvider = Provider<ServerCheck>((ref) => _checkHealth);

Future<bool> _checkHealth(Uri base) async {
  final dio = Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 5),
      receiveTimeout: const Duration(seconds: 5),
    ),
  );
  try {
    final res = await dio.getUri<Object?>(
      base.replace(path: '${base.path}/health'),
    );
    final data = res.data;
    return res.statusCode == 200 && data is Map && data['status'] == 'ok';
  } catch (_) {
    return false;
  } finally {
    dio.close();
  }
}
