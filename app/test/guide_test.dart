import 'dart:io';

import 'package:custos_app/guide.dart';
import 'package:custos_app/main.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'fake_engine.dart';

List<GuideTopic> guide(String language) =>
    GuideTopic.parse(File('assets/guide/$language.md').readAsStringSync());

/// What a line is, without its words: heading, bullet, step, command or paragraph.
String shape(String line) =>
    RegExp(r'^(## |- |\d+\. |    )').stringMatch(line) ?? 'text';

void main() {
  test('both languages have the same topics and structure', () {
    final en = guide('en');
    final es = guide('es');
    expect(en.length, greaterThan(10));
    expect(es.length, en.length);
    for (var i = 0; i < en.length; i++) {
      expect(
        es[i].lines.map(shape),
        en[i].lines.map(shape),
        reason: en[i].title,
      );
    }
  });

  test('both languages give the same commands', () {
    Iterable<String> commands(String language) =>
        guide(language)
            .expand((topic) => topic.lines)
            .where((line) => line.startsWith('    '));
    expect(commands('es'), commands('en'));
  });

  test('every label in bold that names a button exists in the app', () {
    // Dart joins adjacent literals; the labels quoted in the guide are single ones.
    final strings = File('lib/strings.dart').readAsStringSync();
    final titles = [...guide('en'), ...guide('es')].map((t) => t.title);
    final label = RegExp(r'\*\*(.+?)\*\*');
    for (final language in ['en', 'es']) {
      for (final topic in guide(language)) {
        for (final line in topic.lines) {
          for (final match in label.allMatches(line)) {
            final text = match[1]!;
            // Emphasis ends in punctuation or is a whole sentence, a label is not.
            if (text.endsWith('.') || text.endsWith(':')) continue;
            if (titles.contains(text) || _emphasis.contains(text)) continue;
            expect(strings, contains(text), reason: '$language: $line');
          }
        }
      }
    }
  });

  testWidgets('opens in Spanish without root and shows a topic', (
    tester,
  ) async {
    tester.platformDispatcher.localeTestValue = const Locale('es', 'ES');
    addTearDown(tester.platformDispatcher.clearLocaleTestValue);
    await tester.pumpWidget(
      CustosApp(engine: FakeEngine()..failWith = 'no_root'),
    );
    await tester.pump();
    await tester.tap(find.byTooltip('Guía'));
    await tester.pump();
    // Reading the asset is real work, which the fake clock does not wait for.
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 200)),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Primeros pasos'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Activar Custos'), findsOneWidget);
    expect(find.textContaining('**'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });
}

const _emphasis = {
  'Every restart begins the 72 hours again',
  'Cada reinicio empieza las 72 horas de nuevo',
  'It cannot stop attacks on the hardware',
  'No detiene ataques al hardware',
};
