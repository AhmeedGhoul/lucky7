// V41: the credits page: the VP Finance leads the department; rolling the dice 7 times is a Lucky 7.
import 'package:finbardo/features/profile/presentation/credits_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers.dart';

void main() {
  testWidgets(
    'VP Finance first, then the Finance Manager and the Support Team',
    (t) async {
      t.view.physicalSize = const Size(900, 6000);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      await t.pumpWidget(wrap(const CreditsScreen()));
      await t.pump();
      final vp = t.getTopLeft(find.text('Ahmed Ghoul')).dy;
      final fm = t.getTopLeft(find.text('Yassine Tmimi')).dy;
      expect(vp, lessThan(fm));
      for (final n in [
        'Taycir Mnasri',
        'Koussay Boussora',
        'Rayen Ouerghi',
        'Selima Belrahel',
        'Sourour Rebai',
      ]) {
        expect(t.getTopLeft(find.text(n)).dy, greaterThan(fm), reason: n);
      }
      expect(find.text('Emna Ben Fadhel'), findsOneWidget);
      expect(find.text('Marwen Jemai'), findsOneWidget);
    },
  );

  testWidgets('Easter egg: the seventh roll is a Lucky 7', (t) async {
    t.view.physicalSize = const Size(900, 2000);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(wrap(const CreditsScreen()));
    await t.pump();
    for (var i = 0; i < 6; i++) {
      await t.tap(find.byKey(const Key('credits-dice')));
      await t.pump(const Duration(milliseconds: 700));
    }
    expect(find.byKey(const Key('credits-jackpot')), findsNothing);
    await t.tap(find.byKey(const Key('credits-dice')));
    await t.pump(const Duration(milliseconds: 700));
    await t.pump(const Duration(milliseconds: 300));
    expect(find.text('You rolled a Lucky 7!'), findsOneWidget);
    await t.tap(find.text('Collect'));
    await t.pump(const Duration(seconds: 2));
  });
}
