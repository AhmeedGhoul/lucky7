import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/api/app_exception.dart';
import '../../../core/l10n/l10n.dart';
import '../../../core/layout/breakpoints.dart';
import '../../../core/money/money.dart';
import '../../../core/offline/outbox.dart' show OutboxState;
import '../../../core/offline/sync_ui.dart';
import '../../../core/router/routes.dart';
import '../../../core/refresh/refresh_all.dart';
import '../../../core/theme/theme_context.dart';
import '../../../core/theme/tokens/dimens.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/app_segmented.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/money_text.dart';
import '../../../core/widgets/one_line_label.dart';
import '../../../core/widgets/states.dart';
import '../../../core/widgets/surfaces.dart';
import '../../../core/widgets/error_text.dart';
import '../../auth/domain/user.dart';
import '../../auth/presentation/session_controller.dart';
import '../../profile/data/users_api.dart';
import '../../transactions/domain/dates.dart';
import '../../transactions/domain/transaction.dart';
import '../../transactions/presentation/pickers.dart';
import '../../transactions/presentation/transaction_providers.dart';
import '../../transactions/presentation/tx_labels.dart';
import '../../../core/offline/outbox_controller.dart' show SubmitResult;
import '../data/todos_api.dart';

/// Spec §12: things to remember (a purchase to make, money to collect, a task). Ticking one
/// done never records money: when it really happens, record a transaction.
class TodosScreen extends ConsumerStatefulWidget {
  const TodosScreen({super.key, this.openId});

  /// Opened from a notification: show this item's sheet.
  final String? openId;

  @override
  ConsumerState<TodosScreen> createState() => _TodosScreenState();
}

