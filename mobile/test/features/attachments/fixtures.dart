import 'dart:async';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:finbardo/core/offline/outbox.dart';
import 'package:finbardo/core/api/app_exception.dart';
import 'package:finbardo/features/attachments/data/attachments_api.dart';
import 'package:finbardo/features/attachments/data/receipt_picker.dart';
import 'package:finbardo/features/attachments/domain/attachment.dart';

final jpgBytes = Uint8List.fromList([0xff, 0xd8, 0xff, 0xe0, 1, 2, 3]);
final pdfBytes = Uint8List.fromList('%PDF-1.7 receipt'.codeUnits);

Map<String, dynamic> attachmentJson({
  String id = 'att-1',
  String fileName =
      'IMG_20261108_093015_receipt_from_office_supplies_store.jpg',
  String mimeType = 'image/jpeg',
  bool canDelete = true,
}) => {
  'id': id,
  'fileName': fileName,
  'mimeType': mimeType,
  'sizeBytes': 512000,
  'createdAt': '2026-11-08T09:30:15.000Z',
  'uploadedBy': {'id': 'u1', 'fullName': 'Youssef Trabelsi'},
  'canDelete': canDelete,
};

/// In-memory attachments backend. [uploadGate] lets a test hold an upload mid-way.
class FakeAttachmentsApi implements AttachmentsApi {
  FakeAttachmentsApi({Map<AttachmentParent, List<Attachment>>? files})
    : files = files ?? {};

  final Map<AttachmentParent, List<Attachment>> files;
  final List<String> deleted = [];
  final List<String> urlRequests = [];
  int uploads = 0;

  /// The next uploads fail with these errors, in order.
  final List<Object> failNext = [];

  /// When set, an upload reports 40% and waits for it.
  Completer<void>? uploadGate;

  /// V29: receipts sent by the outbox (kept on the phone first).
  final queuedUploads = <OutboxEntry>[];

  /// The outbox's sender for receipts: answers like the upload endpoint.
  Future<Map<String, dynamic>?> send(OutboxEntry e) async {
    uploads++;
    queuedUploads.add(e);
    if (failNext.isNotEmpty) throw failNext.removeAt(0);
    final parts = e.path.split('/');
    final parent = parts[1] == 'transactions'
        ? TransactionParent(parts[2]) as AttachmentParent
        : ExchangePaymentParent(parts[3]);
    final file = e.body![outboxFileKey] as Map<String, dynamic>;
    final j = attachmentJson(
      id: 'up-$uploads',
      fileName: file['name'] as String,
      mimeType: file['mime'] as String? ?? 'image/jpeg',
      canDelete: parent is TransactionParent,
    );
    (files[parent] ??= []).add(Attachment.fromJson(j));
    return j;
  }

  @override
  Future<List<Attachment>> list(AttachmentParent parent) async =>
      List.of(files[parent] ?? const []);

  @override
  Future<Attachment> upload(
    AttachmentParent parent,
    PickedReceipt file, {
    void Function(int sent, int total)? onProgress,
    CancelToken? cancelToken,
  }) async {
    uploads++;
    onProgress?.call(40, 100);
    if (uploadGate != null) await uploadGate!.future;
    if (failNext.isNotEmpty) throw failNext.removeAt(0);
    onProgress?.call(100, 100);
    final a = Attachment.fromJson(
      attachmentJson(
        id: 'up-$uploads',
        fileName: file.name,
        mimeType: file.type?.mime ?? 'image/jpeg',
        canDelete: parent is TransactionParent,
      ),
    );
    (files[parent] ??= []).add(a);
    return a;
  }

  @override
  Future<SignedUrl> downloadUrl(String attachmentId) async {
    urlRequests.add(attachmentId);
    return SignedUrl(
      Uri.parse(
        'https://storage.test/attachments/$attachmentId?X-Amz-Signature=x',
      ),
      DateTime(2030),
    );
  }

  @override
  Future<void> delete(String attachmentId) async {
    deleted.add(attachmentId);
    for (final l in files.values) {
      l.removeWhere((a) => a.id == attachmentId);
    }
  }
}

/// Returns [result] (or throws [error]) for any source; records what was asked.
class FakeReceiptPicker implements ReceiptPicker {
  FakeReceiptPicker({this.result, this.error});
  PickedReceipt? result;
  Object? error;
  final List<ReceiptSource> asked = [];

  @override
  Future<PickedReceipt?> pick(ReceiptSource source) async {
    asked.add(source);
    if (error != null) throw error!;
    return result;
  }
}

const tooBigError = AppException(AppErrorKind.unknown, statusCode: 413);
const wrongTypeError = AppException(AppErrorKind.unknown, statusCode: 415);
const networkError = AppException(AppErrorKind.network);
