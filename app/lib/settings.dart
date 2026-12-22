import 'package:material_ui/material_ui.dart';

import 'engine.dart';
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
      if (mounted) setState(() => _settings = settings);
    } on EngineException catch (e) {
      if (mounted) setState(() => _error = e.code);
    }
  }

  Future<void> _set(String name, bool on) async {
    setState(() => _busy = true);
    try {
      await widget.engine.setSetting(name, on);
    } on EngineException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
          ..clearSnackBars()
          ..showSnackBar(SnackBar(content: Text(widget.strings.error(e.code))));
      }
    }
    await _load(); // show what the engine stored
    if (mounted) setState(() => _busy = false);
  }

  Widget _switch(String name, String title, String body, bool value) =>
      SwitchListTile(
        title: Text(title),
        subtitle: Text(body),
        value: value,
        onChanged: _busy ? null : (on) => _set(name, on),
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
                children: [
                  _switch(
                    'volume_down',
                    s.volumeTrigger,
                    s.volumeTriggerBody,
                    settings.volumeDown,
                  ),
                  _switch(
                    'sim_removed',
                    s.simTrigger,
                    s.simTriggerBody,
                    settings.simRemoved,
                  ),
                  _switch(
                    'panic_reboot',
                    s.panicReboot,
                    s.panicRebootBody,
                    settings.panicReboot,
                  ),
                ],
              ),
      ),
    );
  }
}
