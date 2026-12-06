import 'package:flutter/material.dart';

/// 全局配色风格。
///
/// 系统提供四套浅色系配色，均包含「浅色 / 深色」两种明暗模式。
/// 枚举顺序即设置页顺序与顶栏快捷切换顺序：
/// - [classic]：靛蓝色系，v4.0.0 的珍珠白工作台 + 靛蓝青绿品牌色；
/// - [apricot]：浅杏色系，奶油底色 + 杏桃暖调，温柔而有质感；
/// - [azure]：浅蓝色系，冷调天空蓝 + 冰蓝背景，清爽通透；
/// - [lilac]：浅紫色系，薰衣草紫 + 雾粉背景，温柔雅致。
///
/// 设置页会把选择写入本地 JSON 配置，Windows 与 Android 双端共用。
enum AppThemeStyle {
  classic(
    key: 'classic',
    label: '靛蓝色系',
    colorName: '靛蓝青绿',
    englishName: 'Indigo Teal',
    description: 'v4.0.0 珍珠白工作台与靛蓝青绿品牌色',
  ),
  apricot(
    key: 'apricot',
    label: '浅杏色系',
    colorName: '奶油杏桃',
    englishName: 'Apricot',
    description: '奶油底色与杏桃暖调，温柔而有质感',
  ),
  azure(
    key: 'azure',
    label: '浅蓝色系',
    colorName: '晴空蓝',
    englishName: 'Azure Breeze',
    description: '冷调天空蓝与冰蓝背景，清爽通透',
  ),
  lilac(
    key: 'lilac',
    label: '浅紫色系',
    colorName: '丁香紫',
    englishName: 'Lilac Mist',
    description: '薰衣草紫与雾粉背景，温柔雅致',
  );

  const AppThemeStyle({
    required this.key,
    required this.label,
    required this.colorName,
    required this.englishName,
    required this.description,
  });

  /// 持久化用的稳定标识，不要随意修改。
  final String key;

  /// 设置页主标题，例如「浅蓝色系」。
  final String label;

  /// 颜色名称，例如「晴空蓝」。
  final String colorName;

  /// 英文名，用于设置页的装饰性副标题。
  final String englishName;

  /// 一句话风格描述。
  final String description;

  /// 读取持久化配置；非法值统一回退到靛蓝色系。
  static AppThemeStyle fromKey(String? key) {
    for (final style in values) {
      if (style.key == key) return style;
    }
    return AppThemeStyle.classic;
  }

  /// 下一套风格（顶部快捷按钮循环切换使用）。
  AppThemeStyle get next => values[(index + 1) % values.length];

  /// 该风格浅色模式下的主色（设置页预览卡使用，不依赖当前主题）。
  Color get primary {
    switch (this) {
      case AppThemeStyle.azure:
        return const Color(0xFF2F6BED);
      case AppThemeStyle.lilac:
        return const Color(0xFF7A5AE6);
      case AppThemeStyle.apricot:
        return const Color(0xFFB45F45);
      case AppThemeStyle.classic:
        return const Color(0xFF4F63E8);
    }
  }

  /// 该风格浅色模式下的辅助色。
  Color get secondary {
    switch (this) {
      case AppThemeStyle.azure:
        return const Color(0xFF0EA5C6);
      case AppThemeStyle.lilac:
        return const Color(0xFFB565E0);
      case AppThemeStyle.apricot:
        return const Color(0xFFD89A5B);
      case AppThemeStyle.classic:
        return const Color(0xFF0FB5A3);
    }
  }
}

/// 主题中的「环境色板」。
///
/// [ColorScheme] 负责按钮、文字、表面等 Material 语义色；
/// 这里额外承载品牌渐变、侧边栏、移动端顶部栏、数据概览主视觉等
/// 需要跨组件保持一致的装饰色，让两套配色能整体切换而不是只换主色。
@immutable
class AppPalette extends ThemeExtension<AppPalette> {
  const AppPalette({
    required this.style,
    required this.brightness,
    required this.ink,
    required this.scaffold,
    required this.fieldFill,
    required this.success,
    required this.warning,
    required this.danger,
    required this.gold,
    required this.brandGradient,
    required this.navAccents,
    required this.shellGradient,
    required this.shellGlowPrimary,
    required this.shellGlowSecondary,
    required this.sidebarGradient,
    required this.sidebarBorder,
    required this.sidebarShadow,
    required this.sidebarGlowPrimary,
    required this.sidebarGlowSecondary,
    required this.sidebarTitle,
    required this.sidebarMuted,
    required this.navInactiveLabel,
    required this.navInactiveSubtitle,
    required this.topBarColor,
    required this.topBarShadow,
    required this.mobileHeaderGradient,
    required this.mobileHeaderGlowPrimary,
    required this.mobileHeaderGlowSecondary,
    required this.mobileNavBackground,
    required this.heroGradient,
    required this.heroGlow,
    required this.heroShadow,
    required this.heroPanelShadow,
    required this.softShadow,
  });

