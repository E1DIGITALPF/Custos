import 'package:material_ui/material_ui.dart';

import 'panic_button.dart';
import 'phrase_form.dart';
import 'strings.dart';

/// Explains Custos to someone who has never used it, with a rehearsal of panic mode.
///
/// It gets no engine on purpose: nothing in here can start panic mode, use up an attempt
/// or ask for root.
class TutorialPage extends StatefulWidget {
  const TutorialPage({super.key, required this.onDone});

  /// Called when the person finishes or skips.
  final VoidCallback onDone;

  @override
  State<TutorialPage> createState() => _TutorialPageState();
}

enum _Practice { ready, panic, done }

class _TutorialPageState extends State<TutorialPage> {
  static const _slide = Duration(milliseconds: 250);
  static const _amber = Color(0xFFD29922);

  final _pages = PageController();
  int _page = 0;
  _Practice _practice = _Practice.ready;
  bool _wrong = false;

  Strings get _s => Strings.of(View.of(context).platformDispatcher.locale);

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  void _go(int page) {
    FocusScope.of(context).unfocus();
    _pages.animateToPage(page, duration: _slide, curve: Curves.easeOut);
  }

  @override
  Widget build(BuildContext context) {
    final s = _s;
    final colors = Theme.of(context).colorScheme;
    final pages = [
      _info(Icons.shield, colors.primary, s.tourWelcome, [
        (Icons.usb_off, s.tourWelcomeUsb),
        (Icons.battery_charging_full, s.tourWelcomeCharge),
        (Icons.touch_app, s.tourWelcomePanic),
      ]),
      _info(Icons.gpp_maybe, colors.error, s.tourPanic, [
        (Icons.touch_app, s.tourPanicButton),
        (Icons.volume_down, s.tourPanicVolume),
        (Icons.lock, s.tourPanicEffect),
      ], warning: s.tourPanicWarning),
      _info(Icons.key, _amber, s.tourPhrase, [
        (Icons.psychology, s.tourPhraseMemorize),
        (Icons.visibility_off, s.tourPhraseSecret),
        (Icons.hourglass_bottom, s.tourPhraseForgot),
      ], warning: s.tourPhraseWarning),
      _rehearsal(s, colors),
      _info(Icons.flag, colors.primary, s.tourStart, [
        (Icons.admin_panel_settings, s.tourStartRoot),
        (Icons.key, s.tourStartPhrase),
        (Icons.verified_user, s.tourStartCheck),
        (Icons.more_vert, s.tourStartMenu),
      ]),
    ];
    final last = _page == pages.length - 1;
    return PopScope(
      canPop: _page == 0,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) _go(_page - 1);
      },
      child: Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: false,
          title: Text(
            s.tourStep(_page + 1, pages.length),
            style: TextStyle(fontSize: 14, color: colors.onSurfaceVariant),
          ),
          actions: [
            // Always at hand: someone may open the app to leave panic mode.
            if (!last)
              TextButton(onPressed: widget.onDone, child: Text(s.tourSkip)),
          ],
        ),
        body: SafeArea(
          child: Column(
            children: [
              LinearProgressIndicator(
                value: (_page + 1) / pages.length,
                backgroundColor: colors.surfaceContainer,
              ),
              Expanded(
                child: PageView(
                  controller: _pages,
                  onPageChanged: (page) => setState(() => _page = page),
                  children: pages,
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                child: Row(
                  children: [
                    if (_page > 0) ...[
                      TextButton(
                        onPressed: () => _go(_page - 1),
                        child: Text(s.tourBack),
                      ),
                      const SizedBox(width: 12),
                    ],
                    Expanded(
                      child: FilledButton(
                        onPressed: last ? widget.onDone : () => _go(_page + 1),
                        child: Text(last ? s.tourFinish : s.tourNext),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _info(
    IconData icon,
    Color color,
    String title,
    List<(IconData, String)> points, {
    String? warning,
  }) => _scroll([
    ..._heading(icon, color, title),
    for (final (icon, text) in points)
      Padding(
        padding: const EdgeInsets.only(top: 20),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: Theme.of(context).colorScheme.onSurfaceVariant),
            const SizedBox(width: 16),
            Expanded(child: Text(text, style: const TextStyle(fontSize: 16))),
          ],
        ),
      ),
    if (warning != null) _box(warning, Theme.of(context).colorScheme.error),
  ]);

  Widget _rehearsal(Strings s, ColorScheme colors) => _scroll([
    ...switch (_practice) {
      _Practice.ready => [
        ..._heading(Icons.school, colors.primary, s.tourTry),
        _box(s.tourTrySafe, colors.primary),
        const SizedBox(height: 24),
        PanicButton(
          label: s.tourTryButton,
          onPanic: () => setState(() => _practice = _Practice.panic),
        ),
        const SizedBox(height: 12),
        Text(s.tourTryHint, style: TextStyle(color: colors.onSurfaceVariant)),
      ],
      _Practice.panic => [
        ..._heading(Icons.gpp_maybe, colors.error, s.tourTryPanic),
        _box(s.tourTryPanicBody, colors.primary),
        const SizedBox(height: 24),
        Text(
          s.tourTryPhrase(Strings.practicePhrase),
          style: const TextStyle(fontSize: 16),
        ),
        const SizedBox(height: 16),
        PhraseForm(
          strings: s,
          action: s.recover,
          confirm: false,
          onSubmit: (phrase) async {
            final right = phrase.toLowerCase() == Strings.practicePhrase;
            setState(() {
              _wrong = !right;
              if (right) _practice = _Practice.done;
            });
            if (right) FocusScope.of(context).unfocus();
            return right;
          },
        ),
        if (_wrong)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Text(s.tourTryWrong, style: TextStyle(color: colors.error)),
          ),
      ],
      _Practice.done => [
        ..._heading(Icons.check_circle, colors.primary, s.tourTryDone),
        const SizedBox(height: 16),
        Text(s.tourTryDoneBody, style: const TextStyle(fontSize: 16)),
        const SizedBox(height: 16),
        OutlinedButton(
          onPressed: () => setState(() => _practice = _Practice.ready),
          child: Text(s.tourTryAgain),
        ),
      ],
    },
  ]);

  Widget _scroll(List<Widget> children) => SingleChildScrollView(
    padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: children,
    ),
  );

  List<Widget> _heading(IconData icon, Color color, String title) => [
    Align(
      alignment: AlignmentDirectional.centerStart,
      child: Icon(icon, size: 56, color: color),
    ),
    const SizedBox(height: 12),
    Text(
      title,
      style: Theme.of(context).textTheme.headlineMedium
          ?.copyWith(fontWeight: FontWeight.w700),
    ),
  ];

  Widget _box(String text, Color color) => Container(
    margin: const EdgeInsets.only(top: 24),
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.surfaceContainer,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: color),
    ),
    child: Text(text, style: const TextStyle(fontSize: 16)),
  );
}
