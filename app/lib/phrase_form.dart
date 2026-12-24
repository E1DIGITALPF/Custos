import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'engine.dart';
import 'strings.dart';

/// Asks for the recovery phrase: twice when choosing a new one, once to
/// leave panic mode. With [pin], asks for the app's PIN in the same way.
class PhraseForm extends StatefulWidget {
  const PhraseForm({
    super.key,
    required this.strings,
    required this.action,
    required this.onSubmit,
    this.confirm = true,
    this.pin = false,
    this.enabled = true,
  });

  final Strings strings;
  final String action;
  final bool confirm;
  final bool pin;
  final bool enabled;

  /// Returns true when the phrase was accepted.
  final Future<bool> Function(String phrase) onSubmit;

  @override
  State<PhraseForm> createState() => _PhraseFormState();
}

class _PhraseFormState extends State<PhraseForm> {
  final _phrase = TextEditingController();
  final _again = TextEditingController();
  bool _hidden = true;
  bool _busy = false;
  String? _problem;

  @override
  void initState() {
    super.initState();
    Engine.setSecure(true).ignore();
  }

  @override
  void dispose() {
    Engine.setSecure(false).ignore();
    _phrase.dispose();
    _again.dispose();
    super.dispose();
  }

  String? _check(String phrase) {
    final s = widget.strings;
    if (widget.pin) {
      if (phrase.length < 4) return s.pinShort;
      return widget.confirm && phrase != _again.text ? s.pinMismatch : null;
    }
    // An existing phrase may be shorter: the module accepts 6 characters.
    if (!widget.confirm) return phrase.isEmpty ? s.phraseShort : null;
    if (phrase.length < 8) return s.phraseShort;
    // Android's shells disagree on how `echo` treats it, so the hash could differ.
    if (phrase.contains(r'\')) return s.phraseBackslash;
    if (phrase != _again.text.trim()) return s.phraseMismatch;
    return null;
  }

  Future<void> _submit() async {
    final phrase = _phrase.text.trim();
    final problem = _check(phrase);
    setState(() => _problem = problem);
    if (problem != null || _busy) return;
    setState(() => _busy = true);
    final accepted = await widget.onSubmit(phrase);
    if (!mounted) return;
    setState(() => _busy = false);
    if (accepted || widget.pin) {
      _phrase.clear();
      _again.clear();
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.strings;
    final ready = widget.enabled && !_busy;
    // Its own container, or screen readers would join it with the text around it.
    Widget field(TextEditingController text, String label, {Widget? eye}) =>
        Semantics(
          container: true,
          child: TextField(
            controller: text,
            enabled: ready,
            obscureText: _hidden,
            keyboardType: widget.pin ? TextInputType.number : null,
            inputFormatters: [
              if (widget.pin) FilteringTextInputFormatter.digitsOnly,
            ],
            autocorrect: false,
            enableSuggestions: false,
            enableIMEPersonalizedLearning: false,
            decoration: InputDecoration(labelText: label, suffixIcon: eye),
            onSubmitted: widget.confirm ? null : (_) => _submit(),
          ),
        );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        field(
          _phrase,
          widget.pin ? s.pinLabel : s.phraseLabel,
          eye: IconButton(
            tooltip: _hidden ? s.show : s.hide,
            icon: Icon(_hidden ? Icons.visibility : Icons.visibility_off),
            onPressed: () => setState(() => _hidden = !_hidden),
          ),
        ),
        if (widget.confirm) ...[
          const SizedBox(height: 12),
          field(_again, widget.pin ? s.pinAgain : s.phraseAgain),
        ],
        if (_problem != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              _problem!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ),
        const SizedBox(height: 16),
        FilledButton(
          onPressed: ready ? _submit : null,
          child: _busy
              ? const SizedBox.square(
                  dimension: 22,
                  child: CircularProgressIndicator(strokeWidth: 2.5),
                )
              : Text(widget.action),
        ),
      ],
    );
  }
}

/// Shows a [PhraseForm] over the page, with room for the keyboard. The form gets a function
/// that closes the sheet.
void showSecretSheet(
  BuildContext context, {
  String? text,
  required Widget Function(VoidCallback close) form,
}) {
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (sheet) => Padding(
      padding: EdgeInsets.fromLTRB(
        24,
        24,
        24,
        24 + MediaQuery.viewInsetsOf(sheet).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (text != null) ...[Text(text), const SizedBox(height: 16)],
          form(() {
            if (sheet.mounted) Navigator.pop(sheet);
          }),
        ],
      ),
    ),
  );
}
