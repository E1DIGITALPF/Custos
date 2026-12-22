import 'package:custos_app/panic_button.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'fake_engine.dart';
import 'home_test.dart' show open;

Future<void> leaveAndReturn(WidgetTester tester) async {
  for (final state in [
    AppLifecycleState.inactive,
    AppLifecycleState.hidden,
    AppLifecycleState.paused,
    AppLifecycleState.hidden,
    AppLifecycleState.inactive,
    AppLifecycleState.resumed,
  ]) {
    tester.binding.handleAppLifecycleStateChanged(state);
  }
  await tester.pumpAndSettle();
}

Future<void> openSettings(WidgetTester tester) async {
  await tester.tap(find.byIcon(Icons.more_vert));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Settings'));
  await tester.pumpAndSettle();
}

Finder get openButton => find.widgetWithText(FilledButton, 'Open');

void main() {
  testWidgets('is off by default and the PIN is typed twice', (tester) async {
    final engine = FakeEngine();
    await open(tester, engine);
    expect(find.text('Protected'), findsOneWidget);
    await openSettings(tester);
    await tester.tap(find.text('PIN to open Custos'));
    await tester.pumpAndSettle();

    final fields = find.byType(TextField);
    await tester.enterText(fields.first, '12a3');
    await tester.tap(find.text('Save PIN'));
    await tester.pumpAndSettle();
    expect(find.textContaining('at least 4'), findsOneWidget);
    await tester.enterText(fields.first, '1234');
    await tester.enterText(fields.last, '1235');
    await tester.tap(find.text('Save PIN'));
    await tester.pumpAndSettle();
    expect(find.textContaining('do not match'), findsOneWidget);
    expect(engine.calls, isEmpty);
    await tester.enterText(fields.last, '1234');
    await tester.tap(find.text('Save PIN'));
    await tester.pumpAndSettle();
    expect(engine.calls, ['set-pin 1234']);
    expect(find.text('Save PIN'), findsNothing);

    // Leaving at once locks the settings page too, before home has heard of the PIN.
    await leaveAndReturn(tester);
    expect(find.text('Custos is locked'), findsOneWidget);
    expect(find.text('Settings'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('switching the PIN on does not lock the person out', (
    tester,
  ) async {
    final engine = FakeEngine();
    await open(tester, engine);
    engine.json['pin_set'] = true;
    await tester.pump(const Duration(seconds: 5));
    await tester.pump();
    expect(find.text('Protected'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('hides the menu until the PIN is right, and asks again', (
    tester,
  ) async {
    final engine = FakeEngine({'pin_set': true})..failWith = 'wrong_pin';
    await open(tester, engine);
    expect(find.text('Protected'), findsNothing);
    expect(find.byIcon(Icons.more_vert), findsNothing);

    await tester.enterText(find.byType(TextField), '9999');
    await tester.tap(openButton);
    await tester.pumpAndSettle();
    expect(find.text('Wrong PIN'), findsOneWidget);
    expect(find.text('Protected'), findsNothing);

    engine.failWith = null;
    await tester.enterText(find.byType(TextField), '1234');
    await tester.tap(openButton);
    await tester.pumpAndSettle();
    expect(engine.calls, ['check-pin 9999', 'check-pin 1234']);
    expect(find.text('Protected'), findsOneWidget);

    await openSettings(tester);
    await leaveAndReturn(tester);
    expect(find.text('Custos is locked'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('the panic button and its way out work without the PIN', (
    tester,
  ) async {
    final engine = FakeEngine({'pin_set': true});
    await open(tester, engine);
    final finger = await tester.startGesture(
      tester.getCenter(find.byType(PanicButton)),
    );
    await tester.pump();
    await tester.pump(PanicButton.hold + const Duration(milliseconds: 50));
    await finger.up();
    await tester.pumpAndSettle();
    expect(find.text('Panic mode is on'), findsOneWidget);

    await leaveAndReturn(tester);
    expect(find.text('Panic mode is on'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'mi frase');
    await tester.tap(find.widgetWithText(FilledButton, 'Leave panic mode'));
    await tester.pumpAndSettle();
    expect(engine.calls, ['panic', 'recover mi frase']);
    expect(find.text('Protected'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('panic mode that ends by itself does not open the app', (
    tester,
  ) async {
    final engine = FakeEngine({'pin_set': true, 'state': 'HOSTILE'});
    await open(tester, engine);
    engine.json['state'] = 'NORMAL';
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    expect(find.text('Custos is locked'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('waiting blocks the form but not the panic button', (
    tester,
  ) async {
    await open(tester, FakeEngine({'pin_set': true, 'pin_wait': 65}));
    expect(find.textContaining('1:05'), findsOneWidget);
    expect(tester.widget<FilledButton>(openButton).onPressed, isNull);
    expect(
      tester.widget<PanicButton>(find.byType(PanicButton)).onPanic,
      isNotNull,
    );
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('the recovery phrase replaces a forgotten PIN', (tester) async {
    final engine = FakeEngine({'pin_set': true})..failWith = 'invalid_phrase';
    await open(tester, engine);
    await tester.tap(find.text('I forgot the PIN'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'otra frase');
    await tester.tap(find.text('Turn the PIN off'));
    await tester.pumpAndSettle();
    expect(find.text('Wrong phrase'), findsOneWidget);
    expect(find.text('Protected'), findsNothing);

    engine.failWith = null;
    await tester.enterText(find.byType(TextField), 'mi frase');
    await tester.tap(find.text('Turn the PIN off'));
    await tester.pumpAndSettle();
    expect(engine.calls.last, 'reset-pin mi frase');
    expect(find.text('Protected'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('screenshots stay blocked when one form replaces another', (
    tester,
  ) async {
    const host = MethodChannel('custos/host');
    bool? secure;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(host, (
      call,
    ) async {
      if (call.method == 'secure') secure = call.arguments as bool;
      return null;
    });
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        host,
        null,
      ),
    );
    await open(tester, FakeEngine({'pin_set': true}));
    expect(secure, isTrue);
    await tester.tap(find.text('I forgot the PIN'));
    await tester.pumpAndSettle();
    expect(secure, isTrue);
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
    expect(secure, isFalse);
  });
}
