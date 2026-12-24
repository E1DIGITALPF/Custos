import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'cards.dart';
import 'engine.dart';
import 'guide.dart';
import 'panic_button.dart';
import 'phrase_form.dart';
import 'settings.dart';
import 'strings.dart';
import 'tutorial.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key, required this.engine});

  final Engine engine;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> with WidgetsBindingObserver {
  static const _refreshEvery = Duration(seconds: 4);

  EngineStatus? _status;
  String? _version;
  String? _error;
  bool _busy = false;
  bool _refreshing = false;

  /// The PIN was entered, or was not needed, since the app was last opened.
  bool _unlocked = false;
  bool _forgotPin = false;
  int _visit = 0;

  /// Panic mode is never behind the PIN: its way out is the recovery phrase.
  bool get _locked {
    final status = _status;
    return status != null &&
        status.pinSet &&
        !_unlocked &&
        !status.hostile &&
        !status.lockdown;
  }

  Timer? _timer;

  Strings get _s => Strings.of(View.of(context).platformDispatcher.locale);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.engine.appVersion().then((version) {
      if (mounted) setState(() => _version = version);
    }).ignore();
    _resume();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    widget.engine.close();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _resume();
    } else if (state == AppLifecycleState.paused) {
      _timer?.cancel();
      _visit++;
      setState(() => _unlocked = _forgotPin = false);
      _hideIfLocked();
    }
  }

  /// Closes whatever is open over the home page, which shows the PIN box.
  void _hideIfLocked() {
    if (_locked) Navigator.of(context).popUntil((route) => route.isFirst);
  }

  void _resume() {
    _timer?.cancel();
    _timer = Timer.periodic(_refreshEvery, (_) {
      // Without root, wait for the person: every try may show a Magisk prompt.
      if (_error == null) _refresh();
    });
    _refresh();
  }

  Future<void> _refresh() async {
    if (_refreshing) return;
    _refreshing = true;
    final visit = _visit;
    try {
      final status = await widget.engine.status();
      if (mounted) {
        final wasLocked = _locked;
        setState(() {
          _status = status;
          _error = null;
          // Someone already inside keeps going when the PIN is switched on.
          if (!status.pinSet && visit == _visit) _unlocked = true;
        });
        if (!wasLocked) _hideIfLocked();
      }
    } on EngineException catch (e) {
      if (mounted) setState(() => _error = e.code);
    } finally {
      _refreshing = false;
    }
  }

  void _say(String text) {
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  Future<bool> _do(Future<void> Function() command, {String? done}) async {
    setState(() => _busy = true);
    var success = false;
    try {
      await command();
      success = true;
      if (mounted && done != null) _say(done);
    } on EngineException catch (e) {
      if (mounted) _say(_s.error(e.code));
    }
    await _refresh();
    if (mounted) setState(() => _busy = false);
    return success;
  }

  Future<void> _confirm(
    String title,
    String body,
    Future<void> Function() command, {
    String? done,
  }) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(_s.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(title),
          ),
        ],
      ),
    );
    if (yes == true) await _do(command, done: done);
  }

  void _useAppEngine() => _confirm(
    _s.useAppEngine,
    _s.useAppEngineBody,
    widget.engine.takeover,
    done: _s.rebootPending,
  );

  void _repeatTutorial() => Navigator.push(
    context,
    MaterialPageRoute<void>(
      builder: (page) => TutorialPage(onDone: () => Navigator.pop(page)),
    ),
  );

  void _editPhrase() => showSecretSheet(
    context,
    form: (close) => PhraseForm(
      strings: _s,
      action: _s.changePhrase,
      onSubmit: (phrase) async {
        final ok = await _do(
          () => widget.engine.setPhrase(phrase),
          done: _s.phraseSaved,
        );
        if (ok) close();
        return ok;
      },
    ),
  );

  /// Runs a command that proves who is there, and opens the app if it works.
  Future<bool> _unlock(Future<void> Function() command, {String? done}) {
    final visit = _visit;
    return _do(() async {
      await command();
      // Not if the person left the app in the meantime.
      if (visit == _visit) _unlocked = true;
      _forgotPin = false;
    }, done: done);
  }

  @override
  Widget build(BuildContext context) {
    final status = _status;
    return Scaffold(
      appBar: AppBar(
        title: Text.rich(
          TextSpan(
            text: 'Custos',
            children: [
              if (_version != null)
                TextSpan(
                  text: '  v$_version',
                  style: TextStyle(
                    fontSize: 14,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
            ],
          ),
        ),
        actions: [
          IconButton(
            tooltip: _s.guide,
            icon: const Icon(Icons.help_outline_rounded),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute<void>(builder: (_) => const GuidePage()),
            ),
          ),
          if (status != null && _error == null && !_locked) _menu(status),
        ],
      ),
      body: SafeArea(
        child: _error != null
            ? _failure(_error!)
            : status == null
            ? const Center(child: CircularProgressIndicator())
            : ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
                children: _content(status),
              ),
      ),
    );
  }

  Widget _menu(EngineStatus status) {
    final engine = widget.engine;
    final diagnostics = (
      Icons.content_copy_rounded,
      _s.copyDiagnostics,
      () => _do(() async {
        await Clipboard.setData(ClipboardData(text: await engine.diagnose()));
      }, done: _s.diagnosticsCopied),
    );
    final items = <(IconData, String, VoidCallback)>[
      if (status.owner == EngineOwner.app && !status.updateAvailable)
        (
          Icons.settings_rounded,
          _s.settings,
          () => Navigator.push(
            context,
            MaterialPageRoute<void>(
              builder: (_) => SettingsPage(engine: engine, strings: _s),
            ),
          ),
        ),
      (Icons.school_rounded, _s.tourMenu, _repeatTutorial),
      (
        Icons.system_update_rounded,
        _s.newVersions,
        () => _confirm(_s.newVersions, _s.newVersionsBody, () async {
          if (!await engine.openReleases() && mounted) _say(_s.noBrowser);
        }),
      ),
      diagnostics,
      if (status.owner == EngineOwner.app && status.phraseReady)
        (
          Icons.science_rounded,
          _s.panicTest,
          () => _confirm(_s.panicTest, _s.panicTestBody, engine.panicTest),
        ),
      if (status.owner == EngineOwner.module)
        (Icons.swap_horiz_rounded, _s.useAppEngine, _useAppEngine),
      if (status.owner == EngineOwner.app) ...[
        if (status.moduleInstalled && !status.moduleRunning)
          (
            Icons.delete_rounded,
            _s.removeModule,
            () => _confirm(
              _s.removeModule,
              _s.removeModuleBody,
              engine.removeModule,
              done: _s.moduleRemoved,
            ),
          ),
        if (status.moduleInstalled)
          (
            Icons.undo_rounded,
            _s.useModule,
            () => _confirm(
              _s.useModule,
              _s.useModuleBody,
              engine.handback,
              done: _s.rebootPending,
            ),
          ),
        (
          Icons.power_settings_new_rounded,
          _s.removeEngine,
          () => _confirm(
            _s.removeEngine,
            _s.removeEngineBody,
            engine.remove,
            done: _s.removed,
          ),
        ),
      ],
    ];
    return PopupMenuButton<VoidCallback>(
      enabled: !_busy,
      onSelected: (action) => action(),
      itemBuilder: (_) => [
        // In a panic only the report: it is when something may need explaining.
        for (final (icon, label, action)
            in status.hostile || status.lockdown ? [diagnostics] : items)
          PopupMenuItem(
            value: action,
            child: Row(
              children: [
                Icon(icon, size: 20),
                const SizedBox(width: 14),
                Expanded(child: Text(label)),
              ],
            ),
          ),
      ],
    );
  }

  Widget _failure(String code) => Center(
    child: Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            _s.error(code),
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          if (code == 'no_root') ...[
            const SizedBox(height: 12),
            Text(_s.noRootBody, textAlign: TextAlign.center),
          ],
          const SizedBox(height: 24),
          FilledButton(
            onPressed: () {
              setState(() {
                _error = null;
                _status = null;
              });
              _refresh();
            },
            child: Text(_s.retry),
          ),
        ],
      ),
    ),
  );

  List<Widget> _content(EngineStatus status) {
    final s = _s;
    final colors = Theme.of(context).colorScheme;

    if (status.lockdown) {
      return [
        _headline(Icons.lock_rounded, s.lockdown, s.lockdownBody, colors.error),
      ];
    }
    if (status.hostile) {
      return [
        // Dismissed later, once out of the panic
        if (status.missedBoots > 0) _notice(s.missedBoots(status.missedBoots)),
        _headline(
          Icons.gpp_maybe_rounded,
          s.hostile,
          s.hostileBody,
          colors.error,
        ),
        _form([
          Text(
            status.lockoutSeconds > 0
                ? s.lockedOut(status.lockoutSeconds)
                : s.attemptsLeft(status.attemptsLeft),
            style: TextStyle(
              color: status.attemptsLeft <= 1 || status.lockoutSeconds > 0
                  ? colors.error
                  : colors.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 12),
          PhraseForm(
            key: const ValueKey('recover'),
            strings: s,
            action: s.recover,
            confirm: false,
            enabled: status.lockoutSeconds == 0,
            onSubmit: (phrase) =>
                _unlock(() => widget.engine.recover(phrase), done: s.recovered),
          ),
        ]),
      ];
    }
    if (_locked) {
      return [
        _headline(
          Icons.lock_rounded,
          _forgotPin ? s.pinForgot : s.locked,
          _forgotPin ? s.pinForgotBody : s.lockedBody,
          colors.primary,
        ),
        _form([
          if (status.pinWait > 0) ...[
            Text(s.lockedOut(status.pinWait)),
            const SizedBox(height: 12),
          ],
          PhraseForm(
            key: ValueKey(_forgotPin ? 'forgot' : 'pin'),
            strings: s,
            action: _forgotPin ? s.pinRemove : s.open,
            confirm: false,
            pin: !_forgotPin,
            enabled: status.pinWait == 0,
            onSubmit: (secret) => _forgotPin
                ? _unlock(
                    () => widget.engine.resetPin(secret),
                    done: s.pinRemoved,
                  )
                : _unlock(() => widget.engine.checkPin(secret)),
          ),
          const SizedBox(height: 4),
          TextButton(
            onPressed: _busy
                ? null
                : () => setState(() => _forgotPin = !_forgotPin),
            child: Text(_forgotPin ? s.pinBack : s.pinForgot),
          ),
        ]),
        _panic(status),
      ];
    }
    if (status.owner == EngineOwner.none) {
      return [
        _headline(
          Icons.gpp_bad_rounded,
          s.notInstalled,
          status.phraseReady ? s.notInstalledReadyBody : s.notInstalledBody,
          amber,
        ),
        if (status.phraseReady)
          FilledButton(
            onPressed: _busy
                ? null
                : () => _do(widget.engine.setup, done: s.activated),
            child: Text(s.activate),
          )
        else
          _form([
            PhraseForm(
              key: const ValueKey('setup'),
              strings: s,
              action: s.activate,
              onSubmit: (phrase) =>
                  _do(() => widget.engine.setup(phrase), done: s.activated),
            ),
          ]),
      ];
    }
    return [
      if (status.stateUnreadable)
        _headline(Icons.gpp_maybe_rounded, s.partial, s.unreadableBody, amber)
      else if (!status.allRunning)
        _headline(Icons.gpp_maybe_rounded, s.partial, s.partialBody, amber)
      else if (status.state == 'ALERT')
        _headline(Icons.shield_rounded, s.alert, s.alertBody, amber)
      else
        _headline(
          Icons.shield_rounded,
          s.protected,
          s.protectedBody,
          colors.primary,
        ),
      if (!status.allRunning && status.owner == EngineOwner.module)
        _notice(s.moduleFault, action: s.useAppEngine, onAction: _useAppEngine),
      if (status.missedBoots > 0)
        _notice(
          s.missedBoots(status.missedBoots),
          action: s.tourFinish,
          onAction: () => _do(widget.engine.forgetMissedBoots),
        ),
      if (status.rebootPending) _notice(s.rebootPending),
      if (status.updateAvailable && !status.rebootPending)
        _notice(
          s.updateAvailable,
          action: s.update,
          onAction: () => _do(widget.engine.setup, done: s.updated),
        ),
      _panic(status),
      _monitor(Icons.touch_app_rounded, s.triggers, status.triggersRunning),
      _monitor(Icons.usb_off_rounded, s.usb, status.usbRunning),
      _monitor(Icons.developer_mode_rounded, s.adb, status.adbRunning),
      OptionCard(
        icon: Icons.key_rounded,
        title: s.phraseRow,
        value: status.phraseReady ? s.phraseOk : s.phraseMissing,
        bad: !status.phraseReady,
        link: status.phraseReady ? s.changePhrase : s.choosePhrase,
        onTap: _busy ? null : _editPhrase,
      ),
      OptionCard(
        icon: Icons.memory_rounded,
        title: s.engineRow,
        value: status.owner == EngineOwner.module
            ? s.engineModule
            : '${s.engineApp} · ${status.appEngineVersion}',
      ),
    ];
  }

  Widget _form(List<Widget> children) => Panel(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: children,
    ),
  );

  Widget _monitor(IconData icon, String title, bool running) => OptionCard(
    icon: icon,
    title: title,
    value: running ? _s.running : _s.stopped,
    bad: !running,
  );

  Widget _panic(EngineStatus status) => Panel(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PanicButton(
          label: _s.panic,
          onPanic: status.phraseReady && !_busy
              ? () => _do(widget.engine.panic)
              : null,
        ),
        const SizedBox(height: 12),
        Text(
          status.phraseReady ? _s.panicBody : _s.panicNeedsPhrase,
          style: TextStyle(
            fontSize: 15,
            height: 1.35,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    ),
  );

  Widget _headline(IconData icon, String title, String body, Color color) =>
      HeadlineCard(icon: icon, title: title, body: body, color: color);

  Widget _notice(String text, {String? action, VoidCallback? onAction}) =>
      Panel(
        border: amber,
        padding: EdgeInsets.fromLTRB(16, 16, 16, action == null ? 16 : 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(text, style: const TextStyle(fontSize: 15, height: 1.35)),
            if (action != null)
              TextButton(
                style: TextButton.styleFrom(padding: EdgeInsets.zero),
                onPressed: _busy ? null : onAction,
                child: Text(action),
              ),
          ],
        ),
      );
}
