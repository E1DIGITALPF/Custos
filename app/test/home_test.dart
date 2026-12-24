import 'package:custos_app/cards.dart';
import 'package:custos_app/main.dart';
import 'package:custos_app/panic_button.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'fake_engine.dart';

Future<void> open(
  WidgetTester tester,
  FakeEngine engine, {
  Size size = const Size(1080, 2340),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 2.6;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(CustosApp(engine: engine));
  await tester.pump();
  await tester.pump();
  // Unmount at the end so the refresh timer stops.
  addTearDown(() => tester.pumpWidget(const SizedBox()));
}

void main() {
  testWidgets('a tap does not start panic mode, holding does', (tester) async {
    final engine = FakeEngine();
    await open(tester, engine);
    expect(find.text('Protected'), findsOneWidget);

    await tester.tap(find.byType(PanicButton));
    await tester.pump(const Duration(seconds: 2));
    expect(engine.calls, isEmpty);

    final finger = await tester.startGesture(
      tester.getCenter(find.byType(PanicButton)),
    );
    await tester.pump();
    await tester.pump(PanicButton.hold + const Duration(milliseconds: 50));
    await finger.up();
    await tester.pump();
    await tester.pump();
    expect(engine.calls, ['panic']);
    expect(find.text('Panic mode is on'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('panic is off until there is a personal phrase', (tester) async {
    final engine = FakeEngine({'phrase_ready': false, 'engine': 'module'});
    await open(tester, engine);
    await tester.longPress(find.byType(PanicButton));
    await tester.pump(const Duration(seconds: 2));
    expect(engine.calls, isEmpty);
    expect(find.textContaining('Choose your own'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('first run checks the phrase before turning on', (tester) async {
    final engine = FakeEngine({'engine': 'none', 'phrase_ready': false});
    await open(tester, engine);
    final fields = find.byType(TextField);
    final button = find.widgetWithText(FilledButton, 'Turn on Custos');

    await tester.enterText(fields.first, 'short');
    await tester.tap(button);
    await tester.pump();
    expect(find.textContaining('at least 8'), findsOneWidget);

    await tester.enterText(fields.first, 'una frase larga ');
    await tester.enterText(fields.last, 'otra frase');
    await tester.tap(button);
    await tester.pump();
    expect(find.textContaining('do not match'), findsOneWidget);
    expect(engine.calls, isEmpty);

    await tester.enterText(fields.last, 'una frase larga');
    await tester.tap(button);
    await tester.pump();
    expect(engine.calls, ['setup una frase larga']);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('recovery warns about the last attempt', (tester) async {
    final engine = FakeEngine({'state': 'HOSTILE', 'failures': 2});
    await open(tester, engine);
    expect(find.textContaining('Last attempt'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'mi frase');
    await tester.tap(find.widgetWithText(FilledButton, 'Leave panic mode'));
    await tester.pump();
    await tester.pump();
    expect(engine.calls, ['recover mi frase']);
    expect(find.text('Protected'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('starts without Custos are reported once', (tester) async {
    final engine = FakeEngine({'missed_boots': 2});
    await open(tester, engine);
    expect(find.textContaining('started 2 times without'), findsOneWidget);
    await tester.tap(find.text('Got it'));
    await tester.pump();
    await tester.pump();
    expect(engine.calls, ['seen-missed']);
    expect(find.textContaining('without Custos'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a panic shows them too, and keeps them', (tester) async {
    await open(tester, FakeEngine({'state': 'HOSTILE', 'missed_boots': 1}));
    expect(find.textContaining('started once without'), findsOneWidget);
    expect(find.text('Got it'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a lockout blocks the form', (tester) async {
    await open(
      tester,
      FakeEngine({'state': 'HOSTILE', 'lockout_seconds': 125}),
    );
    expect(find.textContaining('2:05'), findsOneWidget);
    expect(
      tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
      isNull,
    );
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('switching engines asks first', (tester) async {
    final engine = FakeEngine({
      'engine': 'module',
      'module_installed': true,
      'module_running': true,
      'app_running': false,
    });
    await open(tester, engine);
    await tester.tap(find.byIcon(Icons.more_vert));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Use the app engine'));
    await tester.pumpAndSettle();
    expect(engine.calls, isEmpty);
    await tester.tap(find.widgetWithText(TextButton, 'Use the app engine'));
    await tester.pumpAndSettle();
    expect(engine.calls, ['takeover']);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a stopped module monitor offers the app engine', (tester) async {
    final engine = FakeEngine({
      'engine': 'module',
      'module_installed': true,
      'module_running': true,
      'app_running': false,
      'adb_running': false,
    });
    await open(tester, engine);
    await tester.tap(find.text('Use the app engine'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.widgetWithText(TextButton, 'Use the app engine').last,
    );
    await tester.pumpAndSettle();
    expect(engine.calls, ['takeover']);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('the panic test asks first', (tester) async {
    final engine = FakeEngine();
    await open(tester, engine);
    await tester.tap(find.byIcon(Icons.more_vert));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Test panic mode'));
    await tester.pumpAndSettle();
    expect(find.textContaining('5 minutes'), findsOneWidget);
    expect(engine.calls, isEmpty);
    await tester.tap(find.widgetWithText(TextButton, 'Test panic mode'));
    await tester.pumpAndSettle();
    expect(engine.calls, ['panic-test']);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('the module can be deleted only after the switch', (
    tester,
  ) async {
    final engine = FakeEngine({'module_installed': true});
    await open(tester, engine);
    await tester.tap(find.byIcon(Icons.more_vert));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete the Magisk module'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.widgetWithText(TextButton, 'Delete the Magisk module'),
    );
    await tester.pumpAndSettle();
    expect(engine.calls, ['remove-module']);

    engine.json['module_running'] = true;
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.more_vert));
    await tester.pumpAndSettle();
    expect(find.text('Delete the Magisk module'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('shows the app and engine versions', (tester) async {
    await open(tester, FakeEngine());
    expect(find.textContaining('v9.8.7'), findsOneWidget);
    expect(find.text('This app · v1.2.3'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('an unreadable state is never shown as protected', (
    tester,
  ) async {
    await open(tester, FakeEngine({'state': 'UNKNOWN'}));
    expect(find.text('Protected'), findsNothing);
    expect(find.text('Not fully protected'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('in a panic the menu only offers the diagnostics', (
    tester,
  ) async {
    await open(tester, FakeEngine({'state': 'HOSTILE'}));
    await tester.tap(find.byIcon(Icons.more_vert));
    await tester.pumpAndSettle();
    expect(find.text('Copy diagnostics'), findsOneWidget);
    expect(find.text('Settings'), findsNothing);
    expect(find.text('Remove the engine'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('settings show and change the switches', (tester) async {
    final engine = FakeEngine();
    await open(tester, engine);
    await tester.tap(find.byIcon(Icons.more_vert));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();
    bool on(String title) =>
        tester.widget<SwitchCard>(find.widgetWithText(SwitchCard, title)).value;
    expect(on('Volume down 5 times'), isTrue);
    expect(on('Restart on panic'), isFalse);
    await tester.tap(find.text('Restart on panic'));
    await tester.pumpAndSettle();
    expect(engine.calls, ['set panic_reboot true']);
    expect(on('Restart on panic'), isTrue);

    engine.failWith = 'settings_failed';
    await tester.tap(find.text('Volume down 5 times'));
    await tester.pumpAndSettle();
    expect(on('Volume down 5 times'), isTrue);
    expect(find.textContaining('settings_failed'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('the cards fit a small screen with large text in Spanish', (
    tester,
  ) async {
    tester.platformDispatcher.localeTestValue = const Locale('es', 'ES');
    tester.platformDispatcher.textScaleFactorTestValue = 1.6;
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    await open(
      tester,
      FakeEngine({'usb_running': false, 'app_engine_id': 'v1.2.2-old'}),
      size: const Size(832, 1480),
    );
    await tester.scrollUntilVisible(find.text('Motor'), 200);
    await tester.pumpAndSettle();
    expect(find.text('Esta app · v1.2.2'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('the phrase box is its own target for accessibility tools', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await open(tester, FakeEngine({'state': 'HOSTILE', 'failures': 1}));
    final box = tester.getSemantics(find.byType(EditableText));
    expect(box.label, 'Recovery phrase');
    expect(box.rect.size, tester.getSize(find.byType(TextField)));
    expect(find.bySemanticsLabel('2 attempts left'), findsOneWidget);
    semantics.dispose();
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('the phrase card opens the form', (tester) async {
    final engine = FakeEngine();
    await open(tester, engine);
    await tester.ensureVisible(find.text('Change phrase'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Change phrase'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'una frase nueva');
    await tester.enterText(find.byType(TextField).last, 'una frase nueva');
    await tester.tap(find.widgetWithText(FilledButton, 'Change phrase'));
    await tester.pumpAndSettle();
    expect(engine.calls, ['set-phrase una frase nueva']);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('settings wait for the engine update', (tester) async {
    await open(tester, FakeEngine({'app_engine_id': 'v1.2.2-old'}));
    await tester.tap(find.byIcon(Icons.more_vert));
    await tester.pumpAndSettle();
    expect(find.text('Settings'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('new versions open in the browser after a warning', (
    tester,
  ) async {
    final engine = FakeEngine();
    await open(tester, engine);
    await tester.tap(find.byIcon(Icons.more_vert));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Look for a new version'));
    await tester.pumpAndSettle();
    expect(find.textContaining('browser history'), findsOneWidget);
    expect(engine.calls, isEmpty);
    await tester.tap(find.widgetWithText(TextButton, 'Look for a new version'));
    await tester.pumpAndSettle();
    expect(engine.calls, ['releases']);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('no root explains what to do, in Spanish too', (tester) async {
    tester.platformDispatcher.localeTestValue = const Locale('es', 'ES');
    addTearDown(tester.platformDispatcher.clearLocaleTestValue);
    await open(tester, FakeEngine()..failWith = 'no_root');
    expect(find.text('Custos necesita root'), findsOneWidget);
    expect(find.textContaining('Superusuario'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
}
