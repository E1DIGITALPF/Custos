import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';

/// Who owns the monitors that start at boot.
enum EngineOwner { none, module, app }

class EngineStatus {
  EngineStatus(Map<String, dynamic> json)
    : owner = EngineOwner.values.byName(json['engine'] as String),
      state = json['state'] as String,
      moduleInstalled = json['module_installed'] as bool,
      moduleRunning = json['module_running'] as bool,
      appRunning = json['app_running'] as bool,
      triggersRunning = json['triggers_running'] as bool,
      usbRunning = json['usb_running'] as bool,
      adbRunning = json['adb_running'] as bool,
      phraseReady = json['phrase_ready'] as bool,
      attemptsLeft = (json['max_failures'] as int) - (json['failures'] as int),
      lockoutSeconds = json['lockout_seconds'] as int,
      pinSet = json['pin_set'] as bool,
      pinWait = json['pin_wait'] as int,
      missedBoots = json['missed_boots'] as int,
      appEngineId = json['app_engine_id'] as String,
      bundledEngineId = json['bundled_engine_id'] as String;

  final EngineOwner owner;
  final String state;
  final bool moduleInstalled;
  final bool moduleRunning;
  final bool appRunning;
  final bool triggersRunning;
  final bool usbRunning;
  final bool adbRunning;
  final bool phraseReady;
  final int attemptsLeft;
  final int lockoutSeconds;

  /// The app asks for its own PIN when it opens.
  final bool pinSet;

  /// Seconds until the next try, after several wrong ones.
  final int pinWait;

  /// Starts of the phone without Custos, until [Engine.forgetMissedBoots].
  final int missedBoots;
  final String appEngineId;
  final String bundledEngineId;

  bool get hostile => state == 'HOSTILE' || state == 'RECOVERY';

  /// Neither calm nor panic: the state file is empty or damaged.
  bool get stateUnreadable =>
      !hostile && !lockdown && !{'NORMAL', 'ALERT', 'TRAVELER'}.contains(state);
  bool get lockdown => state == 'LOCKDOWN';
  bool get allRunning => triggersRunning && usbRunning && adbRunning;

  /// The engine that runs now is not the one that owns the next boot.
  bool get rebootPending =>
      (owner == EngineOwner.app && moduleRunning) ||
      (owner != EngineOwner.app && appRunning);

  /// `v1.3.3-0eb351c0` (version and content id) without the id. Empty for the module.
  String get appEngineVersion =>
      owner == EngineOwner.app ? appEngineId.split('-').first : '';

  bool get updateAvailable =>
      owner == EngineOwner.app && appEngineId != bundledEngineId;
}

/// The switches of the settings page.
class EngineSettings {
  EngineSettings(Map<String, dynamic> json)
    : volumeDown = (json['triggers'] as Map)['volume_down'] as bool,
      simRemoved = (json['triggers'] as Map)['sim_removed'] as bool,
      panicReboot = json['panic_reboot'] as bool;

  final bool volumeDown;
  final bool simRemoved;
  final bool panicReboot;
}

/// A failed command. [code] is the `error` field of app_ctl.sh, or `no_root`/`timeout`.
class EngineException implements Exception {
  const EngineException(this.code);
  final String code;

  @override
  String toString() => 'EngineException($code)';
}

/// Talks to app_ctl.sh through one long-lived root shell.
///
/// Commands go in through the shell's stdin, never as `su -c` arguments: Magisk writes
/// those to its superuser log, which would store the recovery phrase in readable form.
class Engine {
  Engine({this.su = const ['su', '--mount-master'], this.filesDir});

  static const _host = MethodChannel('custos/host');
  static const _assets = ['app_ctl.sh', 'engine.tar', 'engine.id'];

  final List<String> su;
  String? filesDir;

  Process? _shell;
  StreamIterator<String>? _output;
  Future<void> _queue = Future.value();
  int _serial = 0;

  static int _secrets = 0;

  /// Blocks screenshots while at least one secret field is on the screen. Counted, because
  /// a new form appears before the one it replaces is gone.
  static Future<void> setSecure(bool on) {
    _secrets += on ? 1 : -1;
    return _host.invokeMethod<void>('secure', _secrets > 0);
  }

  /// The version Android has installed, e.g. `1.3.3`.
  Future<String?> appVersion() => _host.invokeMethod<String>('version');

  /// Whether the first-run tutorial was finished or skipped. Needs no root.
  Future<bool> tutorialSeen() async => (await _tutorialMark()).exists();
  Future<void> markTutorialSeen() async =>
      (await _tutorialMark()).writeAsString('');

