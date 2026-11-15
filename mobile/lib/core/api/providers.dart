import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/auth/data/token_store.dart';
import '../../features/auth/presentation/session_controller.dart';
import '../config/server_address.dart';
import '../offline/network_health.dart';
import '../offline/offline_providers.dart';
import 'api_client.dart';

/// Where the API lives: the address chosen on the login screen (debug builds only),
/// else `--dart-define=API_BASE_URL` (checked at startup in release builds).
/// Throws when neither is set (debug only): the login screen asks for an address first.
final apiBaseUrlProvider = Provider<Uri>(
  (ref) =>
      ref.watch(serverAddressProvider).effective ??
      (throw StateError(
        'No server address: set one on the login screen, or run with '
        '--dart-define=API_BASE_URL=http://<your-computer-ip>:3000',
      )),
);

final tokenStoreProvider = Provider<TokenStore>((ref) => SecureTokenStore());

final dioProvider = Provider<Dio>((ref) {
  return createApiClient(
    baseUrl: ref.watch(apiBaseUrlProvider),
    tokens: ref.watch(tokenStoreProvider),
    onSessionExpired: () => ref.read(sessionProvider.notifier).sessionExpired(),
    cache: ref.watch(responseCacheProvider),
    health: ref.read(networkHealthProvider.notifier),
  );
});
