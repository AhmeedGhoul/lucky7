import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Money must never be a double. This scans the code that handles money and API data
/// (money helpers, API layer, every feature's data/domain layer) and fails on any
/// `double`, `num` or `.toDouble()`. UI code may use doubles for sizes, so it isn't scanned.
void main() {
  test('no double/num in money, API, data and domain code', () {
    final roots = [
      Directory('lib/core/money'),
      Directory('lib/core/api'),
      ...Directory('lib/features').listSync().whereType<Directory>().expand(
        (f) => [Directory('${f.path}/data'), Directory('${f.path}/domain')],
      ),
    ].where((d) => d.existsSync());

    final banned = RegExp(
      r'\bdouble\b|\bnum\b|\.toDouble\(\)|double\.parse|num\.parse',
    );
    final offenders = <String>[];
    for (final dir in roots) {
      for (final file
          in dir
              .listSync(recursive: true)
              .whereType<File>()
              .where((f) => f.path.endsWith('.dart'))) {
        final lines = file.readAsLinesSync();
        for (var i = 0; i < lines.length; i++) {
          final code = lines[i].split('//').first;
          if (banned.hasMatch(code)) {
            offenders.add('${file.path}:${i + 1}: ${lines[i].trim()}');
          }
        }
      }
    }
    expect(
      offenders,
      isEmpty,
      reason: 'Use Decimal for money:\n${offenders.join('\n')}',
    );
  });
}