  /// 当前风格与明暗。
  final AppThemeStyle style;
  final Brightness brightness;

  /// 深墨色：浅色底上的深色文字 / 深色按钮前景。
  final Color ink;

  /// 页面最底层背景（Scaffold）。
  final Color scaffold;

  /// 输入框填充色。
  final Color fieldFill;

  /// 语义状态色：成功 / 警示 / 危险 / 金色荣誉。
  final Color success;
  final Color warning;
  final Color danger;
  final Color gold;

  /// 品牌渐变：品牌标识、选中图标砖、强调按钮等共用。
  final List<Color> brandGradient;

  /// 五个主页面 + 设置页的识别色（顺序与 AppShell 导航一致）。
  final List<Color> navAccents;

  /// 内容区背景渐变。
  final List<Color> shellGradient;

  /// 内容区环境光球颜色。
  final Color shellGlowPrimary;
  final Color shellGlowSecondary;

  /// 桌面侧边栏。
  final List<Color> sidebarGradient;
  final Color sidebarBorder;
  final Color sidebarShadow;
  final Color sidebarGlowPrimary;
  final Color sidebarGlowSecondary;
  final Color sidebarTitle;
  final Color sidebarMuted;
  final Color navInactiveLabel;
  final Color navInactiveSubtitle;

  /// 桌面顶栏。
  final Color topBarColor;
  final Color topBarShadow;

  /// 移动端顶部品牌栏。
  final List<Color> mobileHeaderGradient;
  final Color mobileHeaderGlowPrimary;
  final Color mobileHeaderGlowSecondary;
  final Color mobileNavBackground;

  /// 数据概览主视觉渐变（浅色 4 段 / 深色 3 段，统一按 4 段存储）。
  final List<Color> heroGradient;
  final Color heroGlow;
  final Color heroShadow;
  final Color heroPanelShadow;

  /// 卡片投影的品牌底色（浅色模式下替代纯黑投影，画面更干净）。
  final Color softShadow;

  bool get isDark => brightness == Brightness.dark;

  /// 风险等级配色：0 低、1 中、2 高（随明暗模式自动提亮）。
  Color riskColor(int level) {
    switch (level) {
      case 2:
        return danger;
      case 1:
        return warning;
      default:
        return const Color(0xFF0FB5A3);
    }
  }

  /// 按风格与明暗取色板。
  static AppPalette forStyle(AppThemeStyle style, Brightness brightness) {
    switch (style) {
      case AppThemeStyle.azure:
        return brightness == Brightness.dark ? _azureDark : _azureLight;
      case AppThemeStyle.lilac:
        return brightness == Brightness.dark ? _lilacDark : _lilacLight;
      case AppThemeStyle.apricot:
        return brightness == Brightness.dark ? _apricotDark : _apricotLight;
      case AppThemeStyle.classic:
        return brightness == Brightness.dark ? _classicDark : _classicLight;
    }
  }

  /// 设置页预览卡固定使用对应风格的浅色版本，保证预览与当前明暗无关。
  static AppPalette preview(AppThemeStyle style) =>
      forStyle(style, Brightness.light);

  // ---------------------------------------------------------------------------
  // 浅蓝 · 晴空蓝
  // ---------------------------------------------------------------------------

