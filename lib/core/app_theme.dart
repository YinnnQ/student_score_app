import 'package:flutter/material.dart';

import 'app_palette.dart';

export 'app_palette.dart';

/// 应用的视觉系统。
///
/// 两套浅色系配色（晴空蓝 / 丁香紫）× 明暗两种模式，共 4 个主题：
/// - 浅色模式：低饱和品牌色 + 近白表面 + 冰蓝 / 雾紫环境光，轻盈通透；
/// - 深色模式：深靛 / 深紫底色 + 提亮品牌色，保证夜间对比度；
/// - 卡片使用 20dp 圆角、1px 低对比描边和品牌色投影；
/// - 数字优先使用 Manrope，中文回退到各平台最佳系统字体；
/// - 图表、状态色与品牌色板共用同一套语义，两套主题切换时整体一致。
class AppTheme {
  AppTheme._();

  // ---------------------------------------------------------------------------
  // 通用状态色
  // ---------------------------------------------------------------------------

  /// 警示色：暖橙（浅色模式基准，深色模式由色板提亮）。
  static const Color warning = Color(0xFFEF8A3C);

  /// 危险色：玫红（浅色模式基准，深色模式由色板提亮）。
  static const Color danger = Color(0xFFD1435B);

  /// 金色：用于冠军 / 优秀。
  static const Color gold = Color(0xFFF0A928);

  /// 平台字体回退链：拉丁与数字优先 Manrope，中文使用系统高质量黑体。
  /// 界面正文统一字体（含中文），供自定义 TextStyle 复用以避免回退到系统字体。
  static const String fontFamily = 'NotoSansSC';

  /// 对外暴露的字体回退链。
  static const List<String> fontFallback = _fontFallback;

  static const List<String> _fontFallback = <String>[
    'NotoSansSC',
    'Microsoft YaHei UI',
    'Microsoft YaHei',
    'PingFang SC',
    'Noto Sans CJK SC',
    'Noto Sans SC',
    'Source Han Sans SC',
  ];

  /// 构建浅色主题；默认使用靛蓝色系。
  static ThemeData light({AppThemeStyle style = AppThemeStyle.classic}) {
    final palette = AppPalette.forStyle(style, Brightness.light);
    return _build(palette: palette, scheme: _lightScheme(style));
  }

  /// 构建深色主题；默认使用靛蓝色系。
  static ThemeData dark({AppThemeStyle style = AppThemeStyle.classic}) {
    final palette = AppPalette.forStyle(style, Brightness.dark);
    return _build(palette: palette, scheme: _darkScheme(style));
  }

  /// 按风格与明暗直接构建主题（App 根组件使用）。
  static ThemeData resolve(AppThemeStyle style, Brightness brightness) {
    return brightness == Brightness.dark
        ? dark(style: style)
        : light(style: style);
  }

  // ---------------------------------------------------------------------------
  // 语义色板（ColorScheme）
  // ---------------------------------------------------------------------------

