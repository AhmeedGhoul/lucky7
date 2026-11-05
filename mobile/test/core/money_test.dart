import 'package:decimal/decimal.dart';
import 'package:finbardo/core/money/money.dart';
import 'package:finbardo/core/money/money_input_formatter.dart';
import 'package:flutter_test/flutter_test.dart';

Decimal d(String s) => Decimal.parse(s);

void main() {
  group('Money.parse (API strings)', () {
    test('parses exact decimals without float errors', () {
      expect(Money.parse('798.180'), d('798.18'));
      expect(
        Money.parse('0.100') + Money.parse('0.200'),
        d('0.3'),
      ); // 0.1 + 0.2 == 0.3 exactly
      expect(Money.parse('-12.500'), d('-12.5'));
      expect(Money.parse('10152'), d('10152'));
    });

    test(
      'rejects non-strings, numbers, exponents and more than 3 decimals',
      () {
        for (final bad in <Object?>[
          798.18,
          798,
          null,
          '1e3',
          '1.2345',
          'abc',
          '',
          ' 1.000',
          '1,000',
        ]) {
          expect(() => Money.parse(bad), throwsFormatException, reason: '$bad');
        }
      },
    );
  });

  group('Money.toApi', () {
    test('always 3 decimals', () {
      expect(Money.toApi(d('798.18')), '798.180');
      expect(Money.toApi(d('5')), '5.000');
      expect(Money.toApi(d('0.001')), '0.001');
    });
  });

  group('Money.format', () {
    test('TND, 3 decimals, grouped thousands', () {
      expect(Money.format(d('1234567.5')), '1 234 567.500 TND');
      expect(Money.format(d('0')), '0.000 TND');
      expect(Money.format(d('999.999'), withCurrency: false), '999.999');
    });

    test('signs: minus always, plus only when signed', () {
      expect(Money.format(d('-12.5')), '−12.500 TND');
      expect(Money.format(d('12.5'), signed: true), '+12.500 TND');
      expect(Money.format(d('12.5')), '12.500 TND');
      expect(Money.format(d('0'), signed: true), '0.000 TND');
    });
  });

  group('Money.tryParseInput (what users type)', () {
    test('accepts comma or dot, spaces as thousands', () {
      expect(Money.tryParseInput('12,5'), d('12.5'));
      expect(Money.tryParseInput('1 250.750'), d('1250.75'));
      expect(Money.tryParseInput('7.'), d('7'));
    });

    test('rejects invalid input', () {
      for (final bad in ['', 'abc', '1.2345', '-5', '1.2.3', '1e2']) {
        expect(Money.tryParseInput(bad), isNull, reason: bad);
      }
    });
  });

  group('MoneyInputFormatter', () {
    TextEditingValue v(String t) => TextEditingValue(text: t);
    final f = MoneyInputFormatter();
    test('blocks a 4th decimal and letters', () {
      expect(f.formatEditUpdate(v('1.23'), v('1.234')).text, '1.234');
      expect(f.formatEditUpdate(v('1.234'), v('1.2345')).text, '1.234');
      expect(f.formatEditUpdate(v('1'), v('1a')).text, '1');
      expect(f.formatEditUpdate(v('1'), v('1,5')).text, '1,5');
    });
  });
}