  static const AppPalette _azureLight = AppPalette(
    style: AppThemeStyle.azure,
    brightness: Brightness.light,
    ink: Color(0xFF0E1B33),
    scaffold: Color(0xFFEDF3FC),
    fieldFill: Color(0xFFF4F9FF),
    success: Color(0xFF0FA57C),
    warning: Color(0xFFEF8A3C),
    danger: Color(0xFFD1435B),
    gold: Color(0xFFE5A12E),
    brandGradient: <Color>[Color(0xFF3D7BFF), Color(0xFF38C6DD)],
    navAccents: <Color>[
      Color(0xFF2F6BED),
      Color(0xFF0FAE9C),
      Color(0xFF6C63E8),
      Color(0xFFEFA23C),
      Color(0xFF2AA8DC),
      Color(0xFF647A96),
    ],
    shellGradient: <Color>[Color(0xFFF3F8FF), Color(0xFFE7F0FD)],
    shellGlowPrimary: Color(0xFF4C86FF),
    shellGlowSecondary: Color(0xFF48C6E8),
    sidebarGradient: <Color>[
      Color(0xFFFAFCFF),
      Color(0xFFEEF5FE),
      Color(0xFFE4EFFC),
    ],
    sidebarBorder: Color(0xFFD9E6F7),
    sidebarShadow: Color(0xFF1E3A66),
    sidebarGlowPrimary: Color(0xFF5B8CFF),
    sidebarGlowSecondary: Color(0xFF4FC9E0),
    sidebarTitle: Color(0xFF17294A),
    sidebarMuted: Color(0xFF7286A3),
    navInactiveLabel: Color(0xFF3C4D69),
    navInactiveSubtitle: Color(0xFF8B9CB4),
    topBarColor: Color(0xFFFFFFFF),
    topBarShadow: Color(0xFF1E3A66),
    mobileHeaderGradient: <Color>[
      Color(0xFFE4EFFF),
      Color(0xFFD7E8FF),
      Color(0xFFD4F0FB),
    ],
    mobileHeaderGlowPrimary: Color(0xFF5B8CFF),
    mobileHeaderGlowSecondary: Color(0xFF34C3DE),
    mobileNavBackground: Color(0xFFEAF1FB),
    heroGradient: <Color>[
      Color(0xFFE2EEFF),
      Color(0xFFD5E4FF),
      Color(0xFFD4EFFF),
      Color(0xFFE1F8F2),
    ],
    heroGlow: Color(0xFF5BC8F0),
    heroShadow: Color(0xFF2F6BED),
    heroPanelShadow: Color(0xFF2E4F96),
    softShadow: Color(0xFF1E3A66),
  );

  static const AppPalette _azureDark = AppPalette(
    style: AppThemeStyle.azure,
    brightness: Brightness.dark,
    ink: Color(0xFF0B1220),
    scaffold: Color(0xFF080E18),
    fieldFill: Color(0xFF182333),
    success: Color(0xFF5FE0BE),
    warning: Color(0xFFFFB86B),
    danger: Color(0xFFFF8FA8),
    gold: Color(0xFFFFC65C),
    brandGradient: <Color>[Color(0xFF8FB6FF), Color(0xFF54D8E6)],
    navAccents: <Color>[
      Color(0xFF8FB6FF),
      Color(0xFF5FE0C8),
      Color(0xFFA79BFF),
      Color(0xFFFFC46B),
      Color(0xFF5AC8F0),
      Color(0xFF9FB0C8),
    ],
    shellGradient: <Color>[Color(0xFF0A1220), Color(0xFF070C15)],
    shellGlowPrimary: Color(0xFF3D7BFF),
    shellGlowSecondary: Color(0xFF1FB8C9),
    sidebarGradient: <Color>[
      Color(0xFF101E35),
      Color(0xFF0B1526),
      Color(0xFF0A2230),
    ],
    sidebarBorder: Color(0x1AFFFFFF),
    sidebarShadow: Color(0xFF000000),
    sidebarGlowPrimary: Color(0xFF4C7DFF),
    sidebarGlowSecondary: Color(0xFF22B8C9),
    sidebarTitle: Color(0xFFF2F7FF),
    sidebarMuted: Color(0xFF93A9C8),
    navInactiveLabel: Color(0xFFD5E2F4),
    navInactiveSubtitle: Color(0x62FFFFFF),
    topBarColor: Color(0xFF101B2E),
    topBarShadow: Color(0xFF000000),
    mobileHeaderGradient: <Color>[
      Color(0xFF0E1D38),
      Color(0xFF17356B),
      Color(0xFF0B4050),
    ],
    mobileHeaderGlowPrimary: Color(0xFF4C7DFF),
    mobileHeaderGlowSecondary: Color(0xFF22C3D6),
    mobileNavBackground: Color(0xFF080E18),
    heroGradient: <Color>[
      Color(0xFF14264C),
      Color(0xFF1D3F82),
      Color(0xFF0B4A60),
      Color(0xFF0B3E52),
    ],
    heroGlow: Color(0xFF21C8D6),
    heroShadow: Color(0xFF1E56C8),
    heroPanelShadow: Color(0xFF000000),
    softShadow: Color(0xFF000000),
  );