  static ColorScheme _lightScheme(AppThemeStyle style) {
    if (style == AppThemeStyle.apricot) {
      return ColorScheme.fromSeed(
        seedColor: const Color(0xFFB45F45),
        brightness: Brightness.light,
      ).copyWith(
        primary: const Color(0xFFB45F45),
        onPrimary: Colors.white,
        primaryContainer: const Color(0xFFF7E3D8),
        onPrimaryContainer: const Color(0xFF5A2A1B),
        secondary: const Color(0xFFC98A4E),
        onSecondary: Colors.white,
        secondaryContainer: const Color(0xFFFBEBD8),
        onSecondaryContainer: const Color(0xFF5C3A12),
        tertiary: const Color(0xFF6E9E86),
        onTertiary: Colors.white,
        error: const Color(0xFFB54A5E),
        onError: Colors.white,
        surface: const Color(0xFFFFFCF8),
        onSurface: const Color(0xFF32251E),
        onSurfaceVariant: const Color(0xFF7E6A5E),
        outline: const Color(0xFFB7A495),
        outlineVariant: const Color(0xFFF0E3D6),
        surfaceContainerLowest: const Color(0xFFFFFCF8),
        surfaceContainerLow: const Color(0xFFFFF8F1),
        surfaceContainer: const Color(0xFFFDF2E7),
        surfaceContainerHigh: const Color(0xFFF9EADC),
        surfaceContainerHighest: const Color(0xFFF5E2D2),
        inverseSurface: const Color(0xFF3A2A20),
        onInverseSurface: const Color(0xFFFBF3EA),
        surfaceTint: Colors.transparent,
      );
    }
    if (style == AppThemeStyle.classic) {
      return ColorScheme.fromSeed(
        seedColor: const Color(0xFF4F63E8),
        brightness: Brightness.light,
      ).copyWith(
        primary: const Color(0xFF4F63E8),
        onPrimary: Colors.white,
        primaryContainer: const Color(0xFFE7EBFF),
        onPrimaryContainer: const Color(0xFF1D2C74),
        secondary: const Color(0xFF0FB5A3),
        onSecondary: Colors.white,
        secondaryContainer: const Color(0xFFD8F8F3),
        onSecondaryContainer: const Color(0xFF075E56),
        tertiary: const Color(0xFFF0A928),
        onTertiary: const Color(0xFF3A2500),
        error: const Color(0xFFD1435B),
        onError: Colors.white,
        surface: Colors.white,
        onSurface: const Color(0xFF141D2E),
        onSurfaceVariant: const Color(0xFF68758C),
        outline: const Color(0xFF97A3B7),
        outlineVariant: const Color(0xFFE2E8F2),
        surfaceContainerLowest: Colors.white,
        surfaceContainerLow: const Color(0xFFFAFBFE),
        surfaceContainer: const Color(0xFFF3F6FC),
        surfaceContainerHigh: const Color(0xFFEDF1F8),
        surfaceContainerHighest: const Color(0xFFE7ECF5),
        inverseSurface: const Color(0xFF182238),
        onInverseSurface: const Color(0xFFF2F5FA),
        surfaceTint: Colors.transparent,
      );
    }
    if (style == AppThemeStyle.lilac) {
      return ColorScheme.fromSeed(
        seedColor: const Color(0xFF7A5AE6),
        brightness: Brightness.light,
      ).copyWith(
        primary: const Color(0xFF7A5AE6),
        onPrimary: Colors.white,
        primaryContainer: const Color(0xFFEDE6FF),
        onPrimaryContainer: const Color(0xFF2C1A66),
        secondary: const Color(0xFFB565E0),
        onSecondary: Colors.white,
        secondaryContainer: const Color(0xFFF7E4FF),
        onSecondaryContainer: const Color(0xFF4A1060),
        tertiary: const Color(0xFFEE9A3E),
        onTertiary: const Color(0xFF3B2500),
        error: const Color(0xFFD1435B),
        onError: Colors.white,
        surface: Colors.white,
        onSurface: const Color(0xFF221A38),
        onSurfaceVariant: const Color(0xFF6E6388),
        outline: const Color(0xFFA097B5),
        outlineVariant: const Color(0xFFEBE4F6),
        surfaceContainerLowest: Colors.white,
        surfaceContainerLow: const Color(0xFFFBF8FF),
        surfaceContainer: const Color(0xFFF7F2FE),
        surfaceContainerHigh: const Color(0xFFF2EBFC),
        surfaceContainerHighest: const Color(0xFFEDE5F9),
        inverseSurface: const Color(0xFF241A3C),
        onInverseSurface: const Color(0xFFF7F3FF),
        surfaceTint: Colors.transparent,
      );
    }
    return ColorScheme.fromSeed(
      seedColor: const Color(0xFF2F6BED),
      brightness: Brightness.light,
    ).copyWith(
      primary: const Color(0xFF2F6BED),
      onPrimary: Colors.white,
      primaryContainer: const Color(0xFFE4EDFF),
      onPrimaryContainer: const Color(0xFF123163),
      secondary: const Color(0xFF0EA5C6),
      onSecondary: Colors.white,
      secondaryContainer: const Color(0xFFD6F5FB),
      onSecondaryContainer: const Color(0xFF064E5C),
      tertiary: const Color(0xFFF0A23C),
      onTertiary: const Color(0xFF3D2600),
      error: const Color(0xFFD1435B),
      onError: Colors.white,
      surface: Colors.white,
      onSurface: const Color(0xFF15233C),
      onSurfaceVariant: const Color(0xFF5E6F8C),
      outline: const Color(0xFF93A4BE),
      outlineVariant: const Color(0xFFE3EBF6),
      surfaceContainerLowest: Colors.white,
      surfaceContainerLow: const Color(0xFFF8FAFE),
      surfaceContainer: const Color(0xFFF1F6FD),
      surfaceContainerHigh: const Color(0xFFEBF2FB),
      surfaceContainerHighest: const Color(0xFFE5EEF9),
      inverseSurface: const Color(0xFF18243C),
      onInverseSurface: const Color(0xFFF2F7FF),
      surfaceTint: Colors.transparent,
    );
  }

