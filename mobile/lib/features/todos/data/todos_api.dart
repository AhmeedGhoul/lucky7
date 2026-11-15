import 'package:decimal/decimal.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart';
import '../../../core/api/providers.dart';
import '../../../core/money/money.dart';
import '../../../core/offline/outbox.dart';
import '../../../core/offline/outbox_controller.dart';
import '../../auth/presentation/session_controller.dart';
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
    this.updatedAt,
    this.syncState,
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
    updatedAt: j['updatedAt'] as String?,
  );

  /// The same JSON shape as the API (V29: what the phone shows until the server answers).
  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'description': description,
    'dueDate': dueDate == null ? null : toApiDate(dueDate!),
    'priority': priority.apiValue,
    'status': status.apiValue,
    'responsibleUser': {'id': responsible.id, 'fullName': responsible.name},
    'expectedAmount': expectedAmount == null
        ? null
        : Money.toApi(expectedAmount!),
    'suggestedAccount': suggestedAccount == null
        ? null
        : {'id': suggestedAccount!.id, 'name': suggestedAccount!.name},
    'person': person == null
        ? null
        : {'id': person!.id, 'fullName': person!.name},
    'overdue': overdue,
    'dueToday': dueToday,
    'updatedAt': updatedAt,
  };

  TodoItem withSync(OutboxState? s) => TodoItem.fromJson(toJson())._sync(s);

  TodoItem _sync(OutboxState? s) => TodoItem(
    id: id,
    title: title,
    description: description,
    dueDate: dueDate,
    priority: priority,
    status: status,
    responsible: responsible,
    expectedAmount: expectedAmount,
    suggestedAccount: suggestedAccount,
    person: person,
    overdue: overdue,
    dueToday: dueToday,
    updatedAt: updatedAt,
    syncState: s,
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

  /// The server's version (sent back as `If-Match` when editing, V29). Null until the server
  /// has the item.
  final String? updatedAt;

  /// V29: not yet accepted by the server (null = as on the server).
  final OutboxState? syncState;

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

/// The server's list: everyone's items (false) or only mine (true).
final todosServerProvider = FutureProvider.autoDispose
    .family<List<TodoItem>, bool>(
      (ref, mine) => ref.watch(todosApiProvider).list(mine: mine),
    );

/// What the screens show: the server's list with this phone's waiting changes on top (V29).
final todosProvider = FutureProvider.autoDispose.family<List<TodoItem>, bool>((
  ref,
  mine,
) async {
  final base = await ref.watch(todosServerProvider(mine).future);
  final outbox = ref.watch(outboxProvider);
  final me = ref.watch(currentUserProvider)?.id;
  return overlayOutbox<TodoItem>(
        base,
        outbox,
        entity: todoEntity,
        idOf: (t) => t.id,
        fromPreview: (j, s) => TodoItem.fromJson(j).withSync(s),
        mark: (t, s) => t.withSync(s),
        // "Mine": the server filters its own list; a waiting item counts when it is mine.
      )
      .where((t) => !mine || t.syncState == null || t.responsible.id == me)
      .toList();
});

const todoEntity = 'todo';

/// V29: every change to a To-Do goes through the outbox: sent at once when the server answers,
/// kept on the phone (and shown as waiting) when it doesn't.
class TodoActions {
  TodoActions(this._ref);
  final Ref _ref;

  OutboxController get _outbox => _ref.read(outboxProvider.notifier);
  String get _me => _ref.read(currentUserProvider)!.id;

  /// [preview] is the item as the form shows it (names of the people and account included).
  Future<SubmitResult> create(TodoInput input, TodoItem preview) {
    final id = newLocalId();
    return _outbox.submit(
      OutboxEntry.create(
        userId: _me,
        method: 'POST',
        path: '/todos',
        entity: todoEntity,
        entityId: id,
        body: input.toCreate(),
        preview: preview._withId(id).toJson(),
        label: 'New To-Do: ${input.title.trim()}',
      ),
    );
  }

  Future<SubmitResult> update(
    TodoItem item,
    Map<String, dynamic> body,
    TodoItem preview,
  ) => _outbox.submit(
    OutboxEntry.create(
      userId: _me,
      method: 'PATCH',
      path: '/todos/${item.id}',
      entity: todoEntity,
      entityId: item.id,
      body: body,
      ifMatch: _outbox.ifMatchFor(item.id, item.updatedAt),
      preview: preview.toJson(),
      label: 'Edit To-Do: ${preview.title}',
    ),
  );

  Future<SubmitResult> setStatus(TodoItem item, TodoStatus status) {
    final preview = TodoItem.fromJson({
      ...item.toJson(),
      'status': status.apiValue,
    });
    return update(item, {'status': status.apiValue}, preview);
  }

  Future<SubmitResult> delete(TodoItem item) => _outbox.submit(
    OutboxEntry.create(
      userId: _me,
      method: 'DELETE',
      path: '/todos/${item.id}',
      entity: todoEntity,
      entityId: item.id,
      label: 'Delete To-Do: ${item.title}',
    ),
  );
}

extension on TodoItem {
  TodoItem _withId(String id) => TodoItem.fromJson({...toJson(), 'id': id});
}

final todoActionsProvider = Provider<TodoActions>(TodoActions.new);