  // ---------------------------------------------------------------------------
  // 浅紫 · 丁香紫
  // ---------------------------------------------------------------------------

  static const AppPalette _lilacLight = AppPalette(
    style: AppThemeStyle.lilac,
    brightness: Brightness.light,
    ink: Color(0xFF1B1230),
    scaffold: Color(0xFFF4F0FC),
    fieldFill: Color(0xFFFAF6FF),
    success: Color(0xFF0FA57C),
    warning: Color(0xFFEF8A3C),
    danger: Color(0xFFD1435B),
    gold: Color(0xFFE5A12E),
    brandGradient: <Color>[Color(0xFF8B6BF5), Color(0xFFD77BE8)],
    navAccents: <Color>[
      Color(0xFF7A5AE6),
      Color(0xFF16B5A3),
      Color(0xFF4D7BF5),
      Color(0xFFECA23E),
      Color(0xFFD96BB5),
      Color(0xFF7C7298),
    ],
    shellGradient: <Color>[Color(0xFFF8F4FF), Color(0xFFF0E8FC)],
    shellGlowPrimary: Color(0xFF9B7BFF),
    shellGlowSecondary: Color(0xFFE08BE8),
    sidebarGradient: <Color>[
      Color(0xFFFCF9FF),
      Color(0xFFF4EDFE),
      Color(0xFFEDE3FC),
    ],
    sidebarBorder: Color(0xFFE5DAF7),
    sidebarShadow: Color(0xFF3A2360),
    sidebarGlowPrimary: Color(0xFFA985FF),
    sidebarGlowSecondary: Color(0xFFE995EF),
    sidebarTitle: Color(0xFF261A44),
    sidebarMuted: Color(0xFF8477A0),
    navInactiveLabel: Color(0xFF463A61),
    navInactiveSubtitle: Color(0xFF9A8DB3),
    topBarColor: Color(0xFFFFFFFF),
    topBarShadow: Color(0xFF3A2360),
    mobileHeaderGradient: <Color>[
      Color(0xFFEFE4FF),
      Color(0xFFE4D4FF),
      Color(0xFFF7E3FF),
    ],
    mobileHeaderGlowPrimary: Color(0xFF9B7BFF),
    mobileHeaderGlowSecondary: Color(0xFFE08BE8),
    mobileNavBackground: Color(0xFFF1EAFB),
    heroGradient: <Color>[
      Color(0xFFEDE2FF),
      Color(0xFFE3D4FF),
      Color(0xFFF4E2FF),
      Color(0xFFFFE8F4),
    ],
    heroGlow: Color(0xFFC084FC),
    heroShadow: Color(0xFF7A5AE6),
    heroPanelShadow: Color(0xFF5A3C9E),
    softShadow: Color(0xFF3A2360),
  );

  static const AppPalette _lilacDark = AppPalette(
    style: AppThemeStyle.lilac,
    brightness: Brightness.dark,
    ink: Color(0xFF120C20),
    scaffold: Color(0xFF0B0813),
    fieldFill: Color(0xFF1E1732),
    success: Color(0xFF5FE0BE),
    warning: Color(0xFFFFB86B),
    danger: Color(0xFFFF8FA8),
    gold: Color(0xFFFFC65C),
    brandGradient: <Color>[Color(0xFFB79BFF), Color(0xFFEE9BE0)],
    navAccents: <Color>[
      Color(0xFFC4AAFF),
      Color(0xFF5FE0C8),
      Color(0xFF8FA8FF),
      Color(0xFFFFC97A),
      Color(0xFFF0A0DE),
      Color(0xFFB3A6CC),
    ],
    shellGradient: <Color>[Color(0xFF0C0816), Color(0xFF08050E)],
    shellGlowPrimary: Color(0xFF8B5CF6),
    shellGlowSecondary: Color(0xFFC05BD8),
    sidebarGradient: <Color>[
      Color(0xFF1B1330),
      Color(0xFF120C22),
      Color(0xFF251436),
    ],
    sidebarBorder: Color(0x1AFFFFFF),
    sidebarShadow: Color(0xFF000000),
    sidebarGlowPrimary: Color(0xFF8B5CF6),
    sidebarGlowSecondary: Color(0xFFC05BD8),
    sidebarTitle: Color(0xFFF5EFFF),
    sidebarMuted: Color(0xFFA695C4),
    navInactiveLabel: Color(0xFFE2D8F5),
    navInactiveSubtitle: Color(0x66FFFFFF),
    topBarColor: Color(0xFF161026),
    topBarShadow: Color(0xFF000000),
    mobileHeaderGradient: <Color>[
      Color(0xFF1C1236),
      Color(0xFF33205E),
      Color(0xFF4B1F52),
    ],
    mobileHeaderGlowPrimary: Color(0xFF9B7BFF),
    mobileHeaderGlowSecondary: Color(0xFFD77BE8),
    mobileNavBackground: Color(0xFF0B0813),
    heroGradient: <Color>[
      Color(0xFF241A45),
      Color(0xFF3B296B),
      Color(0xFF4C2358),
      Color(0xFF3A1B48),
    ],
    heroGlow: Color(0xFFD58BF0),
    heroShadow: Color(0xFF6D3FC0),
    heroPanelShadow: Color(0xFF000000),
    softShadow: Color(0xFF000000),
  );