class _TodosScreenState extends ConsumerState<TodosScreen> {
  bool _mine = true;
  bool _showDone = false;
  bool _opened = false;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final canEdit = ref.watch(canEditProvider);
    final async = ref.watch(todosProvider(_mine));
    if (widget.openId != null && !_opened) {
      final item = async.value?.where((t) => t.id == widget.openId).firstOrNull;
      if (item != null) {
        _opened = true;
        WidgetsBinding.instance.addPostFrameCallback(
          (_) => showTodoSheet(context, item: item),
        );
      }
    }
    return Scaffold(
      appBar: AppBar(title: AppBarTitle(l10n.todoTitle)),
      floatingActionButton: canEdit
          ? FloatingActionButton.extended(
              key: const Key('todo-add'),
              onPressed: () => showTodoSheet(context),
              icon: const Icon(Icons.add),
              label: Text(l10n.todoAdd),
            )
          : null,
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          onRefresh: () async {
            ref.invalidate(todosProvider);
            await ref.read(todosProvider(_mine).future);
          },
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.fromLTRB(
              context.gutter,
              Space.sm,
              context.gutter,
              96 + MediaQuery.paddingOf(context).bottom,
            ),
            children: [
              AppSegmented<bool>(
                key: const Key('todo-scope'),
                segments: [
                  AppSegment(true, l10n.todoMine),
                  AppSegment(false, l10n.todoEveryone),
                ],
                selected: _mine,
                onChanged: (v) => setState(() => _mine = v),
              ),
              const SizedBox(height: Space.md),
              ...async.when(
                loading: () => [
                  const SizedBox(height: 300, child: SkeletonList(count: 4)),
                ],
                error: (e, _) => [
                  SizedBox(
                    height: 320,
                    child: ErrorState(
                      error: e,
                      onRetry: () => ref.invalidate(todosProvider),
                    ),
                  ),
                ],
                data: (items) => _sections(context, items),
              ),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _sections(BuildContext context, List<TodoItem> items) {
    final l10n = context.l10n;
    final open = items.where((t) => !t.isDone).toList();
    final done = items.where((t) => t.isDone).toList();
    if (items.isEmpty) {
      return [
        SizedBox(
          height: 320,
          child: EmptyState(
            icon: Icons.checklist_outlined,
            title: l10n.todoEmptyTitle,
            message: l10n.todoEmptyBody,
          ),
        ),
      ];
    }
    final groups = <(String, List<TodoItem>)>[
      (
        l10n.todoLate,
        [
          for (final t in open)
            if (t.overdue) t,
        ],
      ),
      (
        l10n.todoToday,
        [
          for (final t in open)
            if (t.dueToday) t,
        ],
      ),
      (
        l10n.todoUpcoming,
        [
          for (final t in open)
            if (!t.overdue && !t.dueToday && t.dueDate != null) t,
        ],
      ),
      (
        l10n.todoNoDate,
        [
          for (final t in open)
            if (t.dueDate == null) t,
        ],
      ),
    ];
    return [
      for (final (title, list) in groups)
        if (list.isNotEmpty) ...[
          SectionHeader(title),
          for (final t in list) ...[
            TodoRow(t),
            const SizedBox(height: Space.xs),
          ],
          const SizedBox(height: Space.sm),
        ],
      if (done.isNotEmpty) ...[
        AppButton.text(
          key: const Key('todo-show-done'),
          label: _showDone ? l10n.todoHideDone : l10n.todoShowDone(done.length),
          expand: true,
          onPressed: () => setState(() => _showDone = !_showDone),
        ),
        if (_showDone)
          for (final t in done) ...[
            TodoRow(t),
            const SizedBox(height: Space.xs),
          ],
      ],
    ];
  }
}

class TodoRow extends ConsumerWidget {
  const TodoRow(this.t, {super.key});
  final TodoItem t;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final c = context.colors;
    final canEdit = ref.watch(canEditProvider);
    final details = [
      if (t.dueDate != null) l10n.todoDue(formatDay(t.dueDate!)),
      t.responsible.name,
      if (t.person != null) t.person!.name,
    ].join(' · ');
    return AppCard(
      key: Key('todo-${t.id}'),
      // V29: a change the server didn't take (or that clashed) is decided on the sync screen.
      onTap: !canEdit
          ? null
          : t.syncState != null && t.syncState != OutboxState.pending
          ? () => context.push(Routes.outbox)
          : () => showTodoSheet(context, item: t),
      padding: const EdgeInsets.fromLTRB(
        Space.xs,
        Space.sm,
        Space.md,
        Space.sm,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Checkbox(
            key: Key('todo-check-${t.id}'),
            value: t.isDone,
            onChanged: !canEdit
                ? null
                : (v) async {
                    unawaited(HapticFeedback.selectionClick());
                    try {
                      // V29: ticked at once; sent now, or when the server answers.
                      await ref
                          .read(todoActionsProvider)
                          .setStatus(
                            t,
                            v == true ? TodoStatus.done : TodoStatus.todo,
                          );
                      refreshAll(ref);
                    } catch (e) {
                      if (context.mounted) AppSnackbar.error(context, e);
                    }
                  },
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  t.title,
                  style: context.text.bodyLarge?.copyWith(
                    decoration: t.isDone ? TextDecoration.lineThrough : null,
                    color: t.isDone ? c.textSecondary : null,
                  ),
                ),
                if (details.isNotEmpty)
                  Text(
                    details,
                    style: context.text.bodySmall?.copyWith(
                      color: t.overdue ? c.error : c.textSecondary,
                    ),
                  ),
                const SizedBox(height: Space.xxs),
                Wrap(
                  spacing: Space.xs,
                  runSpacing: Space.xxs,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    if (t.syncState != null) SyncChip(t.syncState!),
                    if (t.priority == TodoPriority.high)
                      TonalChip(
                        label: l10n.todoPriorityHigh,
                        color: c.error,
                        compact: true,
                      ),
                    if (t.status == TodoStatus.inProgress)
                      TonalChip(
                        label: l10n.todoStatusInProgress,
                        color: c.brand,
                        compact: true,
                      ),
                    if (t.expectedAmount != null)
                      MoneyText(t.expectedAmount!, neutral: true),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Add (no [item]) or edit a To-Do item.
Future<void> showTodoSheet(BuildContext context, {TodoItem? item}) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => TodoFormSheet(item: item),
    );

class TodoFormSheet extends ConsumerStatefulWidget {
  const TodoFormSheet({super.key, this.item});
  final TodoItem? item;

  @override
  ConsumerState<TodoFormSheet> createState() => _TodoFormSheetState();
}

class _TodoFormSheetState extends ConsumerState<TodoFormSheet> {
  final _formKey = GlobalKey<FormState>();
  late final _title = TextEditingController(text: widget.item?.title);
  late final _description = TextEditingController(
    text: widget.item?.description,
  );
  late final _amount = TextEditingController(
    text: widget.item?.expectedAmount == null
        ? ''
        : Money.toApi(widget.item!.expectedAmount!),
  );
  late DateTime? _due = widget.item?.dueDate;
  late TodoPriority _priority = widget.item?.priority ?? TodoPriority.medium;
  late TodoStatus _status = widget.item?.status ?? TodoStatus.todo;
  late PersonRef? _person = widget.item?.person == null
      ? null
      : PersonRef(
          id: widget.item!.person!.id,
          fullName: widget.item!.person!.name,
        );
  late NamedRef? _responsible = widget.item?.responsible;
  bool _saving = false;
  String? _error;

  bool get _editing => widget.item != null;

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    _amount.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final amount = _amount.text.trim().isEmpty
        ? null
        : Money.tryParseInput(_amount.text);
    final me = ref.read(currentUserProvider)?.id;
    final input = TodoInput(
      title: _title.text,
      description: _description.text,
      dueDate: _due,
      priority: _priority,
      status: _editing ? _status : null,
      responsibleUserId:
          _responsible == null || _responsible!.id == me && !_editing
          ? null
          : _responsible!.id,
      expectedAmount: amount,
      personId: _person?.id,
      suggestedAccountId: widget.item?.suggestedAccount?.id,
    );
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final actions = ref.read(todoActionsProvider);
      final user = ref.read(currentUserProvider)!;
      // V29: the item as the lists show it until the server answers.
      final preview = TodoItem(
        id: widget.item?.id ?? '',
        title: input.title.trim(),
        description: input.description?.trim().isEmpty ?? true
            ? null
            : input.description!.trim(),
        dueDate: _due,
        priority: _priority,
        status: _editing ? _status : TodoStatus.todo,
        responsible: _responsible ?? NamedRef(user.id, user.fullName),
        expectedAmount: amount,
        suggestedAccount: widget.item?.suggestedAccount,
        person: _person == null
            ? null
            : NamedRef(_person!.id, _person!.fullName),
        updatedAt: widget.item?.updatedAt,
      );
      final SubmitResult result;
      if (_editing) {
        final body = input.toUpdate();
        // Only VP Finance may reassign: send it only when it changed.
        if (_responsible?.id == widget.item!.responsible.id) {
          body.remove('responsibleUserId');
        }
        result = await actions.update(widget.item!, body, preview);
      } else {
        result = await actions.create(input, preview);
      }
      if (!mounted) return;
      refreshAll(ref);
      showSubmitResult(context, result, context.l10n.todoSaved);
      Navigator.pop(context);
    } on AppException catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = appExceptionMessage(context.l10n, e);
      });
    }
  }

