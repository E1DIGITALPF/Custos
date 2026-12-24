import 'package:material_ui/material_ui.dart';

import 'cards.dart';
import 'engine.dart';
import 'phrase_form.dart';
import 'strings.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key, required this.engine, required this.strings});

  final Engine engine;
  final Strings strings;

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  EngineSettings? _settings;
  bool _pin = false;
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final settings = await widget.engine.settings();
      final status = await widget.engine.status();
      if (mounted) {
        setState(() {
          _settings = settings;
          _pin = status.pinSet;
        });
      }
    } on EngineException catch (e) {
      if (mounted) setState(() => _error = e.code);
    }
  }

  void _say(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  Future<bool> _do(Future<void> Function() command, String? done) async {
    setState(() => _busy = true);
    var success = false;
    try {
      await command();
      success = true;
      if (done != null) _say(done);
    } on EngineException catch (e) {
      _say(widget.strings.error(e.code));
    }
    await _load(); // show what the engine stored
    if (mounted) setState(() => _busy = false);
    return success;
  }

  void _setPin(bool on) {
    final s = widget.strings;
    if (!on) {
      _do(widget.engine.clearPin, s.pinRemoved);
      return;
    }
    showSecretSheet(
      context,
      text: s.pinAdvice,
      form: (close) => PhraseForm(
        strings: s,
        action: s.pinSave,
        pin: true,
        onSubmit: (pin) async {
          final ok = await _do(() => widget.engine.setPin(pin), s.pinSaved);
          if (ok) close();
          return ok;
        },
      ),
    );
  }

  Widget _switch(
    String name,
    IconData icon,
    String title,
    String body,
    bool value,
  ) => SwitchCard(
    icon: icon,
    title: title,
    body: body,
    value: value,
    onChanged: _busy
        ? null
        : (on) => _do(() => widget.engine.setSetting(name, on), null),
  );

  @override
  Widget build(BuildContext context) {
    final s = widget.strings;
    final settings = _settings;
    return Scaffold(
      appBar: AppBar(title: Text(s.settings)),
      body: SafeArea(
        child: _error != null
            ? Center(child: Text(s.error(_error!)))
            : settings == null
            ? const Center(child: CircularProgressIndicator())
            : ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
                children: [
                  _switch(
                    'volume_down',
                    Icons.volume_down_rounded,
                    s.volumeTrigger,
                    s.volumeTriggerBody,
                    settings.volumeDown,
                  ),
                  _switch(
                    'sim_removed',
                    Icons.sim_card_rounded,
                    s.simTrigger,
                    s.simTriggerBody,
                    settings.simRemoved,
                  ),
                  _switch(
                    'panic_reboot',
                    Icons.restart_alt_rounded,
                    s.panicReboot,
                    s.panicRebootBody,
                    settings.panicReboot,
                  ),
                  SwitchCard(
                    icon: Icons.pin_rounded,
                    title: s.pinSwitch,
                    body: s.pinSwitchBody,
                    value: _pin,
                    onChanged: _busy ? null : _setPin,
                  ),
                ],
              ),
      ),
    );
  }
}
