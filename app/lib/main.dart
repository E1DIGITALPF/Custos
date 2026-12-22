import 'package:material_ui/material_ui.dart';

import 'engine.dart';
import 'home.dart';
import 'tutorial.dart';

void main() => runApp(CustosApp(engine: Engine()));

class CustosApp extends StatelessWidget {
  const CustosApp({super.key, required this.engine});

  final Engine engine;

  @override
  Widget build(BuildContext context) {
    const background = Color(0xFF0D1117);
    const surface = Color(0xFF161B22);
    final colors =
        ColorScheme.fromSeed(
          seedColor: const Color(0xFF3FB950),
          brightness: Brightness.dark,
        ).copyWith(
          surface: background,
          surfaceContainer: surface,
          primary: const Color(0xFF3FB950),
          onPrimary: background,
          error: const Color(0xFFF85149),
          onSurface: const Color(0xFFE6EDF3),
          onSurfaceVariant: const Color(0xFF9DA7B3),
        );
    return MaterialApp(
      title: 'Custos',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: colors,
        scaffoldBackgroundColor: background,
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
        ),
        inputDecorationTheme: const InputDecorationTheme(
          border: OutlineInputBorder(),
        ),
        snackBarTheme: const SnackBarThemeData(
          behavior: SnackBarBehavior.floating,
        ),
      ),
      home: FirstRun(engine: engine),
    );
  }
}

/// Shows the tutorial once. The home page comes after it, and with it the root prompt, so
/// people know what Magisk is asking about.
class FirstRun extends StatefulWidget {
  const FirstRun({super.key, required this.engine});

  final Engine engine;

  @override
  State<FirstRun> createState() => _FirstRunState();
}

class _FirstRunState extends State<FirstRun> {
  bool? _seen;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    var seen = true;
    try {
      seen = await widget.engine.tutorialSeen();
    } on Exception {
      // Never let the tutorial stand between someone and the way out of panic mode.
    }
    if (mounted) setState(() => _seen = seen);
  }

  void _done() {
    widget.engine.markTutorialSeen().ignore();
    setState(() => _seen = true);
  }

  @override
  Widget build(BuildContext context) => switch (_seen) {
    null => const Scaffold(),
    false => TutorialPage(onDone: _done),
    true => HomePage(engine: widget.engine),
  };
}
