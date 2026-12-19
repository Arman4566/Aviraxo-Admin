import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AccentOption {
  const AccentOption(this.id, this.label, this.light, this.dark);
  final String id;
  final String label;
  final Color light; // primary colour in light mode
  final Color dark; // primary colour in dark mode
}

const List<AccentOption> accentOptions = [
  AccentOption('orange', 'Aviraxo orange', Color(0xFFEA580C), Color(0xFFFB923C)),
  AccentOption('blue', 'Blue', Color(0xFF1E88E5), Color(0xFF64B5F6)),
  AccentOption('indigo', 'Indigo', Color(0xFF4F46E5), Color(0xFF818CF8)),
  AccentOption('teal', 'Teal', Color(0xFF0D9488), Color(0xFF2DD4BF)),
];

/// Light / dark / system mode and the accent colour. Saved on the phone.
class ThemeController extends ChangeNotifier {
  ThemeController._();
  static final ThemeController I = ThemeController._();

  ThemeMode mode = ThemeMode.light;
  String accentId = 'orange';

  AccentOption get accent => accentOptions.firstWhere((a) => a.id == accentId, orElse: () => accentOptions.first);

  Future<void> load() async {
    try {
      final sp = await SharedPreferences.getInstance();
      mode = switch (sp.getString('theme_mode')) {
        'dark' => ThemeMode.dark,
        'system' => ThemeMode.system,
        _ => ThemeMode.light,
      };
      accentId = sp.getString('theme_accent') ?? 'orange';
    } catch (_) {}
  }

  Future<void> setMode(ThemeMode m) async {
    mode = m;
    notifyListeners();
    try {
      (await SharedPreferences.getInstance()).setString('theme_mode', m.name);
    } catch (_) {}
  }

  Future<void> setAccent(String id) async {
    accentId = id;
    notifyListeners();
    try {
      (await SharedPreferences.getInstance()).setString('theme_accent', id);
    } catch (_) {}
  }

  ThemeData build(Brightness b) {
    final dark = b == Brightness.dark;
    final primary = dark ? accent.dark : accent.light;
    final scheme = ColorScheme.fromSeed(seedColor: accent.light, brightness: b).copyWith(
      primary: primary,
      onPrimary: dark ? const Color(0xFF1C1917) : Colors.white,
    );
    return ThemeData(
      useMaterial3: true,
      brightness: b,
      colorScheme: scheme,
      scaffoldBackgroundColor: dark ? const Color(0xFF121212) : const Color(0xFFF7F9FC),
      appBarTheme: AppBarTheme(
        backgroundColor: dark ? const Color(0xFF1E1E1E) : primary,
        foregroundColor: Colors.white,
        centerTitle: true,
        titleTextStyle: const TextStyle(fontWeight: FontWeight.w900, fontSize: 18, color: Colors.white),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: dark ? const Color(0xFF1E1E1E) : Colors.white,
        indicatorColor: primary.withValues(alpha: dark ? 0.30 : 0.18),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(backgroundColor: primary, foregroundColor: scheme.onPrimary),
    );
  }
}

/// Colours that follow light / dark mode, for screens that used fixed colours before.
extension AppColors on BuildContext {
  bool get isDark => Theme.of(this).brightness == Brightness.dark;
  Color get pageBg => isDark ? const Color(0xFF121212) : const Color(0xFFF7F9FC);
  Color get cardBg => isDark ? const Color(0xFF1E1E1E) : Colors.white;
  Color get line => isDark ? const Color(0x33FFFFFF) : Colors.black12;
  Color get muted => isDark ? const Color(0xB3FFFFFF) : Colors.black54;
}