  // ---------------------------------------------------------------------------
  // 浅杏 · 奶油杏桃
  // ---------------------------------------------------------------------------

  static const AppPalette _apricotLight = AppPalette(
    style: AppThemeStyle.apricot,
    brightness: Brightness.light,
    ink: Color(0xFF2E2019),
    scaffold: Color(0xFFFAF4EC),
    fieldFill: Color(0xFFFFF9F3),
    success: Color(0xFF2E8B6F),
    warning: Color(0xFFD98A3C),
    danger: Color(0xFFB54A5E),
    gold: Color(0xFFD9A03A),
    brandGradient: <Color>[Color(0xFFC06A4F), Color(0xFFE1A45E)],
    navAccents: <Color>[
      Color(0xFFB45F45),
      Color(0xFF4E9B7F),
      Color(0xFFC2667B),
      Color(0xFFD7943B),
      Color(0xFFA9785C),
      Color(0xFF8C7A6D),
    ],
    shellGradient: <Color>[Color(0xFFFDF8F2), Color(0xFFF7EBDD)],
    shellGlowPrimary: Color(0xFFE8A06A),
    shellGlowSecondary: Color(0xFFE7B08F),
    sidebarGradient: <Color>[
      Color(0xFFFFFCF7),
      Color(0xFFFCF2E8),
      Color(0xFFF8E8D9),
    ],
    sidebarBorder: Color(0xFFF0DFCD),
    sidebarShadow: Color(0xFF5A3A2A),
    sidebarGlowPrimary: Color(0xFFE8A06A),
    sidebarGlowSecondary: Color(0xFFD98BA0),
    sidebarTitle: Color(0xFF3A2A20),
    sidebarMuted: Color(0xFF8C7667),
    navInactiveLabel: Color(0xFF5A4638),
    navInactiveSubtitle: Color(0xFFA08A79),
    topBarColor: Color(0xFFFFFFFF),
    topBarShadow: Color(0xFF5A3A2A),
    mobileHeaderGradient: <Color>[
      Color(0xFFFBEFE2),
      Color(0xFFF9E3D0),
      Color(0xFFFBE9DF),
    ],
    mobileHeaderGlowPrimary: Color(0xFFE8A06A),
    mobileHeaderGlowSecondary: Color(0xFFE9B7C2),
    mobileNavBackground: Color(0xFFFBF3EA),
    heroGradient: <Color>[
      Color(0xFFFBE9D9),
      Color(0xFFF8DDC7),
      Color(0xFFFCEDD8),
      Color(0xFFF8E3E1),
    ],
    heroGlow: Color(0xFFF0A46E),
    heroShadow: Color(0xFFB45F45),
    heroPanelShadow: Color(0xFF7A4A33),
    softShadow: Color(0xFF5A3A2A),
  );

