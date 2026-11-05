import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart';
import '../../../core/api/page.dart';
import '../../../core/api/providers.dart';
import '../domain/person.dart';

/// Everything the People tab calls on the backend (`backend/src/people`). Tests use a fake.
/// There is no call that writes a balance: the backend has no such endpoint.
class PeopleApi {
  PeopleApi(this._dio);
  final Dio _dio;

  Future<PageResult<Person>> list({
    required PersonType type,
    String q = '',
    Object? page,
  }) => guardApi(() async {
    final res = await _dio.get<Map<String, dynamic>>(
      '/people',
      queryParameters: {
        'type': type.apiValue,
        if (q.trim().isNotEmpty) 'q': q.trim(),
        'page': page ?? 1,
        'pageSize': 30,
      },
    );
    return PageResult.fromJson(res.data!, Person.fromJson);
  });

  Future<Person> get(String id) => guardApi(() async {
    final res = await _dio.get<Map<String, dynamic>>('/people/$id');
    return Person.fromJson(res.data!);
  });

  Future<PersonStatement> statement(String id) => guardApi(() async {
    final res = await _dio.get<Map<String, dynamic>>('/people/$id/statement');
    return PersonStatement.fromJson(res.data!);
  });

  Future<Person> create(PersonInput input) => guardApi(() async {
    final res = await _dio.post<Map<String, dynamic>>(
      '/people',
      data: input.toJson(),
    );
    return Person.fromJson(res.data!);
  });

  Future<Person> update(String id, PersonInput input) => guardApi(() async {
    final res = await _dio.patch<Map<String, dynamic>>(
      '/people/$id',
      data: input.toJson(),
    );
    return Person.fromJson(res.data!);
  });
}

final peopleApiProvider = Provider<PeopleApi>(
  (ref) => PeopleApi(ref.read(dioProvider)),
);
