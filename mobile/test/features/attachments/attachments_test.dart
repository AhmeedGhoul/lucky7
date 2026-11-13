import 'dart:async';
import 'dart:typed_data';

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
      final api = FakeAttachmentsApi()..failNext.add(networkError);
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