  static const AppPalette _apricotDark = AppPalette(
    style: AppThemeStyle.apricot,
    brightness: Brightness.dark,
    ink: Color(0xFF1A0F0A),
    scaffold: Color(0xFF120D0A),
    fieldFill: Color(0xFF241A14),
    success: Color(0xFF6FD3AE),
    warning: Color(0xFFFFC07A),
    danger: Color(0xFFFF9A9A),
    gold: Color(0xFFFFC65C),
    brandGradient: <Color>[Color(0xFFF0B090), Color(0xFFF2C17F)],
    navAccents: <Color>[
      Color(0xFFF0B090),
      Color(0xFF6FD3AE),
      Color(0xFFE8A0B0),
      Color(0xFFF2C17F),
      Color(0xFFD9A184),
      Color(0xFFC4AE9E),
    ],
    shellGradient: <Color>[Color(0xFF120D0A), Color(0xFF0C0806)],
    shellGlowPrimary: Color(0xFFC06A4F),
    shellGlowSecondary: Color(0xFFA45A6A),
    sidebarGradient: <Color>[
      Color(0xFF2A1C15),
      Color(0xFF1C120D),
      Color(0xFF2E1D1B),
    ],
    sidebarBorder: Color(0x1AFFFFFF),
    sidebarShadow: Color(0xFF000000),
    sidebarGlowPrimary: Color(0xFFD98A5C),
    sidebarGlowSecondary: Color(0xFFC05A6A),
    sidebarTitle: Color(0xFFFFF4EA),
    sidebarMuted: Color(0xFFC4AE9E),
    navInactiveLabel: Color(0xFFE8D8CB),
    navInactiveSubtitle: Color(0x66FFFFFF),
    topBarColor: Color(0xFF1B1411),
    topBarShadow: Color(0xFF000000),
    mobileHeaderGradient: <Color>[
      Color(0xFF2A1A12),
      Color(0xFF4A2E1F),
      Color(0xFF5A2A2E),
    ],
    mobileHeaderGlowPrimary: Color(0xFFE8A06A),
    mobileHeaderGlowSecondary: Color(0xFFD98BA0),
    mobileNavBackground: Color(0xFF120D0A),
    heroGradient: <Color>[
      Color(0xFF3A2318),
      Color(0xFF5A3624),
      Color(0xFF6A2E2E),
      Color(0xFF4A2A22),
    ],
    heroGlow: Color(0xFFF0A46E),
    heroShadow: Color(0xFF8A4630),
    heroPanelShadow: Color(0xFF000000),
    softShadow: Color(0xFF000000),
  );

  // ---------------------------------------------------------------------------
  // 靛蓝色系 · 靛蓝青绿（v4.0.0 视觉复刻）
  // ---------------------------------------------------------------------------

  static const AppPalette _classicLight = AppPalette(
    style: AppThemeStyle.classic,
    brightness: Brightness.light,
    ink: Color(0xFF0D1424),
    scaffold: Color(0xFFE9EFF8),
    fieldFill: Color(0xFFF6F8FC),
    success: Color(0xFF00A98F),
    warning: Color(0xFFE8590C),
    danger: Color(0xFFD1435B),
    gold: Color(0xFFE5A12E),
    brandGradient: <Color>[Color(0xFF5A6CFF), Color(0xFF12B8A6)],
    navAccents: <Color>[
      Color(0xFF4F63E8),
      Color(0xFF0FB5A3),
      Color(0xFF7C5CE5),
      Color(0xFFE5A12E),
      Color(0xFF2F6FED),
      Color(0xFF64748B),
    ],
    shellGradient: <Color>[Color(0xFFF1F5FC), Color(0xFFE6EDF8)],
    shellGlowPrimary: Color(0xFF4F63E8),
    shellGlowSecondary: Color(0xFF0FB5A3),
    sidebarGradient: <Color>[
      Color(0xFFF8FAFF),
      Color(0xFFEAF2FC),
      Color(0xFFE6F6F3),
    ],
    sidebarBorder: Color(0xFFDCE5F1),
    sidebarShadow: Color(0xFF1B2B4A),
    sidebarGlowPrimary: Color(0xFF5A6CFF),
    sidebarGlowSecondary: Color(0xFF0FB5A3),
    sidebarTitle: Color(0xFF19233A),
    sidebarMuted: Color(0xFF7A879E),
    navInactiveLabel: Color(0xFF3E4A61),
    navInactiveSubtitle: Color(0xFF94A0B4),
    topBarColor: Color(0xFFFFFFFF),
    topBarShadow: Color(0xFF1B2B4A),
    mobileHeaderGradient: <Color>[
      Color(0xFFE8F0FF),
      Color(0xFFDEEDFF),
      Color(0xFFDAF7F0),
    ],
    mobileHeaderGlowPrimary: Color(0xFF6B7BFF),
    mobileHeaderGlowSecondary: Color(0xFF24C7B2),
    mobileNavBackground: Color(0xFFE9EFF8),
    heroGradient: <Color>[
      Color(0xFFDCE8FF),
      Color(0xFFD4EAFF),
      Color(0xFFD3F6EA),
      Color(0xFFFFE4C8),
    ],
    heroGlow: Color(0xFF1AC8B5),
    heroShadow: Color(0xFF4F63E8),
    heroPanelShadow: Color(0xFF304B96),
    softShadow: Color(0xFF1B2B4A),
  );

