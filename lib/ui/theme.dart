import 'package:flutter/material.dart';

const brandPetrol = Color(0xFF102D2C);
const brandLime = Color(0xFFC9EF82);
const brandPaper = Color(0xFFF7F7F0);

ThemeData prumoTheme(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  final colors =
      ColorScheme.fromSeed(
        seedColor: const Color(0xFF236459),
        brightness: brightness,
      ).copyWith(
        primary: dark ? brandLime : const Color(0xFF185E51),
        onPrimary: dark ? brandPetrol : Colors.white,
        primaryContainer: dark
            ? const Color(0xFF28473D)
            : const Color(0xFFE0F0CA),
        onPrimaryContainer: dark ? const Color(0xFFE5F7DA) : brandPetrol,
        surface: dark ? const Color(0xFF101E1D) : brandPaper,
        surfaceContainerLow: dark
            ? const Color(0xFF192826)
            : const Color(0xFFFFFFFB),
        surfaceContainer: dark
            ? const Color(0xFF1E302D)
            : const Color(0xFFF0F1E9),
        surfaceContainerHigh: dark
            ? const Color(0xFF273B36)
            : const Color(0xFFE8EBE0),
        onSurface: dark ? const Color(0xFFE8EFE8) : const Color(0xFF152F2C),
        onSurfaceVariant: dark
            ? const Color(0xFFB9CCC1)
            : const Color(0xFF4E6259),
        outline: dark ? const Color(0xFF748B7E) : const Color(0xFF697D71),
        outlineVariant: dark
            ? const Color(0xFF3B5147)
            : const Color(0xFFD3DACC),
      );
  final base = ThemeData(useMaterial3: true, colorScheme: colors);
  final fieldBorder = OutlineInputBorder(
    borderRadius: BorderRadius.circular(12),
    borderSide: BorderSide(color: colors.outlineVariant),
  );
  final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(12));

  return base.copyWith(
    textTheme: base.textTheme.copyWith(
      headlineLarge: base.textTheme.headlineLarge!.copyWith(
        fontWeight: FontWeight.w800,
        letterSpacing: -1.3,
        height: 1.12,
      ),
      headlineMedium: base.textTheme.headlineMedium!.copyWith(
        fontWeight: FontWeight.w700,
        letterSpacing: -.7,
        height: 1.16,
      ),
      titleLarge: base.textTheme.titleLarge!.copyWith(
        fontWeight: FontWeight.w700,
        letterSpacing: -.4,
      ),
      titleMedium: base.textTheme.titleMedium!.copyWith(
        fontWeight: FontWeight.w700,
      ),
      bodyLarge: base.textTheme.bodyLarge!.copyWith(height: 1.38),
      bodyMedium: base.textTheme.bodyMedium!.copyWith(height: 1.38),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: colors.surface,
      surfaceTintColor: Colors.transparent,
      scrolledUnderElevation: 0,
      centerTitle: false,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: colors.surfaceContainerLow,
      border: fieldBorder,
      enabledBorder: fieldBorder,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        shape: shape,
        minimumSize: const Size(48, 48),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        shape: shape,
        minimumSize: const Size(48, 48),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      height: 68,
      backgroundColor: colors.surfaceContainerLow,
      indicatorColor: colors.primaryContainer,
      labelTextStyle: const WidgetStatePropertyAll(
        TextStyle(fontWeight: FontWeight.w600, fontSize: 12),
      ),
    ),
    dividerTheme: DividerThemeData(color: colors.outlineVariant, space: 1),
    snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
  );
}

class BrandMark extends StatelessWidget {
  const BrandMark({super.key, this.size = 40});

  final double size;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(size * .26),
    child: ColoredBox(
      color: brandPetrol,
      child: Image.asset(
        'assets/brand/prumo-mark.png',
        width: size,
        height: size,
        excludeFromSemantics: true,
      ),
    ),
  );
}

class ThemeToggleButton extends StatelessWidget {
  const ThemeToggleButton({
    super.key,
    required this.onPressed,
    this.foregroundColor,
  });

  final VoidCallback onPressed;
  final Color? foregroundColor;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return IconButton(
      style: IconButton.styleFrom(foregroundColor: foregroundColor),
      onPressed: onPressed,
      tooltip: dark ? 'Ativar tema claro' : 'Ativar tema escuro',
      icon: Icon(dark ? Icons.light_mode_outlined : Icons.dark_mode_outlined),
    );
  }
}
