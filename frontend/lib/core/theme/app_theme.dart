import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/material.dart';

class AppTheme {
  const AppTheme._();

  static const _canvas = Color(0xFF0F172A);
  static const _surface = Color(0xFF1E293B);
  static const _raisedSurface = Color(0xFF334155);
  static const _lightCanvas = Color(0xFFF5F7FB);
  static const _lightSurface = Colors.white;
  static const _lightText = Color(0xFF111827);
  static const _lightMuted = Color(0xFF4B5563);
  static const _lightHint = Color(0xFF6B7280);
  static const _lightBorder = Color(0xFFCBD5E1);
  static const _amber = Color(0xFFF59E0B);
  static const _ink = Color(0xFFF3F4F6);
  static const _muted = Color(0xFFCBD5E1);
  static const _border = Color(0xFF323743);

  static ThemeData light() {
    final scheme = ColorScheme.fromSeed(
      seedColor: const Color(0xFF1A66F5),
      brightness: Brightness.light,
    ).copyWith(
      primary: const Color(0xFF1A66F5),
      onPrimary: Colors.white,
      secondary: const Color(0xFF0D9457),
      onSecondary: Colors.white,
      surface: _lightSurface,
      onSurface: _lightText,
      onSurfaceVariant: _lightMuted,
      outline: _lightBorder,
      error: const Color(0xFFB91C1C),
    );
    return _build(scheme, matteDark: false);
  }

  static ThemeData dark() {
    final scheme = ColorScheme.fromSeed(
      seedColor: _amber,
      brightness: Brightness.dark,
    ).copyWith(
      primary: _amber,
      onPrimary: const Color(0xFF211807),
      secondary: const Color(0xFF34D399),
      onSecondary: const Color(0xFF071A12),
      tertiary: const Color(0xFFFFB84D),
      onTertiary: const Color(0xFF211807),
      error: const Color(0xFFFF7582),
      onError: const Color(0xFF2A1014),
      surface: _surface,
      surfaceContainerLowest: _canvas,
      surfaceContainerLow: _surface,
      surfaceContainer: const Color(0xFF20232A),
      surfaceContainerHigh: _raisedSurface,
      surfaceContainerHighest: const Color(0xFF2B2F38),
      onSurface: _ink,
      onSurfaceVariant: _muted,
      outline: _border,
      outlineVariant: const Color(0xFF292D36),
      shadow: Colors.black,
    );
    return _build(scheme, matteDark: true);
  }

  static ThemeData highContrastLight() {
    final scheme = ColorScheme.fromSeed(
      seedColor: const Color(0xFF1A66F5),
      brightness: Brightness.light,
      contrastLevel: 1.0,
    ).copyWith(
      primary: const Color(0xFF1A66F5),
      onPrimary: Colors.white,
      secondary: const Color(0xFF0D9457),
      onSecondary: Colors.white,
      surface: _lightSurface,
      onSurface: _lightText,
      onSurfaceVariant: _lightMuted,
      outline: const Color(0xFF64748B),
    );
    return _build(scheme, matteDark: false);
  }

  static ThemeData highContrastDark() {
    final scheme = ColorScheme.fromSeed(
      seedColor: const Color(0xFFFFB52E),
      brightness: Brightness.dark,
      contrastLevel: 1.0,
    ).copyWith(
      primary: const Color(0xFFFFB52E),
      onPrimary: const Color(0xFF17191E),
      surface: _surface,
      surfaceContainerLowest: _canvas,
      surfaceContainerLow: _surface,
      surfaceContainer: const Color(0xFF20232A),
      surfaceContainerHigh: _raisedSurface,
      surfaceContainerHighest: const Color(0xFF2B2F38),
      onSurface: Colors.white,
      onSurfaceVariant: const Color(0xFFE0E2E7),
      outline: const Color(0xFFB7BBC5),
      shadow: Colors.black,
    );
    return _build(scheme, matteDark: true);
  }

  static ThemeData _build(ColorScheme scheme, {required bool matteDark}) {
    final canvas = matteDark ? _canvas : _lightCanvas;
    final surface = matteDark ? _surface : _lightSurface;
    final outline = matteDark ? _border : _lightBorder;
    final primary = scheme.primary;
    final typography = Typography.material2021(
      platform: defaultTargetPlatform,
    );
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(16),
      side: BorderSide(color: matteDark ? outline : const Color(0xFFE2E8F0)),
    );
    final textTheme = (scheme.brightness == Brightness.dark
            ? typography.white
            : typography.black)
        .apply(
          bodyColor: scheme.onSurface,
          displayColor: scheme.onSurface,
        )
        .copyWith(
          titleLarge: TextStyle(
            color: scheme.onSurface,
            fontSize: 22,
            fontWeight: FontWeight.w700,
          ),
          titleMedium: TextStyle(
            color: scheme.onSurface,
            fontSize: 16,
            fontWeight: FontWeight.w700,
          ),
          bodyLarge: TextStyle(color: scheme.onSurface),
          bodyMedium: TextStyle(
            color: matteDark ? scheme.onSurfaceVariant : _lightMuted,
          ),
          bodySmall: TextStyle(
            color: matteDark ? scheme.onSurfaceVariant : _lightMuted,
          ),
        );

