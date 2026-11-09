import 'dart:typed_data';

/// What a receipt hangs off. Treasury movements can be added later as another kind.
sealed class AttachmentParent {
  const AttachmentParent(this.id);
  final String id;

  /// The backend path that lists / receives this record's files.
  String get path;
}

class TransactionParent extends AttachmentParent {
  const TransactionParent(super.id);
  @override
  String get path => '/transactions/$id/attachments';
  @override
  bool operator ==(Object other) =>
      other is TransactionParent && other.id == id;
  @override
  int get hashCode => Object.hash('tx', id);
}

class ExchangePaymentParent extends AttachmentParent {
  const ExchangePaymentParent(super.id);
  @override
  String get path => '/exchange/payments/$id/attachments';
  @override
  bool operator ==(Object other) =>
      other is ExchangePaymentParent && other.id == id;
  @override
  int get hashCode => Object.hash('xp', id);
}

/// A stored receipt (metadata only; the file itself is fetched with a signed URL).
class Attachment {
  const Attachment({
    required this.id,
    required this.fileName,
    required this.mimeType,
    required this.sizeBytes,
    required this.createdAt,
    required this.uploadedBy,
    required this.canDelete,
  });

  factory Attachment.fromJson(Map<String, dynamic> j) => Attachment(
    id: j['id'] as String,
    fileName: j['fileName'] as String,
    mimeType: j['mimeType'] as String,
    sizeBytes: j['sizeBytes'] as int,
    createdAt: DateTime.parse(j['createdAt'] as String),
    uploadedBy:
        ((j['uploadedBy'] as Map<String, dynamic>?)?['fullName'] as String?) ??
        '',
    canDelete: j['canDelete'] as bool? ?? false,
  );

  final String id;
  final String fileName;
  final String mimeType;
  final int sizeBytes;
  final DateTime createdAt;
  final String uploadedBy;

  /// Draft / Pending only; on Done records proof is add-only. The backend re-checks.
  final bool canDelete;

  bool get isImage => mimeType.startsWith('image/');
  bool get isPdf => mimeType == 'application/pdf';
}

/// A signed, short-lived download link (created per request by the backend).
class SignedUrl {
  const SignedUrl(this.url, this.expiresAt);
  final Uri url;
  final DateTime expiresAt;
}

/// Decision A17: JPG, PNG or PDF, at most 10 MB.
const maxReceiptBytes = 10 * 1024 * 1024;

enum ReceiptType {
  jpeg('image/jpeg'),
  png('image/png'),
  pdf('application/pdf');

  const ReceiptType(this.mime);
  final String mime;
}

/// The file's real type from its first bytes (same rule as the backend). Null = not allowed.
ReceiptType? detectReceiptType(Uint8List b) {
  bool starts(List<int> sig) {
    if (b.length < sig.length) return false;
    for (var i = 0; i < sig.length; i++) {
      if (b[i] != sig[i]) return false;
    }
    return true;
  }

  if (starts(const [0xff, 0xd8, 0xff])) return ReceiptType.jpeg;
  if (starts(const [0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a])) {
    return ReceiptType.png;
  }
  if (starts(const [0x25, 0x50, 0x44, 0x46, 0x2d])) return ReceiptType.pdf;
  return null;
}

/// A file picked on the phone, ready to upload.
class PickedReceipt {
  const PickedReceipt({
    required this.name,
    required this.bytes,
    this.knownSize,
  });
  final String name;
  final Uint8List bytes;

  /// Set (with empty [bytes]) when a file was too big to read into memory.
  final int? knownSize;

  int get size => knownSize ?? bytes.length;

  ReceiptType? get type => detectReceiptType(bytes);
}

/// Why a picked file can't be sent. Checked on the phone first, so the user knows at once.
enum ReceiptProblem { wrongType, tooBig }

ReceiptProblem? checkReceipt(PickedReceipt r) {
  if (r.size > maxReceiptBytes) return ReceiptProblem.tooBig;
  if (r.type == null) return ReceiptProblem.wrongType;
  return null;
}
