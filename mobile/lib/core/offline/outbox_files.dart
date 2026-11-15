import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// V29: the files (receipts) waiting in the outbox, kept in the app's private folder until the
/// server has them. Deleted once sent, discarded, or at sign-out.
abstract class OutboxFiles {
  /// Keeps [bytes] for the change [entryId]; returns where.
  Future<String> save(String entryId, Uint8List bytes, String fileName);
  Future<Uint8List> read(String path);
  Future<void> delete(String path);

  /// Sign-out: every kept file.
  Future<void> clear();
}

class DiskOutboxFiles implements OutboxFiles {
  const DiskOutboxFiles();

  Future<Directory> _dir() async {
    final d = Directory(
      p.join((await getApplicationSupportDirectory()).path, 'outbox_files'),
    );
    if (!d.existsSync()) await d.create(recursive: true);
    return d;
  }

  @override
  Future<String> save(String entryId, Uint8List bytes, String fileName) async {
    final ext = p.extension(fileName).toLowerCase();
    final f = File(p.join((await _dir()).path, '$entryId$ext'));
    await f.writeAsBytes(bytes, flush: true);
    return f.path;
  }

  @override
  Future<Uint8List> read(String path) => File(path).readAsBytes();

  @override
  Future<void> delete(String path) async {
    final f = File(path);
    if (f.existsSync()) await f.delete();
  }

  @override
  Future<void> clear() async {
    final d = await _dir();
    if (d.existsSync()) await d.delete(recursive: true);
  }
}

class MemoryOutboxFiles implements OutboxFiles {
  final files = <String, Uint8List>{};

  @override
  Future<String> save(String entryId, Uint8List bytes, String fileName) async {
    final path = 'mem/$entryId-$fileName';
    files[path] = bytes;
    return path;
  }

  @override
  Future<Uint8List> read(String path) async =>
      files[path] ?? (throw FileSystemException('gone', path));

  @override
  Future<void> delete(String path) async => files.remove(path);

  @override
  Future<void> clear() async => files.clear();
}

final outboxFilesProvider = Provider<OutboxFiles>(
  (ref) => const DiskOutboxFiles(),
);
