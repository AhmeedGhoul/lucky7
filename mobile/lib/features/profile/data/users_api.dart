import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart';
import '../../../core/api/providers.dart';
import '../../auth/domain/user.dart';

/// An app account as VP Finance manages it (GET /users). Never contains a password.
class AccountUser {
  const AccountUser({
    required this.id,
    required this.email,
    required this.fullName,
    required this.role,
    required this.isActive,
  });

  factory AccountUser.fromJson(Map<String, dynamic> j) => AccountUser(
    id: j['id'] as String,
    email: j['email'] as String,
    fullName: j['fullName'] as String,
    role: Role.fromApi(j['role'] as String),
    isActive: j['isActive'] as bool? ?? true,
  );

  final String id;
  final String email;
  final String fullName;
  final Role role;
  final bool isActive;
}

/// User management (`backend/src/users`), VP Finance only: the backend refuses everyone else.
class UsersApi {
  UsersApi(this._dio);
  final Dio _dio;

  Future<List<AccountUser>> list() => guardApi(() async {
    final res = await _dio.get<List<dynamic>>('/users');
    return [
      for (final u in res.data!)
        AccountUser.fromJson(u as Map<String, dynamic>),
    ];
  });

  /// [password]: the first password (at least 12 characters); the person changes nothing else.
  Future<AccountUser> create({
    required String email,
    required String fullName,
    required Role role,
    required String password,
  }) => guardApi(() async {
    final res = await _dio.post<Map<String, dynamic>>(
      '/users',
      data: {
        'email': email.trim(),
        'fullName': fullName.trim(),
        'role': role.apiValue,
        'password': password,
      },
    );
    return AccountUser.fromJson(res.data!);
  });

  Future<AccountUser> update(
    String id, {
    String? fullName,
    Role? role,
    bool? isActive,
  }) => guardApi(() async {
    final res = await _dio.patch<Map<String, dynamic>>(
      '/users/$id',
      data: {
        'fullName': ?fullName?.trim(),
        'role': ?role?.apiValue,
        'isActive': ?isActive,
      },
    );
    return AccountUser.fromJson(res.data!);
  });
}

final usersApiProvider = Provider<UsersApi>(
  (ref) => UsersApi(ref.watch(dioProvider)),
);

final usersListProvider = FutureProvider.autoDispose<List<AccountUser>>(
  (ref) => ref.watch(usersApiProvider).list(),
);
