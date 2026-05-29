import 'package:flutter/material.dart';

/// Visual tokens shared by the note-library workbench shell.
class LibraryVisualTokens {
  const LibraryVisualTokens._();

  /// Soft page canvas used behind the library workbench.
  static const Color workbench = Color(0xFFFAF9F5);

  /// Raised light chrome used for persistent navigation.
  static const Color workbenchPanel = Color(0xFFFFFDFA);

  /// Hover or active light chrome layer.
  static const Color workbenchElevated = Color(0xFFF5F0E8);

  /// Hairline divider color used on workbench chrome.
  static const Color workbenchBorder = Color(0xFFE6DFD8);

  /// Primary document surface used by the main library pane.
  static const Color surface = Color(0xFFFAF9F5);

  /// Raised document surface used by cards, sheets, and controls.
  static const Color surfaceElevated = Color(0xFFFFFDFA);

  /// Muted document background used for inputs and low-emphasis controls.
  static const Color surfaceMuted = Color(0xFFF5F0E8);

  /// Hairline divider color used on light document surfaces.
  static const Color border = Color(0xFFE6DFD8);

  /// Main text color for document surfaces.
  static const Color ink = Color(0xFF141413);

  /// Secondary text color for metadata and helper copy.
  static const Color mutedInk = Color(0xFF6C6A64);

  /// Low-emphasis text color for labels and timestamps.
  static const Color subtleInk = Color(0xFF8E8B82);

  /// Primary coral accent used for create, confirm, and focus actions.
  static const Color accent = Color(0xFFCC785C);

  /// Text and icon color used on the primary ink accent.
  static const Color onAccent = Color(0xFFFFFFFF);

  /// ARGB value for the primary coral accent.
  static const int accentValue = 0xFFCC785C;

  /// Pressed or high-emphasis variant of the primary accent.
  static const Color accentStrong = Color(0xFFA9583E);

  /// Low-emphasis active fill used for selected light chrome rows.
  static const Color activeFill = Color(0xFFEFE9DE);

  /// Destructive action color.
  static const Color destructive = Color(0xFFC64545);

  /// Minimum control radius used by compact buttons and inputs.
  static const double controlRadius = 6;

  /// Panel radius used by cards and grouped content.
  static const double panelRadius = 8;

  /// Compact radius used by sidebar active states.
  static const double sidebarRadius = 7;

  /// Standard hairline border width.
  static const double hairline = 1;

  /// Standard panel shadow for document surfaces.
  static const List<BoxShadow> panelShadow = <BoxShadow>[
    BoxShadow(color: Color(0x10141413), blurRadius: 14, offset: Offset(0, 6)),
  ];

  /// Lightweight chrome shadow.
  static const List<BoxShadow> chromeShadow = <BoxShadow>[
    BoxShadow(color: Color(0x0A141413), blurRadius: 14, offset: Offset(0, 6)),
  ];
}

/// Builds the scoped Material theme used by library widgets.
ThemeData buildLibraryVisualTheme(ThemeData baseTheme) {
  final ColorScheme colorScheme =
      ColorScheme.fromSeed(
        seedColor: LibraryVisualTokens.accent,
        brightness: Brightness.light,
      ).copyWith(
        primary: LibraryVisualTokens.accent,
        onPrimary: LibraryVisualTokens.onAccent,
        secondary: LibraryVisualTokens.accentStrong,
        surface: LibraryVisualTokens.surface,
        onSurface: LibraryVisualTokens.ink,
        error: LibraryVisualTokens.destructive,
      );

  final BorderRadius controlBorderRadius = BorderRadius.circular(
    LibraryVisualTokens.controlRadius,
  );
  final RoundedRectangleBorder controlShape = RoundedRectangleBorder(
    borderRadius: controlBorderRadius,
  );

  return baseTheme.copyWith(
    brightness: Brightness.light,
    colorScheme: colorScheme,
    scaffoldBackgroundColor: LibraryVisualTokens.workbench,
    textTheme: baseTheme.textTheme.apply(
      bodyColor: LibraryVisualTokens.ink,
      displayColor: LibraryVisualTokens.ink,
    ),
    iconTheme: const IconThemeData(color: LibraryVisualTokens.ink, size: 20),
    dividerColor: LibraryVisualTokens.border,
    appBarTheme: const AppBarTheme(
      backgroundColor: LibraryVisualTokens.workbenchPanel,
      foregroundColor: LibraryVisualTokens.ink,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      centerTitle: false,
    ),
    drawerTheme: const DrawerThemeData(
      backgroundColor: LibraryVisualTokens.workbenchPanel,
      surfaceTintColor: Colors.transparent,
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: LibraryVisualTokens.surfaceElevated,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(12)),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: LibraryVisualTokens.surfaceElevated,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: LibraryVisualTokens.border),
      ),
    ),
    listTileTheme: const ListTileThemeData(
      iconColor: LibraryVisualTokens.ink,
      textColor: LibraryVisualTokens.ink,
      selectedColor: LibraryVisualTokens.accent,
      minLeadingWidth: 24,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: LibraryVisualTokens.surfaceMuted,
      border: OutlineInputBorder(
        borderRadius: controlBorderRadius,
        borderSide: const BorderSide(color: LibraryVisualTokens.border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: controlBorderRadius,
        borderSide: const BorderSide(color: LibraryVisualTokens.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: controlBorderRadius,
        borderSide: const BorderSide(color: LibraryVisualTokens.accent),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: LibraryVisualTokens.accent,
        foregroundColor: LibraryVisualTokens.onAccent,
        shape: controlShape,
        minimumSize: const Size(44, 44),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: LibraryVisualTokens.ink,
        side: const BorderSide(color: LibraryVisualTokens.border),
        shape: controlShape,
        minimumSize: const Size(44, 44),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: LibraryVisualTokens.accent,
        shape: controlShape,
      ),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(
        foregroundColor: LibraryVisualTokens.ink,
        minimumSize: const Size(44, 44),
        shape: controlShape,
      ),
    ),
    chipTheme: baseTheme.chipTheme.copyWith(
      backgroundColor: LibraryVisualTokens.surfaceMuted,
      selectedColor: LibraryVisualTokens.activeFill,
      checkmarkColor: LibraryVisualTokens.accentStrong,
      side: const BorderSide(color: LibraryVisualTokens.border),
      labelStyle: const TextStyle(color: LibraryVisualTokens.ink),
      secondaryLabelStyle: const TextStyle(color: LibraryVisualTokens.ink),
      shape: RoundedRectangleBorder(borderRadius: controlBorderRadius),
    ),
    floatingActionButtonTheme: const FloatingActionButtonThemeData(
      backgroundColor: LibraryVisualTokens.accent,
      foregroundColor: LibraryVisualTokens.onAccent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.all(
          Radius.circular(LibraryVisualTokens.panelRadius),
        ),
      ),
    ),
  );
}
