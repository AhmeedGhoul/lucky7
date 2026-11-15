import 'dart:async';
import 'dart:typed_data';

import 'package:finbardo/core/api/app_exception.dart';
import 'package:finbardo/core/offline/network_health.dart';
import 'package:finbardo/core/offline/outbox.dart';
import 'package:finbardo/core/offline/outbox_controller.dart';
import 'package:finbardo/core/offline/outbox_files.dart';
import 'package:finbardo/features/attachments/data/attachments_api.dart';
import 'package:finbardo/features/attachments/data/receipt_picker.dart';
import 'package:finbardo/features/attachments/domain/attachment.dart';
import 'package:finbardo/features/attachments/presentation/attachments_section.dart';
import 'package:finbardo/features/attachments/presentation/image_viewer_screen.dart';
import 'package:finbardo/features/attachments/presentation/payment_proof_sheet.dart';
import 'package:finbardo/features/auth/presentation/session_controller.dart';
import 'package:flutter/material.dart';

import '../transactions/fixtures.dart' show fm;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers.dart';
import 'fixtures.dart';

const tx = TransactionParent('tx-1');

Future<(FakeAttachmentsApi, FakeReceiptPicker)> pumpSection(
  WidgetTester tester, {
  List<Map<String, dynamic>> existing = const [],
  bool addOnly = false,
  PickedReceipt? pick,
  Object? pickError,
  AttachmentParent parent = tx,
  FakeAttachmentsApi? api,
  Reachability start = Reachability.online,
}) async {
  tester.view.physicalSize = const Size(800, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final fakeApi =
      api ??
      FakeAttachmentsApi(
        files: {
          parent: [for (final j in existing) Attachment.fromJson(j)],
        },
      );
  final picker = FakeReceiptPicker(result: pick, error: pickError);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        currentUserProvider.overrideWithValue(fm),
        attachmentsApiProvider.overrideWithValue(fakeApi),
        receiptPickerProvider.overrideWithValue(picker),
        // V29: receipts that can't be sent now are kept on the phone (in memory here).
        outboxStoreProvider.overrideWithValue(MemoryOutboxStore()),
        outboxFilesProvider.overrideWithValue(MemoryOutboxFiles()),
        outboxTransportProvider.overrideWithValue(fakeApi.send),
        networkHealthProvider.overrideWith(() => TestHealth(start)),
      ],
      child: wrap(
        SingleChildScrollView(
          child: AttachmentsSection(parent: parent, addOnlyNote: addOnly),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return (fakeApi, picker);
}

Future<void> openPicker(WidgetTester tester) async {
  await tester.tap(find.byKey(const Key('attachments-add')));
  await tester.pumpAndSettle();
}

void main() {
  group('domain: checks on the phone (A17)', () {
    test('type comes from the content, not the name', () {
      expect(detectReceiptType(jpgBytes), ReceiptType.jpeg);
      expect(detectReceiptType(pdfBytes), ReceiptType.pdf);
      expect(
        detectReceiptType(Uint8List.fromList('hello.jpg'.codeUnits)),
        isNull,
      );
    });

    test('too big and wrong type are reported', () {
      expect(
        checkReceipt(
          PickedReceipt(
            name: 'a.pdf',
            bytes: Uint8List(0),
            knownSize: maxReceiptBytes + 1,
          ),
        ),
        ReceiptProblem.tooBig,
      );
      expect(
        checkReceipt(
          PickedReceipt(name: 'a.jpg', bytes: Uint8List.fromList([1, 2, 3])),
        ),
        ReceiptProblem.wrongType,
      );
      expect(
        checkReceipt(PickedReceipt(name: 'a.jpg', bytes: jpgBytes)),
        isNull,
      );
    });

    test('photos are compressed: long side 2048 px, quality 80', () {
      expect(photoMaxSide, 2048);
      expect(photoQuality, 80);
    });
  });

  group('picker sheet', () {
    testWidgets('offers camera, gallery and PDF, and passes the choice on', (
      t,
    ) async {
      final (_, picker) = await pumpSection(t);
      await openPicker(t);
      expect(find.byKey(const Key('receipt-picker-sheet')), findsOneWidget);
      expect(find.text('Take a photo'), findsOneWidget);
      expect(find.text('Choose a picture'), findsOneWidget);
      expect(find.text('Choose a PDF'), findsOneWidget);
      expect(find.textContaining('up to 10 MB'), findsOneWidget);
      await t.tap(find.byKey(const Key('pick-camera')));
      await t.pumpAndSettle();
      expect(picker.asked, [ReceiptSource.camera]);
    });

    testWidgets('cancel uploads nothing', (t) async {
      final (api, picker) = await pumpSection(t);
      await openPicker(t);
      await t.tap(find.text('Cancel'));
      await t.pumpAndSettle();
      expect(picker.asked, isEmpty);
      expect(api.uploads, 0);
    });
  });

  group('upload', () {
    testWidgets('shows progress, then the new thumbnail', (t) async {
      final api = FakeAttachmentsApi()..uploadGate = Completer<void>();
      await pumpSection(
        t,
        api: api,
        pick: PickedReceipt(name: 'receipt.jpg', bytes: jpgBytes),
      );
      expect(find.byKey(const Key('attachments-none')), findsOneWidget);
      await openPicker(t);
      await t.tap(find.byKey(const Key('pick-camera')));
      await t.pump();
      await t.pump();
      expect(find.byKey(const Key('upload-progress')), findsOneWidget);
      expect(find.text('Uploading… 40%'), findsOneWidget);
      api.uploadGate!.complete();
      await t.pumpAndSettle();
      expect(find.byKey(const Key('upload-progress')), findsNothing);
      expect(find.byKey(const Key('attachment-up-1')), findsOneWidget);
      expect(find.text('Receipt added'), findsOneWidget);
    });

    testWidgets('a failed upload can be retried', (t) async {
      final api = FakeAttachmentsApi()
        ..failNext.add(const AppException(AppErrorKind.server));
      await pumpSection(
        t,
        api: api,
        pick: PickedReceipt(name: 'r.pdf', bytes: pdfBytes),
      );
      await openPicker(t);
      await t.tap(find.byKey(const Key('pick-pdf')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('upload-failed')), findsOneWidget);
      expect(find.textContaining('Upload failed'), findsOneWidget);
      await t.tap(find.byKey(const Key('upload-retry')));
      await t.pumpAndSettle();
      expect(api.uploads, 2);
      expect(find.byKey(const Key('upload-failed')), findsNothing);
      expect(find.byKey(const Key('attachment-up-2')), findsOneWidget);
    });

    testWidgets(
      'V29: the connection drops: the receipt is kept on the phone, then sent',
      (t) async {
        final api = FakeAttachmentsApi()..failNext.add(networkError);
        await pumpSection(
          t,
          api: api,
          pick: PickedReceipt(name: 'taxi.jpg', bytes: jpgBytes),
        );
        await openPicker(t);
        await t.tap(find.byKey(const Key('pick-gallery')));
        await t.pumpAndSettle();
        expect(find.byKey(const Key('upload-failed')), findsNothing);
        expect(
          find.text(
            'Saved on this phone. It will be sent when the server answers.',
          ),
          findsOneWidget,
        );
        expect(find.byKey(const Key('sync-chip-pending')), findsOneWidget);
        expect(find.text('taxi.jpg'), findsOneWidget);

        health(t).online();
        await t.pumpAndSettle();
        expect(api.queuedUploads.single.path, '/transactions/tx-1/attachments');
        expect(find.byKey(const Key('sync-chip-pending')), findsNothing);
      },
    );

    testWidgets('V29: offline: kept on the phone without trying to upload', (
      t,
    ) async {
      final api = FakeAttachmentsApi();
      await pumpSection(
        t,
        api: api,
        start: Reachability.offline,
        pick: PickedReceipt(name: 'r.pdf', bytes: pdfBytes),
      );
      await openPicker(t);
      await t.tap(find.byKey(const Key('pick-pdf')));
      await t.pumpAndSettle();
      expect(api.uploads, 0);
      expect(find.byKey(const Key('sync-chip-pending')), findsOneWidget);
    });

    testWidgets(
      'V29: a record only on this phone: its receipts wait, no server list asked',
      (t) async {
        final api = FakeAttachmentsApi();
        await pumpSection(
          t,
          api: api,
          parent: const TransactionParent(
            'local-00000000-0000-4000-8000-000000000001',
          ),
          pick: PickedReceipt(name: 'r.jpg', bytes: jpgBytes),
        );
        expect(find.byKey(const Key('attachments-none')), findsOneWidget);
        await openPicker(t);
        await t.tap(find.byKey(const Key('pick-gallery')));
        await t.pumpAndSettle();
        expect(api.uploads, 0); // waits for its record to reach the server
        expect(find.byKey(const Key('sync-chip-pending')), findsOneWidget);
      },
    );

    testWidgets('server 413 / 415 get the clear messages', (t) async {
      final api = FakeAttachmentsApi()
        ..failNext.addAll([tooBigError, wrongTypeError]);
      await pumpSection(
        t,
        api: api,
        pick: PickedReceipt(name: 'r.jpg', bytes: jpgBytes),
      );
      await openPicker(t);
      await t.tap(find.byKey(const Key('pick-gallery')));
      await t.pumpAndSettle();
      expect(find.textContaining('larger than 10 MB'), findsOneWidget);
      await t.tap(find.byKey(const Key('upload-retry')));
      await t.pumpAndSettle();
      expect(find.textContaining('Only JPG, PNG or PDF'), findsOneWidget);
    });

    testWidgets('a wrong type is refused on the phone, before any upload', (
      t,
    ) async {
      final (api, _) = await pumpSection(
        t,
        pick: PickedReceipt(
          name: 'notes.jpg',
          bytes: Uint8List.fromList('text'.codeUnits),
        ),
      );
      await openPicker(t);
      await t.tap(find.byKey(const Key('pick-gallery')));
      await t.pumpAndSettle();
      expect(
        find.text('Only JPG, PNG or PDF files can be attached.'),
        findsOneWidget,
      );
      expect(api.uploads, 0);
    });

    testWidgets('a file over 10 MB is refused on the phone', (t) async {
      final (api, _) = await pumpSection(
        t,
        pick: PickedReceipt(
          name: 'scan.pdf',
          bytes: Uint8List(0),
          knownSize: maxReceiptBytes + 1,
        ),
      );
      await openPicker(t);
      await t.tap(find.byKey(const Key('pick-pdf')));
      await t.pumpAndSettle();
      expect(find.textContaining('larger than 10 MB'), findsOneWidget);
      expect(api.uploads, 0);
    });

    testWidgets('camera permission denied: clear message, nothing breaks', (
      t,
    ) async {
      final (api, _) = await pumpSection(
        t,
        pickError: const ReceiptPermissionDenied(ReceiptSource.camera),
      );
      await openPicker(t);
      await t.tap(find.byKey(const Key('pick-camera')));
      await t.pumpAndSettle();
      expect(find.textContaining('Camera access is off'), findsOneWidget);
      expect(api.uploads, 0);
      expect(find.byKey(const Key('attachments-add')), findsOneWidget);
    });

    testWidgets('photo permission denied has its own message', (t) async {
      await pumpSection(
        t,
        pickError: const ReceiptPermissionDenied(ReceiptSource.gallery),
      );
      await openPicker(t);
      await t.tap(find.byKey(const Key('pick-gallery')));
      await t.pumpAndSettle();
      expect(find.textContaining('Photo access is off'), findsOneWidget);
    });
  });

  group('add-only on Done', () {
    testWidgets('Draft: a receipt can be removed after confirming', (t) async {
      final (api, _) = await pumpSection(
        t,
        existing: [attachmentJson(canDelete: true)],
      );
      expect(find.byKey(const Key('attachments-add-only')), findsNothing);
      await t.tap(find.byKey(const Key('remove-att-1')));
      await t.pumpAndSettle();
      expect(find.text('Remove this receipt?'), findsOneWidget);
      await t.tap(find.text('Remove').last);
      await t.pumpAndSettle();
      expect(api.deleted, ['att-1']);
      expect(find.byKey(const Key('attachment-att-1')), findsNothing);
    });

    testWidgets('Done: no remove button, add still offered, note shown', (
      t,
    ) async {
      await pumpSection(
        t,
        existing: [attachmentJson(canDelete: false)],
        addOnly: true,
      );
      expect(find.byKey(const Key('attachment-att-1')), findsOneWidget);
      expect(find.byKey(const Key('remove-att-1')), findsNothing);
      expect(find.byKey(const Key('attachments-add')), findsOneWidget);
      expect(find.byKey(const Key('attachments-add-only')), findsOneWidget);
    });

    testWidgets('exchange payment proof sheet is add-only', (t) async {
      final api = FakeAttachmentsApi(
        files: {
          const ExchangePaymentParent('pay-1'): [
            Attachment.fromJson(
              attachmentJson(
                id: 'p1',
                mimeType: 'application/pdf',
                fileName: 'transfer.pdf',
                canDelete: false,
              ),
            ),
          ],
        },
      );
      await t.pumpWidget(
        ProviderScope(
          overrides: [
            currentUserProvider.overrideWithValue(fm),
            attachmentsApiProvider.overrideWithValue(api),
          ],
          child: wrap(const PaymentProofSheet(paymentId: 'pay-1')),
        ),
      );
      await t.pumpAndSettle();
      expect(find.text('Payment proof'), findsOneWidget);
      expect(find.byKey(const Key('attachment-p1')), findsOneWidget);
      expect(find.byKey(const Key('remove-p1')), findsNothing);
    });
  });

  group('viewer', () {
    testWidgets(
      'tapping an image opens the full-screen viewer with a signed URL',
      (t) async {
        final (api, _) = await pumpSection(t, existing: [attachmentJson()]);
        await t.tap(find.bySemanticsLabel(RegExp('^Open IMG_')));
        await t.pumpAndSettle();
        expect(find.byType(ImageViewerScreen), findsOneWidget);
        expect(find.byType(InteractiveViewer), findsOneWidget);
        // One URL for the thumbnail, one fresh one for the viewer: each made per request.
        expect(api.urlRequests, ['att-1', 'att-1']);
      },
    );
  });
}

class TestHealth extends NetworkHealthMonitor {
  TestHealth(this.start);
  final Reachability start;
  @override
  NetworkHealth build() => NetworkHealth(start);
  void online() => state = const NetworkHealth(Reachability.online);

  // No retry timers in widget tests.
  @override
  void reportUnreachable() =>
      state = const NetworkHealth(Reachability.serverUnreachable);
}

TestHealth health(WidgetTester t) =>
    ProviderScope.containerOf(t.element(find.byType(AttachmentsSection)))
            .read(networkHealthProvider.notifier)
        as TestHealth;
