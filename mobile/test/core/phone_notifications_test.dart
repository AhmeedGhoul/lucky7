import 'package:finbardo/core/push/phone_notifications.dart';
import 'package:finbardo/features/notifications/notifications.dart';
import 'package:flutter_test/flutter_test.dart';

AppNotification n(String id, String severity) => AppNotification(
  id: id,
  kind: 'K',
  severity: severity,
  title: 'T $id',
  body: 'B',
  target: const {'screen': 'todos'},
);

void main() {
  group('phone notifications (V24)', () {
    test('only new alerts and warnings pop up; info stays in the bell', () {
      final items = [n('a', 'alert'), n('w', 'warning'), n('i', 'info')];
      expect(toAnnounce(items, {}).map((x) => x.id), ['a', 'w']);
      expect(toAnnounce(items, {'a'}).map((x) => x.id), ['w']);
      expect(toAnnounce(items, {'a', 'w'}), isEmpty);
    });

    test('a stable phone id per notification', () {
      expect(phoneIdOf('nc-overdue-2026-10'), phoneIdOf('nc-overdue-2026-10'));
      expect(
        phoneIdOf('nc-overdue-2026-10'),
        isNot(phoneIdOf('nc-overdue-2026-09')),
      );
      expect(phoneIdOf('x' * 500), lessThan(0x40000000));
    });

    test('tapping one opens the same screen as in the bell', () {
      expect(n('a', 'alert').route, '/dashboard/todos');
    });

    test('in tests and on unsupported platforms nothing is shown', () async {
      expect(PhoneNotifications.ready, isFalse);
      await const NoPhoneAlerts().announce([n('a', 'alert')]);
    });
  });
}
