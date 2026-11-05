import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:finbardo/core/l10n/l10n.dart';
import 'package:finbardo/core/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';

/// The matrix every screen must pass (see README "Responsive rules").
const widths = [320.0, 360.0, 384.0, 412.0, 600.0];
const textScales = [1.0, 1.3, 2.0];

class Variant {
  const Variant(this.width, this.scale, this.dark, {this.height = 800});
  final double width;
  final double height;
  final double scale;
  final bool dark;
  @override
  String toString() =>
      '${width.toInt()}x${height.toInt()} dp, text ×$scale, ${dark ? 'dark' : 'light'}';
}

final variants = [
  for (final w in widths)
    for (final s in textScales)
      for (final d in [false, true]) Variant(w, s, d),
];

/// Landscape phone: must stay usable (scrollable, capped width).
const landscape = [
  Variant(800, 1.0, false, height: 360),
  Variant(800, 1.3, true, height: 360),
];

/// Loads the real Lato (and Material Icons) so widths match the device; the default
/// test font has square glyphs and makes every word far wider than on a phone.
Future<void> loadAppFonts() async {
  Future<ByteData> file(String path) async =>
      ByteData.sublistView(await File(path).readAsBytes());
  final lato = FontLoader('Lato');
  for (final w in ['Regular', 'Italic', 'Bold', 'Black']) {
    lato.addFont(file('assets/fonts/Lato-$w.ttf'));
  }
  await lato.load();
  final flutterRoot = File(Platform.resolvedExecutable)
      .parent
      .parent
      .parent
      .parent
      .parent
      .parent
      .path;
  final icons = File(
    '$flutterRoot/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
  );
  if (icons.existsSync()) {
    await (FontLoader('MaterialIcons')..addFont(file(icons.path))).load();
  }
}

/// Pumps [child] at [v]: logical size, text scale and theme.
Future<void> pumpVariant(
  WidgetTester tester,
  Variant v,
  Widget child, {
  List<Override> overrides = const [],
}) async {
  tester.view.physicalSize = Size(v.width, v.height);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      key: UniqueKey(),
      overrides: overrides,
      child: MaterialApp(
        theme: AppTheme.light(),
        darkTheme: AppTheme.dark(),
        themeMode: v.dark ? ThemeMode.dark : ThemeMode.light,
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, c) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(v.scale)),
          child: c!,
        ),
        home: child,
      ),
    ),
  );
  await settle(tester);
}

/// pumpAndSettle, but tolerant of endless animations (spinners, a blinking cursor):
/// after 2 s it just stops waiting.
Future<void> settle(WidgetTester tester) async {
  try {
    await tester.pumpAndSettle(
      const Duration(milliseconds: 100),
      EnginePhase.sendSemanticsUpdate,
      const Duration(seconds: 2),
    );
  } on FlutterError {
    await tester.pump(const Duration(milliseconds: 500));
  }
}

/// Scrolls [finder] into view (lazy lists build it on the way), then taps it.
Future<void> tapVisible(WidgetTester tester, Finder finder) async {
  if (finder.evaluate().isEmpty) {
    await tester.scrollUntilVisible(
      finder,
      120,
      scrollable: find.byType(Scrollable).first,
    );
  } else {
    await tester.ensureVisible(finder);
  }
  await settle(tester);
  await tester.tap(finder);
}

/// Fails on layout overflow (reported as a FlutterError) and on any text line that
/// breaks inside a word.
void expectCleanLayout(WidgetTester tester, Variant v, String screen) {
  final error = tester.takeException();
  expect(
    error,
    isNull,
    reason: '$screen at $v: $error\nOverflowing: ${overflowingFlexes(tester)}',
  );
  final bad = midWordBreaks(tester);
  expect(bad, isEmpty, reason: '$screen at $v: text broken mid-word: $bad');
}

