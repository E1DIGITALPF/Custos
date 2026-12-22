import 'package:material_ui/material_ui.dart';

import 'engine.dart';
import 'home.dart';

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
      home: HomePage(engine: engine),
    );
  }
}
