import 'package:dio/dio.dart';

import '../../../core/api/api_client.dart';
import '../domain/user.dart';
import 'token_store.dart';

class LoginResult {
  const LoginResult(this.tokens, this.user);
  final Tokens tokens;
  final User user;
}

/// The backend's /auth endpoints.
class AuthApi {
  AuthApi(this._dio);
  final Dio _dio;

  Future<LoginResult> login(String email, String password) =>
      guardApi(() async {
        final res = await _dio.post<Map<String, dynamic>>(
          '/auth/login',
          data: {'email': email.trim(), 'password': password},
        );
        final d = res.data!;
        return LoginResult(
          Tokens(
            accessToken: d['accessToken'] as String,
            refreshToken: d['refreshToken'] as String,
          ),
          User.fromJson(d['user'] as Map<String, dynamic>),
        );
      });

  Future<User> me() => guardApi(() async {
    final res = await _dio.get<Map<String, dynamic>>('/auth/me');
    return User.fromJson(res.data!);
  });

  Future<void> logout(String refreshToken) => guardApi(() async {
    await _dio.post<void>('/auth/logout', data: {'refreshToken': refreshToken});
  });
}