/// The widgets that created each overflowing Row/Column (to point at the culprit).
List<String> overflowingFlexes(WidgetTester tester) {
  final out = <String>[];
  void visit(RenderObject r) {
    if (r is RenderFlex && r.toStringShort().contains('OVERFLOWING')) {
      final creator = r.debugCreator;
      out.add(
        creator is DebugCreator
            ? creator.element.debugGetCreatorChain(6)
            : r.toStringShort(),
      );
    }
    r.visitChildren(visit);
  }

  for (final view in tester.binding.renderViews) {
    visit(view);
  }
  return out;
}

/// Every visible line break that falls between two letters/digits ("Pendin|g").
List<String> midWordBreaks(WidgetTester tester) {
  final out = <String>[];
  void visit(RenderObject r) {
    if (r is RenderParagraph) {
      final text = r.text.toPlainText(includeSemanticsLabels: false);
      // Re-lay the paragraph out the same way to read its line breaks.
      if (!r.softWrap || !r.hasSize) {
        r.visitChildren(visit);
        return;
      }
      final painter = TextPainter(
        text: r.text,
        textAlign: r.textAlign,
        textDirection: r.textDirection,
        textScaler: r.textScaler,
        maxLines: r.maxLines,
        ellipsis: r.overflow == TextOverflow.ellipsis ? '…' : null,
        locale: r.locale,
        strutStyle: r.strutStyle,
        textWidthBasis: r.textWidthBasis,
        textHeightBehavior: r.textHeightBehavior,
      )..layout(maxWidth: r.constraints.maxWidth);
      bool wordChar(String ch) =>
          RegExp(r'[\p{L}\p{N}]', unicode: true).hasMatch(ch);
      final lines = painter.computeLineMetrics().length;
      var offset = 0;
      for (var i = 0; i < lines - 1; i++) {
        final end = painter.getLineBoundary(TextPosition(offset: offset)).end;
        if (end <= offset || end >= text.length) break;
        if (wordChar(text[end - 1]) && wordChar(text[end])) {
          out.add('"${text.substring(0, end)}|${text.substring(end)}"');
        }
        offset = end;
      }
      painter.dispose();
    }
    r.visitChildren(visit);
  }

  for (final view in tester.binding.renderViews) {
    visit(view);
  }
  return out;
}

/// A Dio whose every GET returns [json] for paths starting with the key.
Dio fakeDio(Map<String, Map<String, dynamic>> json) {
  final dio = Dio(BaseOptions(baseUrl: 'http://test'));
  dio.interceptors.add(
    InterceptorsWrapper(
      onRequest: (o, h) {
        final match = json.entries.where((e) => o.path.startsWith(e.key));
        h.resolve(
          Response(
            requestOptions: o,
            statusCode: 200,
            data: match.isEmpty ? <String, dynamic>{} : match.first.value,
          ),
        );
      },
    ),
  );
  return dio;
}

/// Renders [screen] at every variant (plus landscape) and checks the layout, at the top and
/// scrolled to the bottom. [open] runs after each pump to reach a sheet or dialog (tap the
/// trigger, settle); the check then covers what it opened. Adding a screen to the matrix:
///
///     testWidgets('My screen', (t) => checkAllVariants(t, 'My screen', const MyScreen()));
Future<void> checkAllVariants(
  WidgetTester tester,
  String name,
  Widget screen, {
  List<Override> overrides = const [],
  Future<void> Function(WidgetTester tester)? open,
  List<Variant>? only,
}) async {
  for (final v in only ?? [...variants, ...landscape]) {
    await pumpVariant(tester, v, screen, overrides: overrides);
    if (open != null) {
      await open(tester);
      await settle(tester);
    }
    expectCleanLayout(tester, v, name);
    final scrollables = find.byType(Scrollable);
    if (scrollables.evaluate().isNotEmpty) {
      await tester.drag(scrollables.last, const Offset(0, -3000));
      await settle(tester);
      expectCleanLayout(tester, v, '$name (scrolled)');
    }
  }
}