  static const AppPalette _classicDark = AppPalette(
    style: AppThemeStyle.classic,
    brightness: Brightness.dark,
    ink: Color(0xFF0D1424),
    scaffold: Color(0xFF090E18),
    fieldFill: Color(0xFF1A2334),
    success: Color(0xFF5FE3D0),
    warning: Color(0xFFFFB86B),
    danger: Color(0xFFFF7D97),
    gold: Color(0xFFFFC65C),
    brandGradient: <Color>[Color(0xFF6C7CFF), Color(0xFF16BFA9)],
    navAccents: <Color>[
      Color(0xFF4F63E8),
      Color(0xFF0FB5A3),
      Color(0xFF7C5CE5),
      Color(0xFFE5A12E),
      Color(0xFF2F6FED),
      Color(0xFF64748B),
    ],
    shellGradient: <Color>[Color(0xFF0B111D), Color(0xFF090E18)],
    shellGlowPrimary: Color(0xFF4F63E8),
    shellGlowSecondary: Color(0xFF0FB5A3),
    sidebarGradient: <Color>[
      Color(0xFF14203A),
      Color(0xFF0C1729),
      Color(0xFF09201F),
    ],
    sidebarBorder: Color(0x1AFFFFFF),
    sidebarShadow: Color(0xFF000000),
    sidebarGlowPrimary: Color(0xFF5A6CFF),
    sidebarGlowSecondary: Color(0xFF0FB5A3),
    sidebarTitle: Color(0xFFF3F6FC),
    sidebarMuted: Color(0xFF97A5C2),
    navInactiveLabel: Color(0xFFD7E1F2),
    navInactiveSubtitle: Color(0x5CFFFFFF),
    topBarColor: Color(0xFF111A2D),
    topBarShadow: Color(0xFF000000),
    mobileHeaderGradient: <Color>[
      Color(0xFF101A32),
      Color(0xFF1D2D64),
      Color(0xFF0E4A4D),
    ],
    mobileHeaderGlowPrimary: Color(0xFF6B7BFF),
    mobileHeaderGlowSecondary: Color(0xFF24C7B2),
    mobileNavBackground: Color(0xFF090E18),
    heroGradient: <Color>[
      Color(0xFF151F3F),
      Color(0xFF26347B),
      Color(0xFF0A5A58),
      Color(0xFF0A4E50),
    ],
    heroGlow: Color(0xFF1AC8B5),
    heroShadow: Color(0xFF2B3FAF),
    heroPanelShadow: Color(0xFF000000),
    softShadow: Color(0xFF000000),
  );

  @override
  AppPalette copyWith() => this;

