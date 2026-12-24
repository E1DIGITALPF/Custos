import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'cards.dart';
import 'engine.dart';
import 'home.dart';
import 'tutorial.dart';

void main() {
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks([
      'IBM Plex Sans',
    ], await rootBundle.loadString('assets/fonts/OFL.txt'));
  });
  runApp(CustosApp(engine: Engine()));
}

class CustosApp extends StatelessWidget {
  const CustosApp({super.key, required this.engine});

  final Engine engine;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Custos',
      debugShowCheckedModeBanner: false,
      theme: _theme(),
      home: FirstRun(engine: engine),
    );
  }
}

ThemeData _theme() {
  const background = Color(0xFF0A0F16);
  const card = Color(0xFF171C23);
  const text = Color(0xFFF2F5F8);
  const muted = Color(0xFF8F98A3);
  const green = Color(0xFF3FB950);
  final colors =
      ColorScheme.fromSeed(
        seedColor: green,
        brightness: Brightness.dark,
      ).copyWith(
        surface: background,
        surfaceContainer: card,
        surfaceContainerLow: card,
        surfaceContainerHigh: const Color(0xFF1E242D),
        primary: green,
        onPrimary: background,
        secondary: const Color(0xFF5B8DEF),
        error: const Color(0xFFF85149),
        onSurface: text,
        onSurfaceVariant: muted,
        outline: const Color(0xFF39424E),
        outlineVariant: const Color(0xFF262D37),
      );
  final rounded = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(cardRadius),
  );
  const button = TextStyle(
    fontFamily: 'IBM Plex Sans',
    fontSize: 16,
    fontWeight: FontWeight.w600,
  );
  return ThemeData(
    colorScheme: colors,
    fontFamily: 'IBM Plex Sans',
    scaffoldBackgroundColor: background,
    appBarTheme: const AppBarTheme(
      centerTitle: true,
      backgroundColor: background,
      scrolledUnderElevation: 0,
      titleTextStyle: TextStyle(
        fontFamily: 'IBM Plex Sans',
        fontSize: 19,
        fontWeight: FontWeight.w600,
        color: text,
      ),
    ),
    actionIconTheme: ActionIconThemeData(
      backButtonIconBuilder: (_) =>
          const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size.fromHeight(52),
        shape: rounded,
        textStyle: button,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size.fromHeight(52),
        shape: rounded,
        textStyle: button,
      ),
    ),
    // Off is white with the knob on the left, on is green with it on the right.
    switchTheme: SwitchThemeData(
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
      padding: EdgeInsets.zero,
      thumbColor: const WidgetStatePropertyAll(background),
      thumbIcon: const WidgetStatePropertyAll(Icon(null)),
      trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
      trackColor: WidgetStateProperty.resolveWith((states) {
        final color = states.contains(WidgetState.selected) ? green : text;
        return states.contains(WidgetState.disabled)
            ? color.withValues(alpha: 0.5)
            : color;
      }),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: background,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(cardRadius),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(cardRadius),
        borderSide: BorderSide(color: colors.outline),
      ),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: colors.surfaceContainerHigh,
      shape: rounded,
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: colors.surfaceContainerHigh,
      shape: rounded,
      titleTextStyle: const TextStyle(
        fontFamily: 'IBM Plex Sans',
        fontSize: 21,
        fontWeight: FontWeight.w600,
        color: text,
      ),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      shape: rounded,
    ),
  );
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
