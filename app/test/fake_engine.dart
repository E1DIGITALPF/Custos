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
    'app_engine_id': 'a',
    'bundled_engine_id': 'a',
  };
  final calls = <String>[];
  String? failWith;

  Future<void> _call(String call) async {
    calls.add(call);
    if (failWith != null) throw EngineException(failWith!);
  }

  @override
  Future<EngineStatus> status() async {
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
  Future<String> diagnose() async => 'report';
  @override
  void close() {}
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