  @override
  AppPalette lerp(covariant ThemeExtension<AppPalette>? other, double t) {
    if (other is! AppPalette) return this;
    if (identical(this, other) || t <= 0) return this;
    if (t >= 1) return other;
    Color mix(Color a, Color b) => Color.lerp(a, b, t) ?? b;
    List<Color> mixList(List<Color> a, List<Color> b) {
      final length = a.length < b.length ? a.length : b.length;
      return <Color>[for (var i = 0; i < length; i++) mix(a[i], b[i])];
    }

    return AppPalette(
      style: t < 0.5 ? style : other.style,
      brightness: t < 0.5 ? brightness : other.brightness,
      ink: mix(ink, other.ink),
      scaffold: mix(scaffold, other.scaffold),
      fieldFill: mix(fieldFill, other.fieldFill),
      success: mix(success, other.success),
      warning: mix(warning, other.warning),
      danger: mix(danger, other.danger),
      gold: mix(gold, other.gold),
      brandGradient: mixList(brandGradient, other.brandGradient),
      navAccents: mixList(navAccents, other.navAccents),
      shellGradient: mixList(shellGradient, other.shellGradient),
      shellGlowPrimary: mix(shellGlowPrimary, other.shellGlowPrimary),
      shellGlowSecondary: mix(shellGlowSecondary, other.shellGlowSecondary),
      sidebarGradient: mixList(sidebarGradient, other.sidebarGradient),
      sidebarBorder: mix(sidebarBorder, other.sidebarBorder),
      sidebarShadow: mix(sidebarShadow, other.sidebarShadow),
      sidebarGlowPrimary: mix(sidebarGlowPrimary, other.sidebarGlowPrimary),
      sidebarGlowSecondary: mix(
        sidebarGlowSecondary,
        other.sidebarGlowSecondary,
      ),
      sidebarTitle: mix(sidebarTitle, other.sidebarTitle),
      sidebarMuted: mix(sidebarMuted, other.sidebarMuted),
      navInactiveLabel: mix(navInactiveLabel, other.navInactiveLabel),
      navInactiveSubtitle: mix(navInactiveSubtitle, other.navInactiveSubtitle),
      topBarColor: mix(topBarColor, other.topBarColor),
      topBarShadow: mix(topBarShadow, other.topBarShadow),
      mobileHeaderGradient: mixList(
        mobileHeaderGradient,
        other.mobileHeaderGradient,
      ),
      mobileHeaderGlowPrimary: mix(
        mobileHeaderGlowPrimary,
        other.mobileHeaderGlowPrimary,
      ),
      mobileHeaderGlowSecondary: mix(
        mobileHeaderGlowSecondary,
        other.mobileHeaderGlowSecondary,
      ),
      mobileNavBackground: mix(mobileNavBackground, other.mobileNavBackground),
      heroGradient: mixList(heroGradient, other.heroGradient),
      heroGlow: mix(heroGlow, other.heroGlow),
      heroShadow: mix(heroShadow, other.heroShadow),
      heroPanelShadow: mix(heroPanelShadow, other.heroPanelShadow),
      softShadow: mix(softShadow, other.softShadow),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is AppPalette &&
        other.style == style &&
        other.brightness == brightness &&
        other.ink == ink &&
        other.scaffold == scaffold &&
        other.fieldFill == fieldFill &&
        other.success == success &&
        other.warning == warning &&
        other.danger == danger &&
        other.gold == gold &&
        _listEquals(other.brandGradient, brandGradient) &&
        _listEquals(other.navAccents, navAccents) &&
        _listEquals(other.shellGradient, shellGradient) &&
        other.shellGlowPrimary == shellGlowPrimary &&
        other.shellGlowSecondary == shellGlowSecondary &&
        _listEquals(other.sidebarGradient, sidebarGradient) &&
        other.sidebarBorder == sidebarBorder &&
        other.sidebarShadow == sidebarShadow &&
        other.sidebarGlowPrimary == sidebarGlowPrimary &&
        other.sidebarGlowSecondary == sidebarGlowSecondary &&
        other.sidebarTitle == sidebarTitle &&
        other.sidebarMuted == sidebarMuted &&
        other.navInactiveLabel == navInactiveLabel &&
        other.navInactiveSubtitle == navInactiveSubtitle &&
        other.topBarColor == topBarColor &&
        other.topBarShadow == topBarShadow &&
        _listEquals(other.mobileHeaderGradient, mobileHeaderGradient) &&
        other.mobileHeaderGlowPrimary == mobileHeaderGlowPrimary &&
        other.mobileHeaderGlowSecondary == mobileHeaderGlowSecondary &&
        other.mobileNavBackground == mobileNavBackground &&
        _listEquals(other.heroGradient, heroGradient) &&
        other.heroGlow == heroGlow &&
        other.heroShadow == heroShadow &&
        other.heroPanelShadow == heroPanelShadow &&
        other.softShadow == softShadow;
  }

  @override
  int get hashCode => Object.hashAll(<Object>[
    style,
    brightness,
    ink,
    scaffold,
    fieldFill,
    success,
    warning,
    danger,
    gold,
    Object.hashAll(brandGradient),
    Object.hashAll(navAccents),
    Object.hashAll(shellGradient),
    shellGlowPrimary,
    shellGlowSecondary,
    Object.hashAll(sidebarGradient),
    sidebarBorder,
    sidebarShadow,
    sidebarGlowPrimary,
    sidebarGlowSecondary,
    sidebarTitle,
    sidebarMuted,
    navInactiveLabel,
    navInactiveSubtitle,
    topBarColor,
    topBarShadow,
    Object.hashAll(mobileHeaderGradient),
    mobileHeaderGlowPrimary,
    mobileHeaderGlowSecondary,
    mobileNavBackground,
    Object.hashAll(heroGradient),
    heroGlow,
    heroShadow,
    heroPanelShadow,
    softShadow,
  ]);

  static bool _listEquals<T>(List<T> a, List<T> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}

/// 读取当前主题色板；主题未注入时按浅蓝色系兜底（便于组件单测）。
extension AppPaletteContext on BuildContext {
  AppPalette get palette {
    final theme = Theme.of(this);
    return theme.extension<AppPalette>() ??
        AppPalette.forStyle(AppThemeStyle.azure, theme.brightness);
  }

  /// 当前配色风格。
  AppThemeStyle get themeStyle => palette.style;
}
