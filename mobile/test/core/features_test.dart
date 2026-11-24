import 'package:finbardo/core/config/features.dart';
import 'package:finbardo/core/router/routes.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Features (VP decisions V2-V4)', () {
    test('defaults are the VP choice: Reconcile and Petty Cash deposits hidden, '
        'giving money to a member on (V39)', () {
      final c = ProviderContainer();
      addTearDown(c.dispose);
      final f = c.read(featuresProvider);
      expect(f.reconciliation, isFalse);
      expect(f.advances, isTrue);
      expect(f.pettyCashDepositWithdrawal, isFalse);
      // V5 (Q6 still open): exchange payments shown in Transactions by default.
      expect(f.exchangeInTransactions, isTrue);
    });

    test('flags off: hidden routes redirect to Treasury', () {
      const off = Features(advances: false);
      for (final r in [
        Routes.reconciliations,
        Routes.reconciliationNew,
        Routes.reconciliation('r1'),
        Routes.treasuryOperation('advance'),
      ]) {
        expect(featureRedirect(off, r), Routes.treasury, reason: r);
      }
    });

    test('flags off: returning an advance and other routes stay open', () {
      const off = Features();
      for (final r in [
        Routes.treasuryOperation('advanceReturn'),
        Routes.treasuryOperation('deposit'),
        Routes.treasury,
        Routes.dashboard,
      ]) {
        expect(featureRedirect(off, r), isNull, reason: r);
      }
    });

    test('flags on: nothing redirects', () {
      for (final r in [
        Routes.reconciliationNew,
        Routes.treasuryOperation('advance'),
      ]) {
        expect(featureRedirect(Features.all, r), isNull, reason: r);
      }
    });
  });
}
