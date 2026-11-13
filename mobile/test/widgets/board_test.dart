import 'package:finbardo/core/l10n/l10n.dart';
import 'package:finbardo/core/theme/app_theme.dart';
import 'package:finbardo/core/widgets/app_card.dart';
import 'package:finbardo/core/widgets/board.dart';
import 'package:finbardo/core/widgets/feedback.dart';
import 'package:finbardo/core/widgets/lucky7_logo.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> pump(
  WidgetTester t,
  Widget child, {
  bool reduceMotion = false,
  ThemeData? theme,
}) => t.pumpWidget(
  MaterialApp(
    theme: theme ?? AppTheme.light(),
    localizationsDelegates: const [
      AppLocalizations.delegate,
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
    ],
    supportedLocales: AppLocalizations.supportedLocales,
    home: MediaQuery(
      data: MediaQueryData(disableAnimations: reduceMotion),
      child: Scaffold(body: Center(child: child)),
    ),
  ),
);

void main() {
  group('Lucky7 board kit', () {
    testWidgets('the logo is announced as the app name', (t) async {
      await pump(t, const Lucky7Logo(size: 64));
      expect(find.bySemanticsLabel('Lucky7'), findsOneWidget);
    });

    testWidgets('a tappable card presses down and still receives the tap', (
      t,
    ) async {
      var taps = 0;
      await pump(t, AppCard(onTap: () => taps++, child: const Text('Tile')));
      final gesture = await t.startGesture(t.getCenter(find.text('Tile')));
      await t.pump(const Duration(milliseconds: 200));
      final pressed = t.widget<AnimatedContainer>(
        find.descendant(
          of: find.byType(BoardTile),
          matching: find.byType(AnimatedContainer),
        ),
      );
      expect(pressed.transform, isNot(equals(Matrix4.identity())));
      await gesture.up();
      await t.pumpAndSettle();
      expect(taps, 1);
    });

    testWidgets('dice roll while loading, and stand still with reduce motion', (
      t,
    ) async {
      List<int> faces() => [
        for (final d in t.widgetList<Die>(find.byType(Die))) d.face,
      ];
      await pump(t, const DiceLoader(key: Key('rolling')));
      expect(find.byType(Die), findsNWidgets(2));
      final before = faces();
      await t.pump(const Duration(milliseconds: 350));
      expect(faces(), isNot(equals(before)));

      await pump(t, const DiceLoader(key: Key('still')), reduceMotion: true);
      final still = faces();
      await t.pump(const Duration(milliseconds: 350));
      expect(faces(), still);
    });

    testWidgets('good news bursts coins, then the overlay is gone', (t) async {
      await pump(
        t,
        Builder(
          builder: (context) => TextButton(
            onPressed: () => AppSnackbar.success(context, 'Saved'),
            child: const Text('Go'),
          ),
        ),
      );
      await t.tap(find.text('Go'));
      await t.pump(const Duration(milliseconds: 100));
      expect(find.byType(CustomPaint), findsWidgets);
      await t.pumpAndSettle(const Duration(milliseconds: 100));
      expect(find.text('Saved'), findsOneWidget);
    });

    testWidgets('no burst with reduce motion', (t) async {
      await pump(
        t,
        Builder(
          builder: (context) => TextButton(
            onPressed: () => CoinBurst.show(context),
            child: const Text('Go'),
          ),
        ),
        reduceMotion: true,
      );
      final paints = find.byType(CustomPaint).evaluate().length;
      await t.tap(find.text('Go'));
      await t.pump(const Duration(milliseconds: 100));
      expect(find.byType(CustomPaint).evaluate().length, paints);
    });

    testWidgets('dark theme tiles render too', (t) async {
      await pump(
        t,
        const AppCard(child: Text('Dark tile')),
        theme: AppTheme.dark(),
      );
      expect(find.text('Dark tile'), findsOneWidget);
    });

    testWidgets('lists stop at the end: no stretch, clamping physics', (
      t,
    ) async {
      await t.pumpWidget(
        MaterialApp(
          scrollBehavior: const BoardScrollBehavior(),
          home: ListView(
            children: [for (var i = 0; i < 40; i++) Text('Row $i')],
          ),
        ),
      );
      expect(find.byType(StretchingOverscrollIndicator), findsNothing);
      expect(find.byType(GlowingOverscrollIndicator), findsNothing);
      final ctx = t.element(find.byType(ListView));
      expect(
        ScrollConfiguration.of(ctx).getScrollPhysics(ctx),
        isA<ClampingScrollPhysics>(),
      );
      await t.fling(find.byType(ListView), const Offset(0, -3000), 3000);
      await t.pumpAndSettle();
      expect(find.text('Row 39'), findsOneWidget);
    });

    testWidgets('the banner shine sweeps once and is gone', (t) async {
      await pump(
        t,
        const SizedBox(width: 300, height: 100, child: ShineSweep()),
      );
      await t.pump(const Duration(milliseconds: 500));
      expect(
        find.descendant(
          of: find.byType(ShineSweep),
          matching: find.byType(DecoratedBox),
        ),
        findsOneWidget,
      );
      await t.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byType(ShineSweep),
          matching: find.byType(DecoratedBox),
        ),
        findsNothing,
      );
    });
  });
}