  Future<void> _delete() async {
    try {
      final result = await ref.read(todoActionsProvider).delete(widget.item!);
      if (!mounted) return;
      refreshAll(ref);
      showSubmitResult(context, result, context.l10n.todoDeleted);
      Navigator.pop(context);
    } catch (e) {
      if (mounted) AppSnackbar.error(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final isVp = ref.watch(isVpProvider);
    final me = ref.watch(currentUserProvider);
    return Form(
      key: _formKey,
      child: SheetScaffold(
        key: const Key('todo-sheet'),
        title: _editing ? l10n.todoEdit : l10n.todoAdd,
        message: l10n.todoNoMoneyHelp,
        body: [
          if (_error != null) ...[
            Text(
              _error!,
              key: const Key('todo-error'),
              style: context.text.bodyMedium?.copyWith(
                color: context.colors.error,
              ),
            ),
            const SizedBox(height: Space.sm),
          ],
          TextFormField(
            key: const Key('todo-title'),
            controller: _title,
            maxLength: 200,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(
              labelText: l10n.todoFieldTitle,
              hintText: l10n.todoFieldTitleHint,
              counterText: '',
            ),
            validator: (v) =>
                v == null || v.trim().isEmpty ? l10n.todoTitleRequired : null,
          ),
          const SizedBox(height: Space.md),
          TextFormField(
            key: const Key('todo-description'),
            controller: _description,
            maxLength: 1000,
            minLines: 1,
            maxLines: 4,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(
              labelText: l10n.todoFieldDescription,
              counterText: '',
            ),
          ),
          const SizedBox(height: Space.md),
          InkWell(
            key: const Key('todo-due'),
            onTap: () async {
              final today = dayOf(ref.read(clockProvider)());
              final d = await showDatePicker(
                context: context,
                initialDate: _due ?? today,
                firstDate: DateTime(2020),
                lastDate: DateTime(2100),
              );
              if (d != null) setState(() => _due = dayOf(d));
            },
            child: InputDecorator(
              decoration: InputDecoration(
                labelText: l10n.todoFieldDue,
                suffixIcon: _due == null
                    ? const Icon(Icons.event_outlined)
                    : IconButton(
                        key: const Key('todo-due-clear'),
                        tooltip: l10n.todoNoDate,
                        icon: const Icon(Icons.close),
                        onPressed: () => setState(() => _due = null),
                      ),
              ),
              child: Text(_due == null ? l10n.todoNoDate : formatDay(_due!)),
            ),
          ),
          const SizedBox(height: Space.md),
          Text(l10n.todoFieldPriority, style: context.text.titleSmall),
          const SizedBox(height: Space.xs),
          AppSegmented<TodoPriority>(
            key: const Key('todo-priority'),
            segments: [
              AppSegment(TodoPriority.low, l10n.todoPriorityLow),
              AppSegment(TodoPriority.medium, l10n.todoPriorityMedium),
              AppSegment(TodoPriority.high, l10n.todoPriorityHigh),
            ],
            selected: _priority,
            onChanged: (p) => setState(() => _priority = p),
          ),
          if (_editing) ...[
            const SizedBox(height: Space.md),
            Text(l10n.todoFieldStatus, style: context.text.titleSmall),
            const SizedBox(height: Space.xs),
            AppSegmented<TodoStatus>(
              key: const Key('todo-status'),
              segments: [
                AppSegment(TodoStatus.todo, l10n.todoStatusTodo),
                AppSegment(TodoStatus.inProgress, l10n.todoStatusInProgress),
                AppSegment(TodoStatus.done, l10n.todoStatusDone),
              ],
              selected: _status,
              onChanged: (s) => setState(() => _status = s),
            ),
          ],
          const SizedBox(height: Space.md),
          TextFormField(
            key: const Key('todo-amount'),
            controller: _amount,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
              labelText: l10n.todoFieldAmount,
              helperText: l10n.todoFieldAmountHelp,
              helperMaxLines: 2,
              suffixText: Money.currency,
            ),
            validator: (v) {
              if (v == null || v.trim().isEmpty) return null;
              final a = Money.tryParseInput(v);
              return a == null || a.sign <= 0 ? l10n.errorAmountPositive : null;
            },
          ),
          const SizedBox(height: Space.md),
          InkWell(
            key: const Key('todo-person'),
            onTap: () async {
              final p = await pickPerson(context, title: l10n.todoFieldPerson);
              if (p != null) setState(() => _person = p);
            },
            child: InputDecorator(
              decoration: InputDecoration(
                labelText: l10n.todoFieldPerson,
                helperText: l10n.todoFieldPersonHelp,
                helperMaxLines: 2,
                suffixIcon: _person == null
                    ? const Icon(Icons.person_search_outlined)
                    : IconButton(
                        key: const Key('todo-person-clear'),
                        tooltip: l10n.todoNoPerson,
                        icon: const Icon(Icons.close),
                        onPressed: () => setState(() => _person = null),
                      ),
              ),
              child: Text(_person?.fullName ?? l10n.todoNoPerson),
            ),
          ),
          // Spec §12: VP Finance can give the item to someone else.
          if (isVp) ...[
            const SizedBox(height: Space.md),
            InkWell(
              key: const Key('todo-responsible'),
              onTap: () async {
                final users = await ref.read(usersListProvider.future);
                if (!context.mounted) return;
                final picked = await showModalBottomSheet<AccountUser>(
                  context: context,
                  useSafeArea: true,
                  builder: (_) => ListView(
                    shrinkWrap: true,
                    children: [
                      for (final u in users)
                        if (u.isActive && u.role != Role.viewer)
                          ListTile(
                            key: Key('todo-user-${u.id}'),
                            title: Text(u.fullName),
                            onTap: () => Navigator.pop(context, u),
                          ),
                    ],
                  ),
                );
                if (picked != null) {
                  setState(
                    () => _responsible = NamedRef(picked.id, picked.fullName),
                  );
                }
              },
              child: InputDecorator(
                decoration: InputDecoration(
                  labelText: l10n.todoFieldResponsible,
                ),
                child: Text(_responsible?.name ?? me?.fullName ?? ''),
              ),
            ),
          ],
        ],
        actions: [
          AppButton(
            key: const Key('todo-save'),
            label: l10n.txSave,
            loading: _saving,
            expand: true,
            onPressed: _saving ? null : _save,
          ),
          if (_editing)
            AppButton.text(
              key: const Key('todo-delete'),
              label: l10n.todoDelete,
              expand: true,
              onPressed: _saving ? null : _delete,
            ),
          AppButton.text(
            label: l10n.cancel,
            expand: true,
            onPressed: () => Navigator.pop(context),
          ),
        ],
      ),
    );
  }
}
