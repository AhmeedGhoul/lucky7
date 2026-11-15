import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/money/money.dart';
import '../../../core/offline/outbox.dart';
import '../../../core/offline/outbox_controller.dart';
import '../../auth/presentation/session_controller.dart';
import '../domain/transaction.dart';

const transactionEntity = 'transaction';

/// V29: every change to a transaction goes through the phone's outbox: sent at once when the
/// server answers, kept on the phone (and shown as "Waiting to sync") when it doesn't.
///
/// The phone never posts anything: a Done record waiting on the phone is drawn like a draft and
/// left out of every total until the server accepts it and writes its journal entry.
class TransactionActions {
  TransactionActions(this._ref);
  final Ref _ref;

  OutboxController get _outbox => _ref.read(outboxProvider.notifier);
  String get _me => _ref.read(currentUserProvider)!.id;

  /// [preview]: the record as the form shows it (names included); its id is replaced.
  Future<SubmitResult> create(Map<String, dynamic> body, Transaction preview) {
    final id = newLocalId();
    return _outbox.submit(
      OutboxEntry.create(
        userId: _me,
        method: 'POST',
        path: '/transactions',
        entity: transactionEntity,
        entityId: id,
        body: body,
        preview: {...preview.toPreviewJson(), 'id': id},
        label: _label('New', preview),
      ),
    );
  }

  Future<SubmitResult> update(
    Transaction tx,
    Map<String, dynamic> body,
    Transaction preview,
  ) => _outbox.submit(
    OutboxEntry.create(
      userId: _me,
      method: 'PATCH',
      path: '/transactions/${tx.id}',
      entity: transactionEntity,
      entityId: tx.id,
      body: body,
      ifMatch: _outbox.ifMatchFor(tx.id, tx.updatedAt),
      preview: {...preview.toPreviewJson(), 'id': tx.id},
      label: _label(
        body.keys.length == 1 && body['status'] == 'DONE' ? 'Done' : 'Edit',
        preview,
      ),
    ),
  );

  Future<SubmitResult> markDone(Transaction tx) => update(tx, {
    'status': 'DONE',
  }, Transaction.fromJson({...tx.toPreviewJson(), 'status': 'DONE'}));

  /// A reversal (or, for a Finance Manager, the request for one: V17). The record shows as it is,
  /// marked waiting, until the server answers.
  Future<SubmitResult> reverse(Transaction tx, String reason) => _outbox.submit(
    OutboxEntry.create(
      userId: _me,
      method: 'POST',
      path: '/transactions/${tx.id}/reverse',
      entity: transactionEntity,
      entityId: tx.id,
      body: {'reason': reason},
      preview: tx.toPreviewJson(),
      label: _label('Reverse', tx),
    ),
  );

  /// V33: VP Finance corrects a Done transaction: reversed and re-posted with [body] in one step.
  Future<SubmitResult> correct(
    Transaction tx,
    Map<String, dynamic> body,
    String reason,
    Transaction preview,
  ) => _outbox.submit(
    OutboxEntry.create(
      userId: _me,
      method: 'POST',
      path: '/transactions/${tx.id}/correct',
      entity: transactionEntity,
      entityId: tx.id,
      body: {...body, 'reason': reason},
      preview: {...preview.toPreviewJson(), 'id': tx.id},
      label: _label('Correct', preview),
    ),
  );

  /// V33: Draft / Pending (both finance roles), Done or reversed (VP Finance, with a reason).
  /// A record that never reached the server is simply forgotten.
  Future<SubmitResult> delete(Transaction tx, {String? reason}) =>
      _outbox.submit(
        OutboxEntry.create(
          userId: _me,
          method: 'DELETE',
          path: '/transactions/${tx.id}',
          entity: transactionEntity,
          entityId: tx.id,
          body: {'reason': ?reason},
          label: _label('Delete', tx),
        ),
      );

  static String _label(String what, Transaction t) {
    final title = t.description?.trim().isNotEmpty ?? false
        ? t.description!.trim()
        : t.account.shortName;
    return '$what ${t.type == TxType.income ? 'income' : 'expense'}: $title, '
        '${Money.toApi(t.amount)} TND';
  }
}

final transactionActionsProvider = Provider<TransactionActions>(
  TransactionActions.new,
);

/// The server's records with this phone's waiting changes on top (V29).
List<Transaction> withOutbox(List<Transaction> base, OutboxStatus outbox) =>
    overlayOutbox<Transaction>(
      base,
      outbox,
      entity: transactionEntity,
      idOf: (t) => t.id,
      fromPreview: (j, s) => Transaction.fromJson(j).withSync(s),
      mark: (t, s) => t.withSync(s),
    );
