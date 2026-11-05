import 'package:finbardo/core/api/page.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  String id(Map<String, dynamic> j) => j['id'] as String;

  test('cursor shape', () {
    final p = PageResult.fromJson({
      'items': [
        {'id': 'a'},
      ],
      'nextCursor': 'abc',
    }, id);
    expect(p.items, ['a']);
    expect(p.next, 'abc');
    expect(
      PageResult.fromJson({'items': <dynamic>[], 'nextCursor': null}, id).next,
      isNull,
    );
  });

  test('page shape', () {
    expect(
      PageResult.fromJson({
        'items': [
          {'id': 'a'},
        ],
        'page': 1,
        'pageSize': 1,
        'total': 3,
      }, id).next,
      2,
    );
    expect(
      PageResult.fromJson({
        'items': [
          {'id': 'a'},
        ],
        'page': 3,
        'pageSize': 1,
        'total': 3,
      }, id).next,
      isNull,
    );
  });
}
