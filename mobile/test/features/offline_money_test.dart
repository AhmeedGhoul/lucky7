// V29 step 4: transactions and treasury operations work offline. A waiting change shows at once,
// marked "Waiting to sync"; it posts nothing and is left out of every total until the server
// accepts it (so nothing is ever counted twice).
import 'package:decimal/decimal.dart';
import 'package:dio/dio.dart';
import 'package:finbardo/core/api/providers.dart';
import 'package:finbardo/core/offline/outbox_files.dart';
import 'package:finbardo/features/attachments/domain/attachment.dart';
import 'package:finbardo/core/offline/network_health.dart';
import 'package:finbardo/core/offline/outbox.dart';
import 'package:finbardo/core/offline/outbox_controller.dart';
import 'package:finbardo/core/offline/sync_ui.dart';
import 'package:finbardo/features/auth/presentation/session_controller.dart';
import 'package:finbardo/core/widgets/status_chip.dart';
import 'package:finbardo/features/transactions/data/transaction_actions.dart';
import 'package:finbardo/features/transactions/data/transactions_api.dart';
import 'package:finbardo/features/treasury/data/treasury_api.dart';
import 'package:finbardo/features/transactions/domain/transaction.dart';
import 'package:finbardo/features/transactions/presentation/transaction_detail_screen.dart';
import 'package:finbardo/features/transactions/presentation/transaction_providers.dart';
import 'package:finbardo/features/transactions/presentation/transactions_screen.dart';
import 'package:finbardo/features/transactions/presentation/tx_visuals.dart';
import 'package:finbardo/features/treasury/data/treasury_actions.dart';
import 'package:finbardo/features/treasury/domain/operation.dart';
import 'package:finbardo/features/treasury/domain/treasury.dart';
import 'package:finbardo/features/attachments/data/attachments_api.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers.dart';
import 'attachments/fixtures.dart';
import 'transactions/fixtures.dart';
import 'treasury/fixtures.dart';

class FixedHealth extends NetworkHealthMonitor {
  FixedHealth(this.initial);
  final Reachability initial;
  @override
  NetworkHealth build() => NetworkHealth(initial);
  void set(Reachability r) => state = NetworkHealth(r);
}

