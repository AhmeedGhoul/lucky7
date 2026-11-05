import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/auth/data/token_store.dart';
import '../../features/auth/presentation/session_controller.dart';
import '../config/env.dart';
import 'api_client.dart';

final apiBaseUrlProvider = Provider<Uri>((ref) => Env.requireApiBaseUrl());

final tokenStoreProvider = Provider<TokenStore>((ref) => SecureTokenStore());

final dioProvider = Provider<Dio>((ref) {
  return createApiClient(
    baseUrl: ref.watch(apiBaseUrlProvider),
    tokens: ref.watch(tokenStoreProvider),
    onSessionExpired: () => ref.read(sessionProvider.notifier).sessionExpired(),
  );
});
