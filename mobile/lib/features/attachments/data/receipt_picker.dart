import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../domain/attachment.dart';

enum ReceiptSource { camera, gallery, pdf }

/// The user refused camera / photo access (now or "don't ask again").
class ReceiptPermissionDenied implements Exception {
  const ReceiptPermissionDenied(this.source);
  final ReceiptSource source;
}

/// Gets a receipt from the camera, the gallery or the files app. Null = the user cancelled.
abstract class ReceiptPicker {
  Future<PickedReceipt?> pick(ReceiptSource source);
}

/// Photo compression: long side ≤ 2048 px at JPEG quality 80. Text on a receipt stays sharp,
/// and a 4–8 MB camera photo usually becomes 300–800 KB.
const photoMaxSide = 2048.0;
const photoQuality = 80;

/// The real pickers: image_picker (camera + gallery, compresses) and file_picker (PDF).
/// Both use the system pickers, so no storage permission is needed on Android.
class DeviceReceiptPicker implements ReceiptPicker {
  DeviceReceiptPicker({ImagePicker? images})
    : _images = images ?? ImagePicker();
  final ImagePicker _images;

  @override
  Future<PickedReceipt?> pick(ReceiptSource source) async {
    try {
      switch (source) {
        case ReceiptSource.camera:
        case ReceiptSource.gallery:
          final x = await _images.pickImage(
            source: source == ReceiptSource.camera
                ? ImageSource.camera
                : ImageSource.gallery,
            maxWidth: photoMaxSide,
            maxHeight: photoMaxSide,
            imageQuality: photoQuality,
            requestFullMetadata:
                false, // no location/EXIF permission prompt on iOS
          );
          if (x == null) return null;
          return PickedReceipt(name: x.name, bytes: await x.readAsBytes());
        case ReceiptSource.pdf:
          final files = await FilePicker.pickFiles(
            type: FileType.custom,
            allowedExtensions: const ['pdf'],
          );
          if (files.isEmpty) return null;
          final f = files.first;
          // Refuse before reading a huge file into memory.
          final size = await f.length();
          if (size != null && size > maxReceiptBytes) {
            return PickedReceipt(
              name: f.name,
              bytes: Uint8List(0),
              knownSize: size,
            );
          }
          return PickedReceipt(name: f.name, bytes: await f.readAsBytes());
      }
    } on PlatformException catch (e) {
      if (_deniedCodes.contains(e.code)) throw ReceiptPermissionDenied(source);
      rethrow;
    }
  }

  static const _deniedCodes = {
    'camera_access_denied',
    'photo_access_denied',
    'read_external_storage_denied',
  };
}

final receiptPickerProvider = Provider<ReceiptPicker>(
  (ref) => DeviceReceiptPicker(),
);