    return ThemeData(
      useMaterial3: true,
      brightness: scheme.brightness,
      colorScheme: scheme,
      fontFamilyFallback: const ['Noto Sans Ethiopic', 'sans-serif'],
      scaffoldBackgroundColor: canvas,
      cardColor: surface,
      canvasColor: surface,
      appBarTheme: AppBarTheme(
        backgroundColor: matteDark ? _surface : primary,
        foregroundColor: matteDark ? scheme.onSurface : Colors.white,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        shadowColor: Colors.black.withValues(alpha: 0.35),
        titleTextStyle: const TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.w700,
        ).copyWith(color: matteDark ? scheme.onSurface : Colors.white),
        iconTheme: IconThemeData(
          color: matteDark ? scheme.onSurface : Colors.white,
        ),
        actionsIconTheme: IconThemeData(
          color: matteDark ? scheme.onSurface : Colors.white,
        ),
        shape: Border(
          bottom: BorderSide(color: outline.withValues(alpha: 0.65)),
        ),
      ),
      textTheme: textTheme,
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: matteDark ? _raisedSurface : _lightSurface,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 18, vertical: 17),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(15),
          borderSide: BorderSide(color: outline),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(15),
          borderSide: BorderSide(color: outline),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(15),
          borderSide: BorderSide(color: primary, width: 1.8),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(15),
          borderSide: BorderSide(color: scheme.error, width: 1.5),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(15),
          borderSide: BorderSide(color: scheme.error, width: 1.8),
        ),
        labelStyle: TextStyle(
          color: matteDark ? scheme.onSurfaceVariant : const Color(0xFF374151),
        ),
        floatingLabelStyle: TextStyle(color: primary),
        hintStyle: TextStyle(
          color: matteDark ? scheme.onSurfaceVariant : _lightHint,
        ),
      ),
      cardTheme: CardThemeData(
        color: surface,
        elevation: matteDark ? 1 : 2,
        shadowColor: Colors.black.withValues(alpha: 0.08),
        surfaceTintColor:
            matteDark ? _amber.withValues(alpha: 0.035) : Colors.transparent,
        shape: shape,
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: surface,
        textStyle: TextStyle(color: scheme.onSurface),
        shape: shape,
      ),
      dropdownMenuTheme: DropdownMenuThemeData(
        textStyle: TextStyle(color: scheme.onSurface),
        menuStyle: MenuStyle(
          backgroundColor: WidgetStatePropertyAll(surface),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        shape: shape,
        titleTextStyle: TextStyle(
          color: scheme.onSurface,
          fontSize: 20,
          fontWeight: FontWeight.w700,
        ),
        contentTextStyle: TextStyle(color: scheme.onSurfaceVariant),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: primary,
          foregroundColor: scheme.onPrimary,
          minimumSize: const Size.fromHeight(52),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: primary,
          side: BorderSide(color: outline),
          minimumSize: const Size(0, 44),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: surface,
        indicatorColor:
            matteDark ? const Color(0xFF334155) : scheme.secondaryContainer,
        elevation: 0,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        iconTheme: WidgetStateProperty.resolveWith(
          (states) => IconThemeData(
            color: states.contains(WidgetState.selected)
                ? primary
                : scheme.onSurfaceVariant,
          ),
        ),
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) => TextStyle(
            color: states.contains(WidgetState.selected)
                ? primary
                : scheme.onSurfaceVariant,
            fontWeight: states.contains(WidgetState.selected)
                ? FontWeight.w700
                : FontWeight.w500,
          ),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: matteDark ? _raisedSurface : scheme.surface,
        selectedColor:
            matteDark ? const Color(0xFF392D19) : scheme.secondaryContainer,
        labelStyle: TextStyle(color: scheme.onSurface),
        secondaryLabelStyle: TextStyle(color: primary),
        side: BorderSide(color: outline),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
        ),
      ),
      listTileTheme: ListTileThemeData(
        iconColor: scheme.onSurfaceVariant,
        textColor: scheme.onSurface,
        selectedColor: primary,
        selectedTileColor:
            matteDark ? const Color(0xFF334155) : scheme.secondaryContainer,
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: primary,
        linearTrackColor:
            matteDark ? _raisedSurface : scheme.surfaceContainerHighest,
      ),
      dividerColor: outline,
      snackBarTheme: SnackBarThemeData(
        backgroundColor: matteDark ? _raisedSurface : scheme.inverseSurface,
        contentTextStyle: TextStyle(color: scheme.onInverseSurface),
        behavior: SnackBarBehavior.floating,
      ),
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: primary,
        selectionColor: primary.withValues(alpha: 0.28),
        selectionHandleColor: primary,
      ),
    );
  }
}
