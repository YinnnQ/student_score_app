import 'package:flutter/material.dart';

import '../core/app_palette.dart';
import '../services/settings_store.dart';

/// 设置写入回调：默认写入本地 JSON，测试可注入内存实现避免触碰真实配置。
typedef SettingsWriter = Future<void> Function(String key, Object? value);

/// 全局外观设置：明暗模式 + 配色风格。
///
/// 两项设置都写入本地 JSON 配置文件（`settings.json`），
/// Windows 与 Android 双端共用同一套读取逻辑，重启后保持上次选择。
class SettingsProvider extends ChangeNotifier {
  SettingsProvider({SettingsWriter? writer})
    : _writer = writer ?? SettingsStore.set;

  final SettingsWriter _writer;

  static const String _themeKey = 'theme_mode';
  static const String _styleKey = 'theme_style';
  static const String _styleExplicitKey = 'theme_style_explicit';
  static const String _styleMigratedKey = 'theme_default_classic_migrated';

  ThemeMode _themeMode = ThemeMode.light;
  AppThemeStyle _themeStyle = AppThemeStyle.classic;

  ThemeMode get themeMode => _themeMode;

  /// 当前配色风格：靛蓝 / 浅杏 / 浅蓝 / 浅紫。
  AppThemeStyle get themeStyle => _themeStyle;

  /// 明暗模式的中文标签。
  String get themeLabel {
    switch (_themeMode) {
      case ThemeMode.dark:
        return '深色';
      case ThemeMode.system:
        return '跟随系统';
      default:
        return '浅色';
    }
  }

  /// 设置页顶部徽标使用的完整外观描述，例如「晴空蓝 · 浅色」。
  String get appearanceLabel => '${_themeStyle.colorName} · $themeLabel';

  Future<void> load() async {
    final themeValue = await SettingsStore.get<String>(_themeKey);
    final styleValue = await SettingsStore.get<String>(_styleKey);
    final explicit = await SettingsStore.get<bool>(_styleExplicitKey) ?? false;
    final migrated = await SettingsStore.get<bool>(_styleMigratedKey) ?? false;
    ThemeMode mode;
    switch (themeValue) {
      case 'dark':
        mode = ThemeMode.dark;
        break;
      case 'system':
        mode = ThemeMode.system;
        break;
      default:
        mode = ThemeMode.light;
    }
    var style = AppThemeStyle.fromKey(styleValue);
    // 旧版本默认是浅蓝色系，且没有记录“用户是否手动选过”。
    // 仅对这批旧设置做一次迁移；用户手动选过的主题不会被覆盖。
    if (!explicit && !migrated && style == AppThemeStyle.azure) {
      style = AppThemeStyle.classic;
      await _writer(_styleKey, style.key);
    }
    if (!migrated) {
      await _writer(_styleMigratedKey, true);
    }
    if (mode == _themeMode && style == _themeStyle) return;
    _themeMode = mode;
    _themeStyle = style;
    notifyListeners();
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    if (_themeMode == mode) return;
    _themeMode = mode;
    notifyListeners();
    await _writer(
      _themeKey,
      mode == ThemeMode.dark
          ? 'dark'
          : (mode == ThemeMode.system ? 'system' : 'light'),
    );
  }

  /// 切换配色风格（靛蓝 / 浅杏 / 浅蓝 / 浅紫）。
  Future<void> setThemeStyle(AppThemeStyle style) async {
    if (_themeStyle == style) return;
    _themeStyle = style;
    notifyListeners();
    await _writer(_styleKey, style.key);
    // 记录用户主动选择，避免后续默认值迁移覆盖。
    await _writer(_styleExplicitKey, true);
  }

  /// 顶部快捷按钮：在两套配色之间循环。
  Future<void> cycleThemeStyle() => setThemeStyle(_themeStyle.next);
}
