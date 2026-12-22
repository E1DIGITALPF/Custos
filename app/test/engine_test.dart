import 'dart:convert';
import 'dart:io';

import 'package:custos_app/engine.dart';
import 'package:flutter_test/flutter_test.dart';

/// Runs the real client against a stand-in `su` that opens a normal shell.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory dir;

  setUp(() => dir = Directory.systemTemp.createTempSync('custos'));
  tearDown(() => dir.deleteSync(recursive: true));

  Engine engineWith(String script) {
    final su = File('${dir.path}/su')..writeAsStringSync(script);
    return Engine(su: ['sh', su.path], filesDir: dir.path);
  }

  Matcher failsWith(String code) =>
      throwsA(isA<EngineException>().having((e) => e.code, 'code', code));

  test('unpacks the engine and reports controller errors', () async {
    // No Magisk BusyBox on the test machine, so the real controller says so.
    final engine = engineWith('exec sh');
    await expectLater(engine.status(), failsWith('no_busybox'));
    expect(
      File('${dir.path}/engine/engine.tar').lengthSync(),
      File('assets/engine/engine.tar').lengthSync(),
    );
    engine.close();
  });

  test('root denied', () async {
    final engine = engineWith('echo "Permission denied" >&2; exit 1');
    await expectLater(engine.status(), failsWith('no_root'));
  });

  test('su missing', () async {
    final engine = Engine(su: ['${dir.path}/nope'], filesDir: dir.path);
    await expectLater(engine.status(), failsWith('no_root'));
  });

  test('phrases travel over stdin, encoded, one command at a time', () async {
    final engine = engineWith(
      'while read -r line; do echo "\$line" >> "${dir.path}/log"; '
      'echo \'{"ok":true}\'; echo "custos-end-\${line##*custos-end-}"; done',
    );
    await Future.wait([engine.setPhrase("it's \$(id) ñ"), engine.recover('b')]);
    final sent = File('${dir.path}/log').readAsLinesSync();
    expect(sent, hasLength(2));
    expect(sent.first, contains(base64.encode(utf8.encode("it's \$(id) ñ"))));
    expect(sent.first, isNot(contains('(id)')));
    expect(sent.last, contains('app_ctl.sh\' recover Yg=='));
    engine.close();
  });
}
