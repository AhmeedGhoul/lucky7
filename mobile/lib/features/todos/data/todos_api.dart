import 'package:decimal/decimal.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart';
import '../../../core/api/providers.dart';
import '../../../core/money/money.dart';
import '../../transactions/domain/dates.dart';

enum TodoStatus {
  todo('TODO'),
  inProgress('IN_PROGRESS'),
  done('DONE');

  const TodoStatus(this.apiValue);
  final String apiValue;
  static TodoStatus fromApi(Object? v) =>
      values.firstWhere((s) => s.apiValue == v, orElse: () => todo);
}

enum TodoPriority {
  low('LOW'),
  medium('MEDIUM'),
  high('HIGH');

  const TodoPriority(this.apiValue);
  final String apiValue;
  static TodoPriority fromApi(Object? v) =>
      values.firstWhere((p) => p.apiValue == v, orElse: () => medium);
}

class NamedRef {
  const NamedRef(this.id, this.name);
  final String id;
  final String name;

  static NamedRef? fromJson(Object? j, String nameKey) =>
      j is Map<String, dynamic>
      ? NamedRef(j['id'] as String, j[nameKey] as String? ?? '—')
      : null;
}

/// Spec §12: a reminder. It never posts; the amount and account are hints only.
class TodoItem {
  const TodoItem({
    required this.id,
    required this.title,
    required this.status,
    required this.priority,
    required this.responsible,
    this.description,
    this.dueDate,
    this.expectedAmount,
    this.suggestedAccount,
    this.person,
    this.overdue = false,
    this.dueToday = false,
  });

  factory TodoItem.fromJson(Map<String, dynamic> j) => TodoItem(
    id: j['id'] as String,
    title: j['title'] as String,
    description: j['description'] as String?,
    dueDate: j['dueDate'] == null ? null : parseApiDate(j['dueDate'] as String),
    priority: TodoPriority.fromApi(j['priority']),
    status: TodoStatus.fromApi(j['status']),
    responsible: NamedRef.fromJson(j['responsibleUser'], 'fullName')!,
    expectedAmount: j['expectedAmount'] == null
        ? null
        : Money.parse(j['expectedAmount']),
    suggestedAccount: NamedRef.fromJson(j['suggestedAccount'], 'name'),
    person: NamedRef.fromJson(j['person'], 'fullName'),
    overdue: j['overdue'] as bool? ?? false,
    dueToday: j['dueToday'] as bool? ?? false,
  );

  final String id;
  final String title;
  final String? description;
  final DateTime? dueDate;
  final TodoPriority priority;
  final TodoStatus status;
  final NamedRef responsible;
  final Decimal? expectedAmount;
  final NamedRef? suggestedAccount;
  final NamedRef? person;
  final bool overdue;
  final bool dueToday;

  bool get isDone => status == TodoStatus.done;
}

/// What the form sends. Null fields are cleared on update.
class TodoInput {
  const TodoInput({
    required this.title,
    this.description,
    this.dueDate,
    this.priority = TodoPriority.medium,
    this.status,
    this.responsibleUserId,
    this.expectedAmount,
    this.suggestedAccountId,
    this.personId,
  });

  final String title;
  final String? description;
  final DateTime? dueDate;
  final TodoPriority priority;
  final TodoStatus? status;
  final String? responsibleUserId;
  final Decimal? expectedAmount;
  final String? suggestedAccountId;
  final String? personId;

  Map<String, dynamic> toCreate() => {
    'title': title.trim(),
    if (description != null && description!.trim().isNotEmpty)
      'description': description!.trim(),
    if (dueDate != null) 'dueDate': toApiDate(dueDate!),
    'priority': priority.apiValue,
    'responsibleUserId': ?responsibleUserId,
    if (expectedAmount != null) 'expectedAmount': Money.toApi(expectedAmount!),
    'suggestedAccountId': ?suggestedAccountId,
    'personId': ?personId,
  };

  Map<String, dynamic> toUpdate() => {
    'title': title.trim(),
    'description': description == null || description!.trim().isEmpty
        ? null
        : description!.trim(),
    'dueDate': dueDate == null ? null : toApiDate(dueDate!),
    'priority': priority.apiValue,
    'status': ?status?.apiValue,
    'responsibleUserId': ?responsibleUserId,
    'expectedAmount': expectedAmount == null
        ? null
        : Money.toApi(expectedAmount!),
    'suggestedAccountId': suggestedAccountId,
    'personId': personId,
  };
}

/// `backend/src/todos`.
class TodosApi {
  TodosApi(this._dio);
  final Dio _dio;

  Future<List<TodoItem>> list({bool mine = false}) => guardApi(() async {
    final res = await _dio.get<Map<String, dynamic>>(
      '/todos',
      queryParameters: {if (mine) 'mine': 'true'},
    );
    return [
      for (final t in res.data!['items'] as List<dynamic>)
        TodoItem.fromJson(t as Map<String, dynamic>),
    ];
  });

  Future<TodoItem> create(TodoInput input) => guardApi(() async {
    final res = await _dio.post<Map<String, dynamic>>(
      '/todos',
      data: input.toCreate(),
    );
    return TodoItem.fromJson(res.data!);
  });

  Future<TodoItem> update(String id, Map<String, dynamic> body) =>
      guardApi(() async {
        final res = await _dio.patch<Map<String, dynamic>>(
          '/todos/$id',
          data: body,
        );
        return TodoItem.fromJson(res.data!);
      });

  Future<TodoItem> setStatus(String id, TodoStatus status) =>
      update(id, {'status': status.apiValue});

  Future<void> delete(String id) =>
      guardApi(() => _dio.delete<dynamic>('/todos/$id'));
}

final todosApiProvider = Provider<TodosApi>(
  (ref) => TodosApi(ref.watch(dioProvider)),
);

/// Everyone's items (false) or only mine (true).
final todosProvider = FutureProvider.autoDispose.family<List<TodoItem>, bool>(
  (ref, mine) => ref.watch(todosApiProvider).list(mine: mine),
);
