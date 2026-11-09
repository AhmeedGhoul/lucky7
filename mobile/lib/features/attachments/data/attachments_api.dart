import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart';
import '../../../core/api/providers.dart';
import '../domain/attachment.dart';

/// Receipts / proof on the backend (R3). Tests replace it with a fake.
class AttachmentsApi {
  AttachmentsApi(this._dio);
  final Dio _dio;

  Future<List<Attachment>> list(AttachmentParent parent) => guardApi(() async {
    final res = await _dio.get<List<dynamic>>(parent.path);
    return [
      for (final j in res.data!) Attachment.fromJson(j as Map<String, dynamic>),
    ];
  });

  /// Multipart upload; [onProgress] gets the bytes sent so far and the total.
  Future<Attachment> upload(
    AttachmentParent parent,
    PickedReceipt file, {
    void Function(int sent, int total)? onProgress,
    CancelToken? cancelToken,
  }) => guardApi(() async {
    final type = file.type;
    final form = FormData.fromMap({
      'file': MultipartFile.fromBytes(
        file.bytes,
        filename: file.name,
        contentType: type == null ? null : DioMediaType.parse(type.mime),
      ),
    });
    final res = await _dio.post<Map<String, dynamic>>(
      parent.path,
      data: form,
      cancelToken: cancelToken,
      // Uploads on mobile data can be slow: give them more time than normal calls.
      options: Options(sendTimeout: const Duration(minutes: 2)),
      onSendProgress: (sent, total) {
        if (total > 0) onProgress?.call(sent, total);
      },
    );
    return Attachment.fromJson(res.data!);
  });

  Future<SignedUrl> downloadUrl(String attachmentId) => guardApi(() async {
    final res = await _dio.get<Map<String, dynamic>>(
      '/attachments/$attachmentId/url',
    );
    final j = res.data!;
    return SignedUrl(
      Uri.parse(j['url'] as String),
      DateTime.parse(j['expiresAt'] as String),
    );
  });

  Future<void> delete(String attachmentId) => guardApi(() async {
    await _dio.delete<void>('/attachments/$attachmentId');
  });
}

final attachmentsApiProvider = Provider<AttachmentsApi>(
  (ref) => AttachmentsApi(ref.watch(dioProvider)),
);

/// The files of one record. Invalidate after an upload or delete.
final attachmentsProvider = FutureProvider.autoDispose
    .family<List<Attachment>, AttachmentParent>(
      (ref, parent) => ref.watch(attachmentsApiProvider).list(parent),
    );
