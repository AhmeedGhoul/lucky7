import 'dart:async';

import 'package:decimal/decimal.dart';
import 'package:finbardo/core/api/app_exception.dart';
import 'package:finbardo/core/widgets/app_button.dart';
import 'package:finbardo/core/widgets/money_text.dart';
import 'package:finbardo/core/widgets/states.dart';
import 'package:finbardo/core/widgets/status_chip.dart';
import 'package:finbardo/core/widgets/app_card.dart';
import 'package:finbardo/core/widgets/board.dart';
import 'package:finbardo/core/widgets/feedback.dart';
import 'package:finbardo/core/widgets/surfaces.dart';
import 'package:finbardo/core/widgets/stagger_in.dart';
import 'package:finbardo/core/widgets/app_navigation_bar.dart';
import 'package:finbardo/core/theme/tokens/hero.dart';
import 'package:finbardo/core/theme/tokens/colors.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers.dart';

void main() {
  group('AppButton', () {
    testWidgets(
      'shows a spinner while the action runs and ignores a second tap',
      (tester) async {
        final done = Completer<void>();
        var taps = 0;
        await tester.pumpWidget(
          wrap(
            AppButton(
              label: 'Save',
              onPressed: () {
                taps++;
                return done.future;
              },
            ),
          ),
        );

        await tester.tap(find.text('Save'));
        await tester.pump();
        expect(find.byType(CircularProgressIndicator), findsOneWidget);
        expect(find.text('Save'), findsNothing);

        await tester.tap(find.byType(FilledButton));
        await tester.pump();
        expect(taps, 1, reason: 'no double submit');

        done.complete();
        await tester.pumpAndSettle();
        expect(find.text('Save'), findsOneWidget);
        expect(find.byType(CircularProgressIndicator), findsNothing);
      },
    );

    testWidgets('null onPressed = disabled', (tester) async {
      await tester.pumpWidget(
        wrap(const AppButton(label: 'Save', onPressed: null)),
      );
      expect(
        tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
        isNull,
      );
    });

    testWidgets('meets the 48dp touch target', (tester) async {
      await tester.pumpWidget(
        wrap(
          Center(
            child: AppButton.text(label: 'Ok', onPressed: () {}),
          ),
        ),
      );
      final size = tester.getSize(find.byType(TextButton));
      expect(size.height, greaterThanOrEqualTo(48));
      expect(size.width, greaterThanOrEqualTo(48));
    });
  });

  group('states', () {
    testWidgets('empty state shows message and action', (tester) async {
      var tapped = false;
      await tester.pumpWidget(
        wrap(
          EmptyState(
            title: 'No people',
            message: 'Add the first one',
            actionLabel: 'Add',
            onAction: () => tapped = true,
          ),
        ),
      );
      expect(find.text('No people'), findsOneWidget);
      expect(find.text('Add the first one'), findsOneWidget);
      await tester.tap(find.text('Add'));
      expect(tapped, isTrue);
    });

    testWidgets('error state shows the backend message and retries', (
      tester,
    ) async {
      var retries = 0;
      await tester.pumpWidget(
        wrap(
          ErrorState(
            error: const AppException(
              AppErrorKind.notFound,
              serverMessage: 'Person not found',
            ),
            onRetry: () => retries++,
          ),
        ),
      );
      expect(find.text('Person not found'), findsOneWidget);
      await tester.tap(find.text('Retry'));
      expect(retries, 1);
    });

    testWidgets('error state falls back to our wording for network errors', (
      tester,
    ) async {
      await tester.pumpWidget(
        wrap(
          ErrorState(
            error: const AppException(AppErrorKind.network),
            onRetry: () {},
          ),
        ),
      );
      expect(find.textContaining("Can't reach the server"), findsOneWidget);
    });
  });

  group('money and status for screen readers', () {
    testWidgets('signed amounts show the sign and read it out', (tester) async {
      await tester.pumpWidget(
        wrap(
          Column(
            children: [
              MoneyText(Decimal.parse('798.18'), signed: true),
              MoneyText(Decimal.parse('-12.5'), signed: true),
            ],
          ),
        ),
      );
      expect(find.text('+798.180 TND'), findsOneWidget);
      expect(find.text('−12.500 TND'), findsOneWidget);
      expect(find.bySemanticsLabel('plus 798.180 dinars'), findsOneWidget);
      expect(find.bySemanticsLabel('minus 12.500 dinars'), findsOneWidget);
    });

    testWidgets('status chip has text and a semantics label', (tester) async {
      await tester.pumpWidget(wrap(const StatusChip(RecordStatus.pending)));
      expect(find.text('Pending'), findsOneWidget);
      expect(find.bySemanticsLabel('Status: Pending'), findsOneWidget);
    });
  });

  testWidgets(
    'error state does not overflow at 200% text scale on a small phone',
    (tester) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(
            size: Size(320, 568),
            textScaler: TextScaler.linear(2),
          ),
          child: wrap(
            ErrorState(
              error: const AppException(AppErrorKind.server),
              onRetry: () {},
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
    },
  );

  group('design system (phase A)', () {
    testWidgets(
      'a tappable card presses down onto its shadow, back on release',
      (tester) async {
        var taps = 0;
        await tester.pumpWidget(
          wrap(AppCard(onTap: () => taps++, child: const Text('Card'))),
        );
        Matrix4? transform() => tester
            .widget<AnimatedContainer>(
              find.descendant(
                of: find.byType(BoardTile),
                matching: find.byType(AnimatedContainer),
              ),
            )
            .transform;
        expect(transform(), Matrix4.identity());
        final g = await tester.startGesture(
          tester.getCenter(find.text('Card')),
        );
        await tester.pump();
        expect(transform(), isNot(Matrix4.identity()));
        await g.up();
        await tester.pumpAndSettle();
        expect(transform(), Matrix4.identity());
        expect(taps, 1);
      },
    );

    testWidgets('no press scale with reduce motion or without onTap', (
      tester,
    ) async {
      await tester.pumpWidget(wrap(const AppCard(child: Text('Static'))));
      expect(find.byType(AnimatedScale), findsNothing);
      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: wrap(AppCard(onTap: () {}, child: const Text('Card'))),
        ),
      );
      expect(find.byType(AnimatedScale), findsNothing);
    });

    testWidgets('status chip is a tonal chip (tint, no outline)', (
      tester,
    ) async {
      await tester.pumpWidget(wrap(const StatusChip(RecordStatus.done)));
      final box =
          tester
                  .widget<Container>(
                    find.descendant(
                      of: find.byType(TonalChip),
                      matching: find.byType(Container),
                    ),
                  )
                  .decoration!
              as BoxDecoration;
      expect(box.border, isNull);
      expect(box.color, isNotNull);
    });

    testWidgets('hero card text follows the selected hero style', (
      tester,
    ) async {
      await tester.pumpWidget(wrap(const HeroCard(child: Text('Total'))));
      final style = DefaultTextStyle.of(tester.element(find.text('Total')));
      expect(
        style.style.color,
        HeroPalette.of(AppColors.light, Brightness.light, appHeroStyle).fg,
      );
      // An explicit style still wins (design-system comparison).
      await tester.pumpWidget(
        wrap(const HeroCard(style: HeroStyle.gradient, child: Text('G'))),
      );
      expect(
        DefaultTextStyle.of(tester.element(find.text('G'))).style.color,
        const Color(0xFFFFFFFF),
      );
    });

    testWidgets('section header is a semantic header with optional action', (
      tester,
    ) async {
      var tapped = false;
      await tester.pumpWidget(
        wrap(
          SectionHeader(
            'Attention',
            actionLabel: 'See all',
            onAction: () => tapped = true,
          ),
        ),
      );
      expect(find.text('Attention'), findsOneWidget);
      await tester.tap(find.text('See all'));
      expect(tapped, isTrue);
    });

    testWidgets('skeleton is static with reduce motion (no shimmer ticker)', (
      tester,
    ) async {
      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: wrap(const SkeletonBox(width: 100)),
        ),
      );
      expect(tester.hasRunningAnimations, isFalse);
    });

    testWidgets('confirm sheet uses the standard sheet layout', (tester) async {
      late BuildContext ctx;
      await tester.pumpWidget(
        wrap(
          Builder(
            builder: (c) {
              ctx = c;
              return const SizedBox();
            },
          ),
        ),
      );
      final result = showConfirmSheet(
        ctx,
        title: 'Reverse?',
        message: 'This cannot be undone.',
        confirmLabel: 'Reverse',
      );
      await tester.pumpAndSettle();
      expect(find.byType(SheetScaffold), findsOneWidget);
      await tester.tap(find.text('Reverse').last);
      await tester.pumpAndSettle();
      expect(await result, isTrue);
    });
  });

  group('motion (phase B2)', () {
    testWidgets(
      'list entrance is skipped with reduce motion and when disabled',
      (tester) async {
        await tester.pumpWidget(
          wrap(const StaggerIn(index: 3, enabled: false, child: Text('Row'))),
        );
        expect(find.byType(Opacity), findsNothing);
        await tester.pumpWidget(
          MediaQuery(
            data: const MediaQueryData(disableAnimations: true),
            child: wrap(
              const StaggerIn(index: 3, enabled: true, child: Text('Row')),
            ),
          ),
        );
        expect(tester.hasRunningAnimations, isFalse);
      },
    );

    testWidgets('nav: selected tab shows the filled icon', (tester) async {
      var selected = 0;
      Widget bar() => wrap(
        StatefulBuilder(
          builder: (context, set) => AppNavigationBar(
            destinations: const [
              AppDestination(
                icon: Icons.home_outlined,
                selectedIcon: Icons.home,
                label: 'Home',
              ),
              AppDestination(
                icon: Icons.people_outline,
                selectedIcon: Icons.people,
                label: 'People',
              ),
            ],
            selectedIndex: selected,
            onSelected: (i) => set(() => selected = i),
          ),
        ),
      );
      await tester.pumpWidget(bar());
      expect(find.byIcon(Icons.home), findsOneWidget);
      expect(find.byIcon(Icons.people_outline), findsOneWidget);
      await tester.tap(find.text('People'));
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.people), findsOneWidget);
      expect(find.byIcon(Icons.home_outlined), findsOneWidget);
    });
  });
}