  static ColorScheme _darkScheme(AppThemeStyle style) {
    if (style == AppThemeStyle.apricot) {
      return ColorScheme.fromSeed(
        seedColor: const Color(0xFFF0B090),
        brightness: Brightness.dark,
      ).copyWith(
        primary: const Color(0xFFF0B090),
        onPrimary: const Color(0xFF3A1D13),
        primaryContainer: const Color(0xFF5A3326),
        onPrimaryContainer: const Color(0xFFFFE3D3),
        secondary: const Color(0xFFF2C17F),
        onSecondary: const Color(0xFF3A2500),
        secondaryContainer: const Color(0xFF5A3F1E),
        onSecondaryContainer: const Color(0xFFFFE7BF),
        tertiary: const Color(0xFF9FD3B8),
        onTertiary: const Color(0xFF10372A),
        error: const Color(0xFFFF9A9A),
        onError: const Color(0xFF3F0013),
        surface: const Color(0xFF1D1612),
        onSurface: const Color(0xFFF7EBE1),
        onSurfaceVariant: const Color(0xFFC6B0A0),
        outline: const Color(0xFF6A5446),
        outlineVariant: const Color(0xFF3A2C24),
        surfaceContainerLowest: const Color(0xFF16100D),
        surfaceContainerLow: const Color(0xFF1A1310),
        surfaceContainer: const Color(0xFF211813),
        surfaceContainerHigh: const Color(0xFF2A1E18),
        surfaceContainerHighest: const Color(0xFF33251E),
        inverseSurface: const Color(0xFFF7EBE1),
        onInverseSurface: const Color(0xFF2E2019),
        surfaceTint: Colors.transparent,
      );
    }
    if (style == AppThemeStyle.classic) {
      return ColorScheme.fromSeed(
        seedColor: const Color(0xFF91A1FF),
        brightness: Brightness.dark,
      ).copyWith(
        primary: const Color(0xFF91A1FF),
        onPrimary: const Color(0xFF101A3D),
        primaryContainer: const Color(0xFF26346F),
        onPrimaryContainer: const Color(0xFFDDE2FF),
        secondary: const Color(0xFF5FE3D0),
        onSecondary: const Color(0xFF003731),
        secondaryContainer: const Color(0xFF0E4C46),
        onSecondaryContainer: const Color(0xFFBFF7ED),
        tertiary: const Color(0xFFFFC65C),
        onTertiary: const Color(0xFF3B2600),
        error: const Color(0xFFFF7D97),
        onError: const Color(0xFF3F0013),
        surface: const Color(0xFF131B2B),
        onSurface: const Color(0xFFE9EEF8),
        onSurfaceVariant: const Color(0xFF9AA7BD),
        outline: const Color(0xFF46536A),
        outlineVariant: const Color(0xFF283348),
        surfaceContainerLowest: const Color(0xFF0D1420),
        surfaceContainerLow: const Color(0xFF111827),
        surfaceContainer: const Color(0xFF172033),
        surfaceContainerHigh: const Color(0xFF1C263A),
        surfaceContainerHighest: const Color(0xFF233047),
        inverseSurface: const Color(0xFFE9EEF8),
        onInverseSurface: const Color(0xFF182238),
        surfaceTint: Colors.transparent,
      );
    }
    if (style == AppThemeStyle.lilac) {
      return ColorScheme.fromSeed(
        seedColor: const Color(0xFFB79BFF),
        brightness: Brightness.dark,
      ).copyWith(
        primary: const Color(0xFFC4AAFF),
        onPrimary: const Color(0xFF2A1663),
        primaryContainer: const Color(0xFF3B2470),
        onPrimaryContainer: const Color(0xFFEEE4FF),
        secondary: const Color(0xFFE8A0F0),
        onSecondary: const Color(0xFF3D0B43),
        secondaryContainer: const Color(0xFF52205A),
        onSecondaryContainer: const Color(0xFFFBD9FF),
        tertiary: const Color(0xFFFFC46B),
        onTertiary: const Color(0xFF3A2500),
        error: const Color(0xFFFF8FA8),
        onError: const Color(0xFF3F0013),
        surface: const Color(0xFF171124),
        onSurface: const Color(0xFFF1EAFC),
        onSurfaceVariant: const Color(0xFFB0A3C9),
        outline: const Color(0xFF574A70),
        outlineVariant: const Color(0xFF2E2342),
        surfaceContainerLowest: const Color(0xFF110C1C),
        surfaceContainerLow: const Color(0xFF130E1F),
        surfaceContainer: const Color(0xFF1C1530),
        surfaceContainerHigh: const Color(0xFF241B3A),
        surfaceContainerHighest: const Color(0xFF2C2244),
        inverseSurface: const Color(0xFFF1EAFC),
        onInverseSurface: const Color(0xFF241A3C),
        surfaceTint: Colors.transparent,
      );
    }
    return ColorScheme.fromSeed(
      seedColor: const Color(0xFF8FB6FF),
      brightness: Brightness.dark,
    ).copyWith(
      primary: const Color(0xFF8FB6FF),
      onPrimary: const Color(0xFF0B1F45),
      primaryContainer: const Color(0xFF1B3568),
      onPrimaryContainer: const Color(0xFFDCE8FF),
      secondary: const Color(0xFF5AD7EA),
      onSecondary: const Color(0xFF00323C),
      secondaryContainer: const Color(0xFF0F4552),
      onSecondaryContainer: const Color(0xFFC4F4FF),
      tertiary: const Color(0xFFFFC46B),
      onTertiary: const Color(0xFF3A2500),
      error: const Color(0xFFFF8FA8),
      onError: const Color(0xFF3F0013),
      surface: const Color(0xFF121B2B),
      onSurface: const Color(0xFFE8EFFB),
      onSurfaceVariant: const Color(0xFF9AABC4),
      outline: const Color(0xFF465A75),
      outlineVariant: const Color(0xFF253349),
      surfaceContainerLowest: const Color(0xFF0C1420),
      surfaceContainerLow: const Color(0xFF0F1726),
      surfaceContainer: const Color(0xFF162032),
      surfaceContainerHigh: const Color(0xFF1C283C),
      surfaceContainerHighest: const Color(0xFF223049),
      inverseSurface: const Color(0xFFE8EFFB),
      onInverseSurface: const Color(0xFF18243C),
      surfaceTint: Colors.transparent,
    );
  }

