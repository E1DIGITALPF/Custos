import 'package:custos_app/main.dart';
import 'package:custos_app/panic_button.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'fake_engine.dart';

Future<void> open(
  WidgetTester tester,
  FakeEngine engine, {
  Size size = const Size(1080, 2340),
  double textScale = 1,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 2.6;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  await tester.pumpWidget(CustosApp(engine: engine));
  await tester.pump();
  await tester.pump();
}

Future<void> next(WidgetTester tester) async {
  await tester.tap(find.byType(FilledButton).last);
  await tester.pumpAndSettle();
}

Future<void> holdPanic(WidgetTester tester) async {
  final finger = await tester.startGesture(
    tester.getCenter(find.byType(PanicButton)),
  );
  await tester.pump();
  await tester.pump(PanicButton.hold + const Duration(milliseconds: 50));
  await finger.up();
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('first run: tutorial, then root, and only once', (tester) async {
    final engine = FakeEngine()..seen = false;
    await open(tester, engine);
    expect(find.text('What Custos does'), findsOneWidget);
    for (var i = 0; i < 4; i++) {
      await next(tester);
    }
    expect(find.text('Getting started'), findsOneWidget);
    expect(engine.statusCalls, 0);
    expect(engine.seen, isFalse);

    await next(tester);
    expect(find.text('Protected'), findsOneWidget);
    expect(engine.seen, isTrue);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('skipping reaches the way out of panic mode', (tester) async {
    final engine = FakeEngine({'state': 'HOSTILE'})..seen = false;
    await open(tester, engine);
    await tester.tap(find.text('Skip'));
    await tester.pumpAndSettle();
    expect(find.text('Panic mode is on'), findsOneWidget);
    expect(engine.seen, isTrue);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('the rehearsal never reaches the engine', (tester) async {
    final engine = FakeEngine()..seen = false;
    await open(tester, engine);
    for (var i = 0; i < 3; i++) {
      await next(tester);
    }
    await holdPanic(tester);
    expect(find.text('This would be panic mode'), findsOneWidget);

    final leave = find.widgetWithText(FilledButton, 'Leave panic mode');
    for (var i = 0; i < 4; i++) {
      await tester.enterText(find.byType(TextField), 'wrong');
      await tester.tap(leave);
      await tester.pumpAndSettle();
    }
    expect(find.textContaining('That is not it'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'Custos 123');
    await tester.tap(leave);
    await tester.pumpAndSettle();
    expect(find.text('That is all there is to it'), findsOneWidget);
    expect(engine.calls, isEmpty);
    expect(engine.statusCalls, 0);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('repeats from the menu; back goes one page at a time', (
    tester,
  ) async {
    final engine = FakeEngine();
    await open(tester, engine);
    expect(find.text('Protected'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.more_vert));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Repeat the tutorial'));
    await tester.pumpAndSettle();
    await next(tester);
    expect(find.text('Panic mode'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('What Custos does'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Protected'), findsOneWidget);
    expect(engine.calls, isEmpty);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('fits a small screen with large text in Spanish', (tester) async {
    tester.platformDispatcher.localeTestValue = const Locale('es', 'ES');
    addTearDown(tester.platformDispatcher.clearLocaleTestValue);
    await open(
      tester,
      FakeEngine()..seen = false,
      size: const Size(832, 1480),
      textScale: 1.6,
    );
    for (var i = 0; i < 4; i++) {
      await next(tester);
    }
    expect(find.text('Para empezar'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
}
