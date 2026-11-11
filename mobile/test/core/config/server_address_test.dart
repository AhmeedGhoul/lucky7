import 'package:finbardo/core/config/server_address.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('parseServerAddress', () {
    test('adds http:// when missing and drops a trailing slash', () {
      expect(
        parseServerAddress(' 192.168.1.20:3000/ '),
        Uri.parse('http://192.168.1.20:3000'),
      );
    });

    test('keeps https and a path prefix', () {
      expect(
        parseServerAddress('https://api.example.org/finbardo/'),
        Uri.parse('https://api.example.org/finbardo'),
      );
    });

    test('rejects empty, other schemes and junk', () {
      for (final bad in [
        '',
        '   ',
        'ftp://192.168.1.20',
        'http://',
        'http://a/b?x=1',
        'http://user:pw@host',
      ]) {
        expect(parseServerAddress(bad), isNull, reason: bad);
      }
    });
  });

  group('serverAddressProvider', () {
    final fallback = Uri.parse('http://10.0.2.2:3000');
    final saved = Uri.parse('http://192.168.1.20:3000');

    ProviderContainer make({Uri? savedValue, MemoryServerAddressStore? store}) {
      final c = ProviderContainer(
        overrides: [
          defaultServerAddressProvider.overrideWithValue(fallback),
          savedServerAddressProvider.overrideWithValue(savedValue),
          serverAddressStoreProvider.overrideWithValue(
            store ?? MemoryServerAddressStore(),
          ),
        ],
      );
      addTearDown(c.dispose);
      return c;
    }

    test('uses the --dart-define default when nothing is saved', () {
      final c = make();
      expect(c.read(serverAddressProvider).effective, fallback);
      expect(c.read(serverAddressProvider).isCustom, isFalse);
    });

    test('a saved address wins over the default (debug builds)', () {
      final c = make(savedValue: saved);
      expect(c.read(serverAddressProvider).effective, saved);
    });

    test('save persists, reset clears and falls back', () async {
      final store = MemoryServerAddressStore();
      final c = make(store: store);
      await c.read(serverAddressProvider.notifier).save(saved);
      expect(store.value, 'http://192.168.1.20:3000');
      expect(c.read(serverAddressProvider).effective, saved);
      await c.read(serverAddressProvider.notifier).reset();
      expect(store.value, isNull);
      expect(c.read(serverAddressProvider).effective, fallback);
    });

    test('loadSavedServerAddress ignores unparseable stored values', () async {
      expect(
        await loadSavedServerAddress(MemoryServerAddressStore('not a url')),
        isNull,
      );
      expect(
        await loadSavedServerAddress(
          MemoryServerAddressStore('http://192.168.1.20:3000'),
        ),
        saved,
      );
    });
  });
}