  // ---------------------------------------------------------------------------
  // 组件主题
  // ---------------------------------------------------------------------------

  static ThemeData _build({
    required AppPalette palette,
    required ColorScheme scheme,
  }) {
    final isDark = scheme.brightness == Brightness.dark;
    final textTheme = _textTheme(scheme);
    final border = scheme.outlineVariant;
    final card = scheme.surface;
    final surfaceTint = isDark ? scheme.surfaceContainerHigh : Colors.white;

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: palette.scaffold,
      canvasColor: palette.scaffold,
      fontFamily: 'NotoSansSC',
      fontFamilyFallback: _fontFallback,
      textTheme: textTheme,
      primaryTextTheme: textTheme.apply(
        bodyColor: Colors.white,
        displayColor: Colors.white,
      ),
      visualDensity: VisualDensity.standard,
      splashFactory: InkSparkle.splashFactory,
      extensions: <ThemeExtension<dynamic>>[palette],
      cardTheme: CardThemeData(
        elevation: 0,
        margin: EdgeInsets.zero,
        color: card,
        surfaceTintColor: Colors.transparent,
        shadowColor: palette.softShadow.withValues(alpha: 0.10),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: border),
        ),
      ),
      dividerTheme: DividerThemeData(color: border, thickness: 1, space: 1),
      appBarTheme: AppBarTheme(
        backgroundColor: surfaceTint,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleSpacing: 18,
        toolbarHeight: 62,
        titleTextStyle: TextStyle(
          fontFamily: 'Manrope',
          fontFamilyFallback: _fontFallback,
          fontSize: 17,
          fontWeight: FontWeight.w800,
          color: scheme.onSurface,
          letterSpacing: -0.2,
        ),
        iconTheme: IconThemeData(color: scheme.onSurfaceVariant),
        actionsIconTheme: IconThemeData(
          color: scheme.onSurfaceVariant,
          size: 21,
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        height: 64,
        elevation: 0,
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        indicatorColor: scheme.primary.withValues(alpha: 0.13),
        indicatorShape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            size: selected ? 23 : 21,
            color: selected ? scheme.primary : scheme.onSurfaceVariant,
          );
        }),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return TextStyle(
            fontFamily: 'Manrope',
            fontFamilyFallback: _fontFallback,
            fontSize: 10.5,
            letterSpacing: 0.1,
            fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
            color: selected ? scheme.primary : scheme.onSurfaceVariant,
          );
        }),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: palette.fieldFill,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 13,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(13),
          borderSide: BorderSide(color: border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(13),
          borderSide: BorderSide(color: border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(13),
          borderSide: BorderSide(color: scheme.primary, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(13),
          borderSide: BorderSide(color: scheme.error),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(13),
          borderSide: BorderSide(color: scheme.error, width: 1.5),
        ),
        labelStyle: TextStyle(color: scheme.onSurfaceVariant, fontSize: 12.5),
        floatingLabelStyle: TextStyle(
          color: scheme.primary,
          fontWeight: FontWeight.w700,
          fontSize: 12.5,
        ),
        hintStyle: TextStyle(
          color: scheme.onSurfaceVariant.withValues(alpha: 0.72),
          fontSize: 12.5,
        ),
        prefixIconColor: scheme.onSurfaceVariant,
        suffixIconColor: scheme.onSurfaceVariant,
        isDense: true,
      ),
      chipTheme: ChipThemeData(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        side: BorderSide(color: border),
        labelStyle: TextStyle(
          fontFamily: 'Manrope',
          fontFamilyFallback: _fontFallback,
          fontSize: 12.5,
          color: scheme.onSurface,
          fontWeight: FontWeight.w600,
        ),
        backgroundColor: isDark ? scheme.surfaceContainerHigh : Colors.white,
        selectedColor: scheme.primary.withValues(alpha: 0.11),
        showCheckmark: false,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(0, 44),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
          elevation: 0,
          backgroundColor: scheme.primary,
          foregroundColor: scheme.onPrimary,
          textStyle: const TextStyle(
            fontFamily: 'Manrope',
            fontFamilyFallback: _fontFallback,
            fontSize: 13,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.1,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(0, 44),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          side: BorderSide(color: border),
          foregroundColor: scheme.onSurface,
          textStyle: const TextStyle(
            fontFamily: 'Manrope',
            fontFamilyFallback: _fontFallback,
            fontSize: 13,
            fontWeight: FontWeight.w700,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          minimumSize: const Size(0, 40),
          textStyle: const TextStyle(
            fontFamily: 'Manrope',
            fontFamilyFallback: _fontFallback,
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(11),
          ),
          minimumSize: const Size(44, 44),
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: card,
        surfaceTintColor: Colors.transparent,
        elevation: 12,
        shadowColor: palette.softShadow.withValues(alpha: 0.16),
        textStyle: TextStyle(
          fontFamily: 'Manrope',
          fontFamilyFallback: _fontFallback,
          fontSize: 12.5,
          color: scheme.onSurface,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: border),
        ),
      ),
      navigationRailTheme: NavigationRailThemeData(
        backgroundColor: isDark
            ? scheme.surfaceContainerHigh
            : palette.sidebarGradient.last,
        indicatorColor: scheme.primary.withValues(alpha: 0.12),
        selectedIconTheme: IconThemeData(color: scheme.primary, size: 22),
        unselectedIconTheme: IconThemeData(
          color: palette.navInactiveSubtitle,
          size: 21,
        ),
        selectedLabelTextStyle: TextStyle(
          color: scheme.primary,
          fontWeight: FontWeight.w700,
          fontSize: 12,
        ),
        unselectedLabelTextStyle: TextStyle(
          color: palette.navInactiveSubtitle,
          fontSize: 12,
        ),
      ),
      tooltipTheme: TooltipThemeData(
        waitDuration: const Duration(milliseconds: 380),
        decoration: BoxDecoration(
          color: isDark ? scheme.surfaceContainerHighest : palette.ink,
          borderRadius: BorderRadius.circular(9),
        ),
        textStyle: const TextStyle(
          fontFamily: 'Manrope',
          fontFamilyFallback: _fontFallback,
          fontSize: 11.5,
          color: Colors.white,
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        elevation: 10,
        backgroundColor: isDark ? scheme.surfaceContainerHighest : palette.ink,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        contentTextStyle: const TextStyle(
          fontFamily: 'Manrope',
          fontFamilyFallback: _fontFallback,
          fontSize: 12.5,
          color: Colors.white,
        ),
        actionTextColor: isDark ? scheme.secondary : const Color(0xFF8FE9DC),
        insetPadding: const EdgeInsets.fromLTRB(18, 8, 18, 18),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: card,
        surfaceTintColor: Colors.transparent,
        elevation: 24,
        shadowColor: palette.softShadow.withValues(alpha: 0.26),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: card,
        surfaceTintColor: Colors.transparent,
        showDragHandle: true,
        dragHandleColor: scheme.outlineVariant,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
      ),
      sliderTheme: SliderThemeData(
        trackHeight: 5,
        activeTrackColor: scheme.primary,
        inactiveTrackColor: scheme.primary.withValues(alpha: 0.12),
        thumbColor: scheme.primary,
        overlayColor: scheme.primary.withValues(alpha: 0.12),
        overlayShape: const RoundSliderOverlayShape(overlayRadius: 16),
        thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 8),
      ),
      dataTableTheme: DataTableThemeData(
        headingRowColor: WidgetStatePropertyAll(
          isDark ? scheme.surfaceContainerHigh : scheme.surfaceContainer,
        ),
        headingTextStyle: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.2,
          color: scheme.onSurfaceVariant,
        ),
        dataTextStyle: TextStyle(
          fontFamily: 'Manrope',
          fontFamilyFallback: _fontFallback,
          fontSize: 12.5,
          color: scheme.onSurface,
        ),
        dividerThickness: 1,
        horizontalMargin: 16,
        columnSpacing: 24,
      ),
      scrollbarTheme: ScrollbarThemeData(
        thumbVisibility: WidgetStateProperty.all(false),
        thickness: WidgetStateProperty.all(7),
        radius: const Radius.circular(8),
        thumbColor: WidgetStatePropertyAll(
          scheme.onSurfaceVariant.withValues(alpha: 0.28),
        ),
      ),
      splashColor: scheme.primary.withValues(alpha: 0.06),
      highlightColor: scheme.primary.withValues(alpha: 0.03),
      focusColor: scheme.primary.withValues(alpha: 0.08),
      hoverColor: scheme.primary.withValues(alpha: 0.035),
    );
  }

  static TextTheme _textTheme(ColorScheme scheme) {
    final color = scheme.onSurface;
    return TextTheme(
      displayLarge: TextStyle(
        fontSize: 50,
        height: 1.05,
        letterSpacing: -1.6,
        fontWeight: FontWeight.w800,
        color: color,
      ),
      displayMedium: TextStyle(
        fontSize: 38,
        height: 1.08,
        letterSpacing: -1.0,
        fontWeight: FontWeight.w800,
        color: color,
      ),
      headlineLarge: TextStyle(
        fontSize: 30,
        height: 1.15,
        letterSpacing: -0.7,
        fontWeight: FontWeight.w800,
        color: color,
      ),
      headlineMedium: TextStyle(
        fontSize: 24,
        height: 1.2,
        letterSpacing: -0.4,
        fontWeight: FontWeight.w800,
        color: color,
      ),
      titleLarge: TextStyle(
        fontSize: 19,
        height: 1.25,
        letterSpacing: -0.2,
        fontWeight: FontWeight.w800,
        color: color,
      ),
      titleMedium: TextStyle(
        fontSize: 15,
        height: 1.35,
        fontWeight: FontWeight.w700,
        color: color,
      ),
      titleSmall: TextStyle(
        fontSize: 13,
        height: 1.4,
        fontWeight: FontWeight.w700,
        color: color,
      ),
      bodyLarge: TextStyle(fontSize: 14, height: 1.55, color: color),
      bodyMedium: TextStyle(fontSize: 12.5, height: 1.55, color: color),
      bodySmall: TextStyle(
        fontSize: 11,
        height: 1.55,
        color: scheme.onSurfaceVariant,
      ),
      labelLarge: TextStyle(
        fontSize: 12.5,
        fontWeight: FontWeight.w700,
        color: color,
      ),
      labelMedium: TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w600,
        color: scheme.onSurfaceVariant,
      ),
      labelSmall: TextStyle(
        fontSize: 10,
        fontWeight: FontWeight.w600,
        color: scheme.onSurfaceVariant,
      ),
    );
  }

  /// 等级配色（与 AppInfo.gradeLegend 保持一致）。
  static Color gradeColor(String grade) {
    switch (grade) {
      case 'A':
        return const Color(0xFF12A576);
      case 'B':
        return const Color(0xFF2F6FED);
      case 'C':
        return const Color(0xFF7C5CE5);
      case 'D':
        return const Color(0xFFE5A12E);
      default:
        return const Color(0xFFD1435B);
    }
  }

  /// 风险等级配色：0 低、1 中、2 高。
  ///
  /// 界面组件优先使用 [AppPalette.riskColor] 以适配深色模式；
  /// 该方法用于成绩单等固定浅色纸张场景。
  static Color riskColor(int level) {
    switch (level) {
      case 2:
        return danger;
      case 1:
        return warning;
      default:
        return const Color(0xFF0FB5A3);
    }
  }

  static String riskLabel(int level) {
    switch (level) {
      case 2:
        return '高风险';
      case 1:
        return '中风险';
      default:
        return '低风险';
    }
  }
}