void main() {
  late FakeTransactionsApi api;
  late FakeTreasuryApi treasury;
  late ProviderContainer c;
  late MemoryOutboxStore store;
  late MemoryOutboxFiles files;
  late List<String> order;

  final draft = Transaction.fromJson({
    ...txJson(id: 't-draft', status: 'DRAFT'),
    'updatedAt': '2026-11-05T09:00:00.000Z',
  });

  ProviderContainer make({Reachability start = Reachability.offline}) {
    api = FakeTransactionsApi(byId: {draft.id: draft}, listItems: [draft]);
    treasury = FakeTreasuryApi();
    store = MemoryOutboxStore();
    files = MemoryOutboxFiles();
    order = [];
    final container = ProviderContainer(
      overrides: [
        transactionsApiProvider.overrideWithValue(api),
        treasuryApiProvider.overrideWithValue(treasury),
        outboxStoreProvider.overrideWithValue(store),
        outboxFilesProvider.overrideWithValue(files),
        outboxTransportProvider.overrideWithValue((e) async {
          order.add('${e.method} ${e.path}');
          if (e.isUpload) return {'id': 'att-1'};
          return e.path.startsWith('/treasury')
              ? treasury.send(e)
              : api.send(e);
        }),
        attachmentsApiProvider.overrideWithValue(FakeAttachmentsApi()),
        currentUserProvider.overrideWithValue(vp),
        isVpProvider.overrideWithValue(true),
        canEditProvider.overrideWithValue(true),
        clockProvider.overrideWithValue(() => DateTime(2026, 11, 5, 10)),
        networkHealthProvider.overrideWith(() => FixedHealth(start)),
      ],
    );
    addTearDown(container.dispose);
    container.listen(outboxProvider, (_, _) {});
    return container;
  }

  void goOnline() => (c.read(networkHealthProvider.notifier) as FixedHealth)
      .set(Reachability.online);

  Transaction newDone() => Transaction(
    id: '',
    type: TxType.expense,
    amount: Decimal.parse('120.500'),
    date: DateTime(2026, 11, 5),
    account: AccountRef.fromJson(office),
    status: RecordStatus.done,
    responsibleUser: const UserRef(id: 'u-vp', fullName: 'Vera VP'),
    description: 'Taxi to the bank',
    paymentSource: PaymentSource.bank1,
    counterparty: const PersonRef(id: 'p-taxi', fullName: 'Taxi Tunis'),
  );

  final body = {
    'type': 'EXPENSE',
    'amount': '120.500',
    'date': '2026-11-05',
    'accountId': 'acc-office',
    'paymentMethod': 'BANK_1',
    'payeeId': 'p-taxi',
    'status': 'DONE',
  };

  Future<void> pump(WidgetTester t, Widget child) async {
    t.view.physicalSize = const Size(900, 3000);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      UncontrolledProviderScope(container: c, child: wrap(child)),
    );
    await t.pumpAndSettle();
  }

  testWidgets(
    'a Done expense made offline: in the list, marked waiting, not posted, not in the totals',
    (t) async {
      c = make();
      final r = await c
          .read(transactionActionsProvider)
          .create(body, newDone());
      expect(r, isA<SavedOnPhone>());
      final localId = (r as SavedOnPhone).entry.entityId!;
      expect(isLocalId(localId), isTrue);

      await pump(t, const TransactionsScreen());
      expect(find.text('Taxi to the bank'), findsOneWidget);
      expect(find.byKey(const Key('sync-chip-pending')), findsOneWidget);
      expect(find.byKey(const Key('not-counted-note')), findsOneWidget);
      expect(
        find.text('1 change waiting to sync is not counted here yet.'),
        findsOneWidget,
      );
      expect(api.writes, isEmpty);

      // Drawn like a draft: nothing has posted yet.
      final shown = withOutbox([], c.read(outboxProvider)).single;
      expect(shown.status, RecordStatus.done);
      expect(shown.isPosted, isFalse);

      goOnline();
      await t.pumpAndSettle();
      expect(api.writes.single, body);
      expect(c.read(outboxProvider).isEmpty, isTrue);
      expect(find.byKey(const Key('not-counted-note')), findsNothing);
    },
  );

  testWidgets(
    'its page opens from the phone: waiting banner, no receipts yet, no Reverse',
    (t) async {
      c = make();
      final r = await c
          .read(transactionActionsProvider)
          .create(body, newDone());
      final localId = (r as SavedOnPhone).entry.entityId!;
      await pump(t, TransactionDetailScreen(id: localId));
      expect(find.byKey(const Key('tx-sync-banner')), findsOneWidget);
      expect(
        find.text(
          'Not on the server yet: it is not counted in any total or balance until the server accepts it.',
        ),
        findsOneWidget,
      );
      expect(find.byKey(const Key('tx-reverse')), findsNothing);
      // V29 step 6: receipts can be added; they wait on the phone and go after the record.
      expect(find.byKey(const Key('attachments')), findsOneWidget);
    },
  );

  test(
    'Mark as Done offline is sent with the version it was based on',
    () async {
      c = make();
      final r = await c.read(transactionActionsProvider).markDone(draft);
      expect(r, isA<SavedOnPhone>());
      final e = c.read(outboxProvider).entries.single;
      expect(e.method, 'PATCH');
      expect(e.path, '/transactions/t-draft');
      expect(e.ifMatch, '2026-11-05T09:00:00.000Z');
      expect(e.body, {'status': 'DONE'});
      expect(e.preview?['status'], 'DONE');
    },
  );

  test('refused when finally sent (e.g. not enough money): kept, with a Review on its page', () async {
    c = make();
    await c.read(transactionActionsProvider).markDone(draft);
    api.refuseWith = 'Not enough money in Bank 1: the book shows 10.000 TND';
    goOnline();
    await Future<void>.delayed(Duration.zero);
    await c.read(outboxProvider.notifier).kick();
    final e = c.read(outboxProvider).entries.single;
    expect(e.state, OutboxState.refused);
    expect(e.error, contains('Not enough money'));
    final shown = await c.read(transactionDetailProvider('t-draft').future);
    expect(shown.syncState, OutboxState.refused);
  });

  test('a reversal asked offline is sent later with its reason', () async {
    c = make();
    final done = Transaction.fromJson({
      ...txJson(id: 't-done', status: 'DONE'),
    });
    final r = await c
        .read(transactionActionsProvider)
        .reverse(done, 'Entered twice');
    expect(r, isA<SavedOnPhone>());
    goOnline();
    await Future<void>.delayed(Duration.zero);
    await c.read(outboxProvider.notifier).kick();
    expect(api.reversals, {'t-done': 'Entered twice'});
  });

  test('a treasury transfer made offline moves no money on the phone, then is sent once', () async {
    c = make();
    final d = OperationDraft(
      kind: OperationKind.transfer,
      amount: Decimal.parse('200'),
      date: DateTime(2026, 11, 5),
      from: Location.bank1,
      to: Location.bank2,
    );
    final r = await c.read(treasuryActionsProvider).submit(d);
    expect(r, isA<SavedOnPhone>());
    expect(
      c.read(outboxProvider).entries.single.label,
      'Transfer 200.000 TND · Bank 1 → Bank 2',
    );
    expect(treasury.submitted, isEmpty);

    goOnline();
    await Future<void>.delayed(Duration.zero);
    await c.read(outboxProvider.notifier).kick();
    expect(treasury.submitted.single, d.toBody());
    expect(c.read(outboxProvider).isEmpty, isTrue);
  });

  testWidgets(
    'the note above totals opens the list of waiting changes and counts only what matters',
    (t) async {
      c = make();
      await c
          .read(treasuryActionsProvider)
          .submit(
            OperationDraft(
              kind: OperationKind.transfer,
              amount: Decimal.parse('5'),
              date: DateTime(2026, 11, 5),
              from: Location.bank1,
              to: Location.bank2,
            ),
          );
      await pump(
        t,
        const Scaffold(
          body: Column(
            children: [
              NotCountedNote(entities: {movementEntity}),
              NotCountedNote(entities: {'todo'}, key: Key('todos-only')),
            ],
          ),
        ),
      );
      expect(
        find.text('1 change waiting to sync is not counted here yet.'),
        findsOneWidget,
      );
    },
  );

  test('a receipt for a record made offline goes right after it, to its server id; then its file is deleted', () async {
    c = make();
    final r = await c.read(transactionActionsProvider).create(body, newDone());
    final localId = (r as SavedOnPhone).entry.entityId!;
    final q = await c
        .read(receiptActionsProvider)
        .queue(
          TransactionParent(localId),
          PickedReceipt(name: 'taxi.jpg', bytes: jpgBytes),
        );
    expect(q, isA<SavedOnPhone>());
    expect(files.files, hasLength(1));

    goOnline();
    await Future<void>.delayed(Duration.zero);
    await c.read(outboxProvider.notifier).kick();
    expect(order, ['POST /transactions', 'POST /transactions/t1/attachments']);
    expect(files.files, isEmpty);
    expect(c.read(outboxProvider).isEmpty, isTrue);
  });

  test('discarding a record made offline drops its waiting receipts and their files', () async {
    c = make();
    final r = await c.read(transactionActionsProvider).create(body, newDone());
    final entry = (r as SavedOnPhone).entry;
    await c
        .read(receiptActionsProvider)
        .queue(
          TransactionParent(entry.entityId!),
          PickedReceipt(name: 'r.pdf', bytes: pdfBytes),
        );
    await c.read(outboxProvider.notifier).discard(entry.id);
    expect(c.read(outboxProvider).isEmpty, isTrue);
    expect(files.files, isEmpty);
    goOnline();
    await Future<void>.delayed(Duration.zero);
    expect(order, isEmpty);
  });

  test(
    'the real sender uploads a kept receipt as multipart, with its key',
    () async {
      RequestOptions? seen;
      final dio = Dio()
        ..interceptors.add(
          InterceptorsWrapper(
            onRequest: (o, h) {
              seen = o;
              h.resolve(
                Response(
                  requestOptions: o,
                  statusCode: 201,
                  data: {'id': 'a1'},
                ),
              );
            },
          ),
        );
      final mem = MemoryOutboxFiles();
      final path = await mem.save('e1', jpgBytes, 'taxi.jpg');
      final container = ProviderContainer(
        overrides: [
          dioProvider.overrideWithValue(dio),
          outboxFilesProvider.overrideWithValue(mem),
        ],
      );
      addTearDown(container.dispose);
      final answer = await container.read(outboxTransportProvider)(
        OutboxEntry.create(
          id: 'e1-key-0000',
          userId: 'u-vp',
          method: 'POST',
          path: '/transactions/t1/attachments',
          entity: receiptEntity,
          entityId: 't1',
          body: {
            outboxFileKey: {
              'path': path,
              'name': 'taxi.jpg',
              'mime': 'image/jpeg',
            },
          },
          label: 'Receipt',
        ),
      );
      expect(answer, {'id': 'a1'});
      expect(seen!.data, isA<FormData>());
      final form = seen!.data as FormData;
      expect(form.files.single.key, 'file');
      expect(form.files.single.value.filename, 'taxi.jpg');
      expect(seen!.headers['Idempotency-Key'], 'e1-key-0000');
    },
  );
}
