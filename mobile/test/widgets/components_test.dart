import 'dart:async';

import 'package:decimal/decimal.dart';
import 'package:finbardo/core/api/app_exception.dart';
import 'package:finbardo/core/widgets/app_button.dart';
import 'package:finbardo/core/widgets/money_text.dart';
import 'package:finbardo/core/widgets/states.dart';
import 'package:finbardo/core/widgets/status_chip.dart';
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
}
