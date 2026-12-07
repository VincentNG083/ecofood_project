import 'package:material_ui/material_ui.dart';
import 'services/food_api_service.dart';
import 'screens/main_shell_screen.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const EcofoodApp());
}

/// Hệ thống Design Tokens theo phong cách NoWaste: Sage Mist & Nordic Pantry
class AppTokens {
  // Brand & Semantic Colors
  static const Color primary = Color(0xFF1F6E58);       // Xanh lá xô thơm đậm
  static const Color primaryLight = Color(0xFF34A081);  // Xanh lá tươi
  static const Color primaryDark = Color(0xFF144D3D);   // Xanh rừng sâu
  static const Color secondary = Color(0xFF0284C7);     // Xanh băng ngăn đông
  static const Color fridgeMint = Color(0xFF0F9D7E);    // Xanh bạc hà ngăn mát
  static const Color pantryAmber = Color(0xFFD97706);   // Vàng cát tủ khô

  // Freshness Traffic Light Colors
  static const Color freshGreen = Color(0xFF15803D);
  static const Color freshGreenBg = Color(0xFFDCFCE7);
  static const Color soonAmber = Color(0xFFB45309);
  static const Color soonAmberBg = Color(0xFFFEF3C7);
  static const Color warning = Color(0xFFE07A2F);
  static const Color danger = Color(0xFFDC2626);
  static const Color dangerBg = Color(0xFFFEE2E2);

  // Light Mode Palette (Sage Mist - không dùng nền trắng tinh chói mắt)
  static const Color lightBg = Color(0xFFEBF1ED);
  static const Color lightSurface = Color(0xFFF7FAF8);
  static const Color lightCard = Color(0xFFFFFFFF);
  static const Color lightBorder = Color(0xFFD5E2DA);
  static const Color lightText = Color(0xFF15241E);
  static const Color lightSubtext = Color(0xFF526960);

  // Dark Mode Palette (Deep Pine)
  static const Color darkBg = Color(0xFF0F1815);
  static const Color darkSurface = Color(0xFF172520);
  static const Color darkCard = Color(0xFF1E302A);
  static const Color darkBorder = Color(0xFF2B4138);
  static const Color darkText = Color(0xFFECF5F0);
  static const Color darkSubtext = Color(0xFF93ACA1);

  static const double radiusSm = 12.0;
  static const double radiusMd = 18.0;
  static const double radiusLg = 24.0;
  static const double radiusPill = 999.0;

  static Color tint(Color c, double opacity) =>
      c.withAlpha((opacity.clamp(0.0, 1.0) * 255).round());

  static Color bgOf(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? darkBg : lightBg;

  static Color surfaceOf(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
          ? darkSurface
          : lightSurface;

  static Color cardOf(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? darkCard : lightCard;

  static Color borderOf(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
          ? darkBorder
          : lightBorder;

  static Color textOf(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? darkText : lightText;

  static Color subtextOf(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
          ? darkSubtext
          : lightSubtext;

  static ThemeData buildTheme(Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    final bg = isDark ? darkBg : lightBg;
    final surface = isDark ? darkSurface : lightSurface;
    final border = isDark ? darkBorder : lightBorder;
    final text = isDark ? darkText : lightText;
    final subtext = isDark ? darkSubtext : lightSubtext;
    final accentPrimary = isDark ? primaryLight : primary;

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      scaffoldBackgroundColor: bg,
      colorScheme: ColorScheme.fromSeed(
        seedColor: primary,
        brightness: brightness,
        primary: accentPrimary,
        secondary: secondary,
        surface: surface,
      ),
      textTheme: TextTheme(
        headlineMedium: TextStyle(
          color: text,
          fontSize: 22,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.3,
        ),
        titleLarge: TextStyle(
          color: text,
          fontSize: 18,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.2,
        ),
        titleMedium: TextStyle(
          color: text,
          fontSize: 15.5,
          fontWeight: FontWeight.w700,
        ),
        bodyMedium: TextStyle(
          color: text,
          fontSize: 14,
          height: 1.5,
        ),
        bodySmall: TextStyle(
          color: subtext,
          fontSize: 12.5,
          height: 1.4,
        ),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: bg,
        foregroundColor: text,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          color: text,
          fontSize: 19,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.3,
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: surface,
        selectedColor: tint(accentPrimary, 0.16),
        side: BorderSide(color: border),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusPill),
        ),
        labelStyle: TextStyle(
          color: text,
          fontWeight: FontWeight.w600,
          fontSize: 13,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surface,
        hintStyle: TextStyle(color: subtext, fontSize: 13.5),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusMd),
          borderSide: BorderSide(color: border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusMd),
          borderSide: BorderSide(color: border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusMd),
          borderSide: BorderSide(color: accentPrimary, width: 1.8),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: surface,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
        ),
      ),
    );
  }
}

class EcofoodApp extends StatefulWidget {
  const EcofoodApp({super.key});

  @override
  State<EcofoodApp> createState() => _EcofoodAppState();
}

class _EcofoodAppState extends State<EcofoodApp> {
  final FoodApiService _apiService = FoodApiService();

  @override
  void dispose() {
    _apiService.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _apiService,
      builder: (context, _) {
        return MaterialApp(
          title: 'ECOFOOD - Quản lý & Bảo quản thực phẩm',
          debugShowCheckedModeBanner: false,
          themeMode: _apiService.themeMode,
          theme: AppTokens.buildTheme(Brightness.light),
          darkTheme: AppTokens.buildTheme(Brightness.dark),
          home: MainShellScreen(apiService: _apiService),
        );
      },
    );
  }
}
