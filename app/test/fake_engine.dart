import 'package:custos_app/engine.dart';

/// Answers like app_ctl.sh without a root shell, and records what was asked.
class FakeEngine implements Engine {
  FakeEngine([Map<String, Object> changes = const {}]) {
    json.addAll(changes);
  }

  final json = <String, Object>{
    'engine': 'app',
    'state': 'NORMAL',
    'module_installed': false,
    'module_running': false,
    'app_running': true,
    'triggers_running': true,
    'usb_running': true,
    'adb_running': true,
    'phrase_ready': true,
    'failures': 0,
    'max_failures': 3,
    'lockout_seconds': 0,
    'pin_set': false,
    'pin_wait': 0,
    'missed_boots': 0,
    'app_engine_id': 'v1.2.3-abcd',
    'bundled_engine_id': 'v1.2.3-abcd',
  };
  final calls = <String>[];
  String? failWith;
  bool seen = true;

  Future<void> _call(String call) async {
    calls.add(call);
    if (failWith != null) throw EngineException(failWith!);
  }

  @override
  Future<String?> appVersion() async => '9.8.7';

  @override
  Future<bool> tutorialSeen() async => seen;
  @override
  Future<void> markTutorialSeen() async => seen = true;

  int statusCalls = 0;

  @override
  Future<EngineStatus> status() async {
    statusCalls++;
    if (failWith == 'no_root') throw const EngineException('no_root');
    return EngineStatus(json);
  }

  @override
  Future<void> setup([String? phrase]) => _call('setup $phrase');
  @override
  Future<void> takeover([String? phrase]) => _call('takeover');
  @override
  Future<void> removeModule() => _call('remove-module');
  @override
  Future<void> handback() => _call('handback');
  @override
  Future<void> panic() async {
    await _call('panic');
    json['state'] = 'HOSTILE';
  }

  @override
  Future<void> panicTest() => _call('panic-test');

  final switches = <String, bool>{
    'volume_down': true,
    'sim_removed': true,
    'panic_reboot': false,
  };

  @override
  Future<EngineSettings> settings() async => EngineSettings({
    'triggers': switches,
    'panic_reboot': switches['panic_reboot'],
  });

  @override
  Future<void> setSetting(String name, bool on) async {
    await _call('set $name $on');
    switches[name] = on;
  }

  @override
  Future<bool> openReleases() async {
    calls.add('releases');
    return true;
  }

  @override
  Future<void> setPhrase(String phrase) => _call('set-phrase $phrase');
  @override
  Future<void> recover(String phrase) async {
    await _call('recover $phrase');
    json['state'] = 'NORMAL';
  }

  @override
  Future<void> remove() => _call('remove');
  @override
  Future<void> forgetMissedBoots() async {
    await _call('seen-missed');
    json['missed_boots'] = 0;
  }

  @override
  Future<void> setPin(String pin) async {
    await _call('set-pin $pin');
    json['pin_set'] = true;
  }

  @override
  Future<void> clearPin() async {
    await _call('clear-pin');
    json['pin_set'] = false;
  }

  @override
  Future<void> checkPin(String pin) => _call('check-pin $pin');
  @override
  Future<void> resetPin(String phrase) async {
    await _call('reset-pin $phrase');
    json['pin_set'] = false;
  }

  @override
  Future<String> diagnose() async => 'report';
  @override
  void close() {}
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
