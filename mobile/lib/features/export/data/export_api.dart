import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/api/api_client.dart';
import '../../../core/api/providers.dart';
import '../../transactions/domain/dates.dart';
import '../domain/export_request.dart';

/// Downloads the Excel file and hands it to the phone's share sheet (pick Gmail or any
/// mail app: the file is already attached). Tests replace it with a fake.
class ExportApi {
  ExportApi(this._dio);
  final Dio _dio;

  Future<(Uint8List, String)> download(ExportRequest r) => guardApi(() async {
    final res = await _dio.get<List<int>>(
      '/exports/xlsx',
      queryParameters: r.toQuery(),
      options: Options(
        responseType: ResponseType.bytes,
        receiveTimeout: const Duration(minutes: 2),
      ),
    );
    final name =
        RegExp(r'filename="([^"]+)"')
            .firstMatch(res.headers.value('content-disposition') ?? '')
            ?.group(1) ??
        'Lucky7-export-${toApiDate(r.from)}-to-${toApiDate(r.to)}.xlsx';
    return (Uint8List.fromList(res.data!), name);
  });

  Future<void> share(Uint8List bytes, String fileName, String subject) async {
    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/$fileName');
    await file.writeAsBytes(bytes, flush: true);
    await SharePlus.instance.share(
      ShareParams(
        subject: subject,
        title: subject,
        text: subject,
        files: [
          XFile(
            file.path,
            mimeType: 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
          ),
        ],
      ),
    );
  }
}

final exportApiProvider = Provider<ExportApi>(
  (ref) => ExportApi(ref.watch(dioProvider)),
);