  Future<File> _tutorialMark() async {
    filesDir ??= await _host.invokeMethod<String>('filesDir');
    return File('$filesDir/tutorial_seen');
  }

  Future<EngineStatus> status() async => EngineStatus(await _run('status'));
  Future<void> setup([String? phrase]) => _run('setup', phrase);
  Future<void> takeover([String? phrase]) => _run('takeover', phrase);
  Future<void> removeModule() => _run('remove-module');
  Future<void> handback() => _run('handback');
  Future<void> panic() => _run('panic');

  /// Real panic mode that undoes itself after five minutes.
  Future<void> panicTest() => _run('panic-test');
  Future<EngineSettings> settings() async =>
      EngineSettings(await _run('settings'));

  /// [name] is `volume_down`, `sim_removed` or `panic_reboot`.
  Future<void> setSetting(String name, bool on) =>
      _run('set $name ${on ? 'on' : 'off'}');

  /// Shows the published versions in the browser. False if there is no browser.
  Future<bool> openReleases() async =>
      await _host.invokeMethod<bool>('releases') ?? false;
  Future<void> setPhrase(String phrase) => _run('set-phrase', phrase);
  Future<void> recover(String phrase) => _run('recover', phrase);
  Future<void> remove() => _run('remove');
  Future<void> forgetMissedBoots() => _run('seen-missed');

  Future<void> setPin(String pin) => _run('set-pin', pin);
  Future<void> clearPin() => _run('clear-pin');

  /// Fails with `wrong_pin`, or `pin_wait` when it is too soon to try again.
  Future<void> checkPin(String pin) => _run('check-pin', pin);

  /// Turns the PIN off with the recovery phrase. Mistakes only make the wait longer: they
  /// do not count towards the permanent lock.
  Future<void> resetPin(String phrase) => _run('reset-pin', phrase);

  /// Plain text for a bug report. Never holds the phrase.
  Future<String> diagnose() async => utf8.decode(
    base64.decode((await _run('diagnose'))['text'] as String),
    allowMalformed: true,
  );

  void close() {
    _shell?.kill();
    _shell = null;
    _output = null;
  }

  /// Runs one command at a time, in call order.
  Future<Map<String, dynamic>> _run(String command, [String? secret]) {
    final result = _queue.then((_) => _send(command, secret));
    _queue = result.then((_) {}, onError: (_) {});
    return result;
  }

  Future<Map<String, dynamic>> _send(String command, String? secret) async {
    try {
      await _open();
      final end = 'custos-end-${++_serial}';
      final argument = secret == null
          ? ''
          : ' ${base64.encode(utf8.encode(secret))}';
      _shell!.stdin.writeln(
        "sh '$filesDir/engine/app_ctl.sh' $command$argument </dev/null 2>/dev/null; echo; echo $end",
      );
      await _shell!.stdin.flush();
      // Long enough to answer the root manager's prompt and to finish a recovery.
      final reply = await _readUntil(end).timeout(const Duration(seconds: 60));
      if (reply == null) throw const EngineException('bad_reply');
      if (reply['ok'] != true) throw EngineException(reply['error'] as String);
      return reply;
    } on EngineException {
      rethrow;
    } on TimeoutException {
      close();
      throw const EngineException('timeout');
    } on IOException {
      close();
      throw const EngineException('no_root');
    }
  }

  Future<Map<String, dynamic>?> _readUntil(String end) async {
    Map<String, dynamic>? reply;
    while (await _output!.moveNext()) {
      final line = _output!.current.trim();
      if (line == end) return reply;
      if (line.startsWith('{')) {
        reply = jsonDecode(line) as Map<String, dynamic>;
      }
    }
    // The shell ended: root was denied, or taken away later.
    close();
    throw const EngineException('no_root');
  }

  Future<void> _open() async {
    if (_shell != null) return;
    filesDir ??= await _host.invokeMethod<String>('filesDir');
    final dir = await Directory('$filesDir/engine').create(recursive: true);
    for (final name in _assets) {
      final data = await rootBundle.load('assets/engine/$name');
      await File('${dir.path}/$name').writeAsBytes(
        data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
        flush: true,
      );
    }
    final shell = await Process.start(su.first, su.sublist(1));
    unawaited(shell.stderr.drain<void>());
    // A shell that is gone reports it here as well as on stdout; stdout is enough.
    unawaited(shell.stdin.done.catchError((_) {}));
    _shell = shell;
    _output = StreamIterator(
      shell.stdout
          .transform(const Utf8Decoder(allowMalformed: true))
          .transform(const LineSplitter()),
    );
  }
}
