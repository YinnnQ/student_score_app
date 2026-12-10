import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/app_info.dart';
import '../../core/app_theme.dart';
import '../widgets/hero_decor.dart';
import '../../providers/auth_provider.dart';
import '../../providers/settings_provider.dart';
import '../../data/seed_data.dart';
import '../dialogs/reset_demo_message.dart';
import '../../providers/student_provider.dart';
import '../../services/export_service.dart';
import '../../services/file_exchange_service.dart';
import '../../services/report_export_service.dart';
import '../dialogs/class_manage_dialog.dart';
import '../dialogs/login_dialog.dart';
import '../dialogs/confirm_dialog.dart';
import '../dialogs/csv_import_dialog.dart';
import '../responsive.dart';
import '../widgets/common.dart';

/// 系统设置页：及格线、主题、数据管理与关于信息。
///
/// 宽屏为左右两栏（及格线/主题 + 数据/关于），窄屏改为单列上下堆叠。
class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key, this.onOpenManage});

  /// 打开「课程与考试」管理页的回调。
  ///
  /// 移动端底部导航只放 5 个入口，课程与考试折叠在设置页，
  /// 由本卡片进入；桌面端侧边栏已有独立入口，回调可为空。
  final VoidCallback? onOpenManage;

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<StudentProvider>();
    final settings = context.watch<SettingsProvider>();
    final scheme = Theme.of(context).colorScheme;
    final palette = context.palette;

    final tiles = <Widget>[
      _SettingTile(
        icon: Icons.school_outlined,
        accent: scheme.primary,
        title: '课程与考试管理',
        value: '${provider.courses.length}',
        unit: '门课程',
        caption: '${provider.exams.length} 场考试 · 可增删改与排序',
        onTap: onOpenManage,
      ),
      _SettingTile(
        icon: Icons.groups_2_outlined,
        accent: const Color(0xFF6A4C93),
        title: '班级管理',
        value: '${provider.classes.length}',
        unit: '个班',
        caption: '当前 ${provider.selectedClassStudentCount} 人',
        onTap: () => showClassManageDialog(context),
      ),
      _SettingTile(
        icon: Icons.storage_rounded,
        accent: const Color(0xFF1565C0),
        title: '数据管理',
        value: '${provider.students.length}',
        unit: '名学生',
        caption: '备份 · 导出 · CSV 导入',
        onTap: () => _openSheet(
        context,
        '数据管理',
        (ctx) => _DataCard(
          provider: ctx.read<StudentProvider>(),
          embedded: true,
        ),
        icon: Icons.storage_rounded,
      ),
      ),
      _SettingTile(
        icon: Icons.palette_outlined,
        accent: const Color(0xFF2E7D32),
        title: '外观主题',
        value: '4',
        unit: '套配色',
        caption: settings.appearanceLabel,
        onTap: () => _openSheet(
        context,
        '外观主题',
        (ctx) => _ThemeCard(
          settings: ctx.read<SettingsProvider>(),
          embedded: true,
        ),
        icon: Icons.palette_outlined,
        maxWidth: 820,
      ),
      ),
      _SettingTile(
        icon: Icons.rule_rounded,
        accent: const Color(0xFFE8A33D),
        title: '及格线设置',
        value: provider.passingLine.toStringAsFixed(0),
        unit: '分',
        caption: '及格 ${provider.analyses.where((a) => a.average >= provider.passingLine).length}'
            '/${provider.analyses.length} 人',
        onTap: () => _openSheet(
        context,
        '及格线设置',
        (ctx) => _PassingLineCard(
          provider: ctx.read<StudentProvider>(),
          embedded: true,
        ),
        icon: Icons.rule_rounded,
      ),
      ),
      _SettingTile(
        icon: Icons.info_outline_rounded,
        accent: const Color(0xFF00A98F),
        title: '系统信息与隐私',
        value: 'v${AppInfo.version}',
        unit: '',
        caption: '构建号 ${AppInfo.build} · 本地存储 · 不联网',
        onTap: () => _openSheet(
        context,
        '系统信息与隐私',
        (ctx) => _AboutCard(
          provider: ctx.read<StudentProvider>(),
          embedded: true,
        ),
        icon: Icons.info_outline_rounded,
      ),
      ),
    ];

    return SingleChildScrollView(
      padding: context.pagePadding,
      child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1120),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _ProfileHero(provider: provider, settings: settings),
              const SizedBox(height: 20),
              LayoutBuilder(
                builder: (context, constraints) {
                  final compact =
                      MediaQuery.sizeOf(context).width < 620;
                  final gap = compact ? 10.0 : 14.0;
                  final columns = gridColumns(
                    constraints.maxWidth,
                    // 手机上一列太宽、卡片显得又高又空，改为两列瓦片
                    minTileWidth: compact ? 150 : 300,
                    spacing: gap,
                    maxColumns: compact ? 2 : 3,
                  );
                  final itemWidth =
                      (constraints.maxWidth - gap * (columns - 1)) / columns;
                  return Wrap(
                    spacing: gap,
                    runSpacing: gap,
                    children: [
                      for (final tile in tiles)
                        SizedBox(width: itemWidth, child: tile),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _openSheet(
    BuildContext context,
    String title,
    WidgetBuilder body, {
    IconData? icon,
    double maxWidth = 640,
  }) {
    final scheme = Theme.of(context).colorScheme;
    return showDialog<void>(
      context: context,
      builder: (dialogContext) => Dialog(
        backgroundColor: scheme.surface,
        insetPadding: const EdgeInsets.all(26),
        elevation: 24,
        shadowColor: scheme.shadow.withValues(alpha: 0.20),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(
            color: scheme.outlineVariant.withValues(alpha: 0.85),
          ),
        ),
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: maxWidth, maxHeight: 700),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(26, 22, 14, 18),
                child: Row(
                  children: [
                    if (icon != null) ...[
                      Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          color: scheme.primary.withValues(alpha: 0.10),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(icon, size: 20, color: scheme.primary),
                      ),
                      const SizedBox(width: 13),
                    ],
                    Expanded(
                      child: Text(
                        title,
                        style: const TextStyle(
                          fontSize: 16.5,
                          letterSpacing: -0.3,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: '关闭',
                      icon: const Icon(Icons.close_rounded, size: 20),
                      onPressed: () => Navigator.of(dialogContext).pop(),
                    ),
                  ],
                ),
              ),
              Divider(
                height: 1,
                color: scheme.outlineVariant.withValues(alpha: 0.7),
              ),
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(26, 22, 26, 24),
                  // 弹窗内容需要跟随 provider 变化重建，
                  // 否则滑块、预设按钮点了界面不会刷新
                  child: Consumer<StudentProvider>(
                    builder: (sheetContext, _, _) =>
                        Consumer<SettingsProvider>(
                          builder: (sheetContext2, _, _) =>
                              body(sheetContext2),
                        ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 设置页顶部概览：用一组「当前策略」标签让页面有明确的开场。
class _SettingsHero extends StatelessWidget {
  const _SettingsHero({required this.provider, required this.settings});

  final StudentProvider provider;
  final SettingsProvider settings;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final palette = context.palette;
    final compact = context.isCompactLayout;
    final themeLabel = settings.appearanceLabel;
    final badges = <Widget>[
      _settingBadge(
        context,
        Icons.rule_rounded,
        '及格线 ${provider.passingLine.toStringAsFixed(0)} 分',
        scheme.primary,
      ),
      _settingBadge(
        context,
        Icons.palette_outlined,
        themeLabel,
        scheme.primary,
      ),
      _settingBadge(
        context,
        Icons.storage_rounded,
        '本地 SQLite',
        palette.success,
      ),
    ];
    return Container(
      padding: EdgeInsets.all(compact ? 16 : 20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            scheme.primary.withValues(alpha: 0.10),
            scheme.secondary.withValues(alpha: 0.045),
            scheme.surface.withValues(alpha: 0.20),
          ],
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: scheme.primary.withValues(alpha: 0.14)),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final intro = Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      scheme.primary.withValues(alpha: 0.20),
                      scheme.secondary.withValues(alpha: 0.10),
                    ],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(13),
                  border: Border.all(
                    color: scheme.primary.withValues(alpha: 0.14),
                  ),
                ),
                child: Icon(
                  Icons.tune_rounded,
                  size: 22,
                  color: scheme.primary,
                ),
              ),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      '按你的教学规则工作',
                      style: TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.1,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '及格线、外观与数据策略均保存在本机，修改后立即生效。',
                      style: TextStyle(
                        fontSize: compact ? 10 : 11,
                        height: 1.5,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );
          if (constraints.maxWidth < 720) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                intro,
                const SizedBox(height: 12),
                Wrap(spacing: 7, runSpacing: 7, children: badges),
              ],
            );
          }
          return Row(
            children: [
              Expanded(child: intro),
              const SizedBox(width: 20),
              Wrap(spacing: 7, runSpacing: 7, children: badges),
            ],
          );
        },
      ),
    );
  }

  Widget _settingBadge(
    BuildContext context,
    IconData icon,
    String label,
    Color color,
  ) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      // 上下补偿汉字行盒偏差
      padding: const EdgeInsets.fromLTRB(10, 5, 10, 7),
      decoration: BoxDecoration(
        color: Theme.of(context).cardTheme.color?.withValues(alpha: 0.78),
        borderRadius: BorderRadius.circular(9),
        border: Border.all(color: color.withValues(alpha: 0.16)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: color),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              fontSize: 10,
              height: 1.0,
              fontWeight: FontWeight.w700,
              color: scheme.onSurface.withValues(alpha: 0.88),
            ),
          ),
        ],
      ),
    );
  }
}

/// 及格线设置。
class _PassingLineCard extends StatelessWidget {
  const _PassingLineCard({required this.provider, this.embedded = false});

  /// 弹窗内使用：不套卡片外壳，直接给内容。
  final bool embedded;

  final StudentProvider provider;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final palette = context.palette;
    final line = provider.passingLine;
    final passAt60 = provider.analyses.where((a) => a.average >= 60).length;
    final passAtLine = provider.analyses.where((a) => a.average >= line).length;
    final dCount = provider.analyses
        .where((a) => a.average >= line && a.average < 70)
        .length;
    final fCount = provider.analyses.where((a) => a.average < line).length;

    return _CollapsibleSection(
      title: '及格线设置',
      subtitle:
          '作用于「${provider.currentExam?.name ?? '当前考试'}」；'
          '等级规则：A≥90、B≥80、C≥70、D≥及格线、F<及格线',
      summary:
          '当前 ${line.toStringAsFixed(0)} 分 · 及格 $passAtLine/${provider.analyses.length} 人',
      icon: Icons.rule_rounded,
      flat: embedded,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 当前值：给弹窗一个明确的视觉落点
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                line.toStringAsFixed(0),
                style: TextStyle(
                  fontFamily: 'Manrope',
                  fontSize: 38,
                  height: 1.0,
                  letterSpacing: -1.0,
                  fontWeight: FontWeight.w800,
                  color: palette.gold,
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(left: 6, bottom: 6),
                child: Row(
                  children: [
                    Text(
                      '分',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: scheme.onSurface,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      // 行高压到 1.0，再按字形上下不对称补偿：
                      // 上 3.5 / 下 5.5 → 视觉上下留白相等
                      padding: const EdgeInsets.fromLTRB(9, 3.5, 9, 5.5),
                      decoration: BoxDecoration(
                        color: palette.gold.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        '当前及格线',
                        style: TextStyle(
                          fontSize: 11.5,
                          height: 1.0,
                          fontWeight: FontWeight.w700,
                          color: palette.gold,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const Spacer(),
              Text(
                '作用于「${provider.currentExam?.name ?? '当前考试'}」',
                style: TextStyle(
                  fontSize: 11.5,
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          LayoutBuilder(
            builder: (context, constraints) {
              final sliderRow = Row(
                children: [
                  Text(
                    '50',
                    style: TextStyle(
                      fontSize: 11,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  Expanded(
                    child: Slider(
                      value: line,
                      min: 50,
                      max: 70,
                      divisions: 20,
                      label: '${line.toStringAsFixed(0)} 分',
                      onChanged: (value) =>
                          provider.setPassingLine(value.roundToDouble()),
                    ),
                  ),
                  Text(
                    '70',
                    style: TextStyle(
                      fontSize: 11,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              );
              final presetChips = Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final preset in [60.0, 65.0])
                    _presetChip(
                      context,
                      label: '${preset.toStringAsFixed(0)} 分',
                      selected: (line - preset).abs() < 0.01,
                      onTap: () => provider.setPassingLine(preset),
                    ),
                ],
              );
              // 窄屏：滑块与预设按钮分两行，避免挤出可用宽度
              if (constraints.maxWidth < 430) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [sliderRow, const SizedBox(height: 6), presetChips],
                );
              }
              return Row(
                children: [
                  Expanded(child: sliderRow),
                  const SizedBox(width: 12),
                  presetChips,
                ],
              );
            },
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(13),
            decoration: BoxDecoration(
              color: scheme.primary.withValues(alpha: 0.045),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: scheme.primary.withValues(alpha: 0.13)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: _impactItem(
                    context,
                    '及格人数',
                    '$passAtLine / ${provider.analyses.length}',
                    scheme.primary,
                  ),
                ),
                _divider(scheme),
                Expanded(
                  child: _impactItem(
                    context,
                    'D 等级人数',
                    '$dCount 人',
                    palette.gold,
                  ),
                ),
                _divider(scheme),
                Expanded(
                  child: _impactItem(
                    context,
                    'F 等级人数',
                    '$fCount 人',
                    palette.danger,
                  ),
                ),
                _divider(scheme),
                Expanded(
                  child: _impactItem(
                    context,
                    '相对 60 分',
                    '${passAtLine - passAt60 >= 0 ? '+' : ''}${passAtLine - passAt60} 人',
                    passAtLine >= passAt60 ? palette.success : palette.danger,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Icon(
                Icons.info_outline_rounded,
                size: 14,
                color: scheme.onSurfaceVariant,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  '边界说明：59.9 分判为 F（不及格），60 分判为 D（及格），差异来自“≥”比较；'
                  '若把及格线改为 65，则 63 分的学生由 D 变为 F。',
                  style: TextStyle(
                    fontSize: 10.5,
                    height: 1.6,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _divider(ColorScheme scheme) => Container(
    width: 1,
    height: 30,
    color: scheme.outlineVariant.withValues(alpha: 0.6),
  );

  /// 预设分值的胶囊按钮：内边距完全可控，保证四边留白相等。
  Widget _presetChip(
    BuildContext context, {
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: Container(
          // 上下按字形不对称补偿：上 7.5 / 下 9.5 → 视觉相等
          padding: const EdgeInsets.fromLTRB(16, 7.5, 16, 9.5),
          decoration: BoxDecoration(
            color: selected
                ? scheme.primary.withValues(alpha: 0.10)
                : Colors.white,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: selected
                  ? scheme.primary.withValues(alpha: 0.55)
                  : scheme.outlineVariant.withValues(alpha: 0.85),
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12.5,
              height: 1.0,
              fontWeight: FontWeight.w700,
              color: selected ? scheme.primary : scheme.onSurfaceVariant,
            ),
          ),
        ),
      ),
    );
  }

  Widget _impactItem(
    BuildContext context,
    String label,
    String value,
    Color color,
  ) {
    return Column(
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 10.5,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w800,
            color: color,
          ),
        ),
      ],
    );
  }
}

/// 外观主题：两套浅色系配色 + 明暗模式。
///
/// 配色卡不是简单的色块，而是用该风格的真实色板画出迷你界面：
/// 侧边栏、渐变主视觉、卡片和柱状图都会随配色变化，
/// 用户不必先切换就能直观看出「晴空蓝」与「丁香紫」的整体差异。
class _ThemeCard extends StatelessWidget {
  const _ThemeCard({required this.settings, this.embedded = false});

  final SettingsProvider settings;

  /// 弹窗内使用：不套可折叠外壳，直接给内容。
  final bool embedded;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final body = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          LayoutBuilder(
            builder: (context, constraints) {
              // 宽屏一行四张；手机竖屏两列两行；极窄屏单列。
              // 用「卡片最小宽度」推算列数，避免密度不同的机型
              // （384dp / 411dp）落在固定阈值两侧而出现单列。
              const gap = 10.0;
              final columns = gridColumns(
                constraints.maxWidth,
                minTileWidth: 145,
                spacing: gap,
                maxColumns: 4,
              );
              final itemWidth =
                  (constraints.maxWidth - gap * (columns - 1)) / columns;
              return Wrap(
                spacing: gap,
                runSpacing: gap,
                children: [
                  for (final style in AppThemeStyle.values)
                    SizedBox(
                      width: itemWidth,
                      child: _ThemeStyleOption(
                        style: style,
                        settings: settings,
                      ),
                    ),
                ],
              );
            },
          ),
          const SizedBox(height: 16),
          Container(
            height: 1,
            color: scheme.outlineVariant.withValues(alpha: 0.55),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Icon(
                Icons.brightness_6_outlined,
                size: 15,
                color: scheme.onSurfaceVariant,
              ),
              const SizedBox(width: 6),
              const Text(
                '明暗模式',
                style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
              ),
              const Spacer(),
              Text(
                settings.themeLabel,
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
          const SizedBox(height: 9),
          Row(
            children: [
              _modeOption(
                context,
                ThemeMode.light,
                Icons.light_mode_outlined,
                '浅色',
              ),
              const SizedBox(width: 8),
              _modeOption(
                context,
                ThemeMode.dark,
                Icons.dark_mode_outlined,
                '深色',
              ),
              const SizedBox(width: 8),
              _modeOption(
                context,
                ThemeMode.system,
                Icons.brightness_auto_outlined,
                '跟随系统',
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            '四套配色都提供完整的浅色与深色版本；切换后侧边栏、图表、成绩单与弹窗会同步换色，'
            '选择会写入本地配置，重启后仍然保持。',
            style: TextStyle(
              fontSize: 10.5,
              height: 1.6,
              color: scheme.onSurfaceVariant,
            ),
          ),
        ],
      );

    if (embedded) return body;
    return _CollapsibleSection(
      title: '外观主题',
      subtitle: '靛蓝 / 杏桃 / 浅蓝 / 浅紫四套色系，选择后立即生效并保存到本机',
      summary: settings.appearanceLabel,
      icon: Icons.palette_outlined,
      child: body,
    );
  }

  Widget _modeOption(
    BuildContext context,
    ThemeMode mode,
    IconData icon,
    String label,
  ) {
    final scheme = Theme.of(context).colorScheme;
    final selected = settings.themeMode == mode;
    return Expanded(
      child: InkWell(
        onTap: () => settings.setThemeMode(mode),
        borderRadius: BorderRadius.circular(11),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOut,
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: selected
                ? scheme.primary.withValues(alpha: 0.10)
                : scheme.surfaceContainerLow,
            borderRadius: BorderRadius.circular(11),
            border: Border.all(
              color: selected
                  ? scheme.primary.withValues(alpha: 0.46)
                  : scheme.outlineVariant,
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 15,
                color: selected ? scheme.primary : scheme.onSurfaceVariant,
              ),
              const SizedBox(width: 5),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    color: selected ? scheme.primary : scheme.onSurface,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 单张配色卡：迷你界面预览 + 名称 + 选中标识 + 品牌渐变条。
class _ThemeStyleOption extends StatelessWidget {
  const _ThemeStyleOption({required this.style, required this.settings});

  final AppThemeStyle style;
  final SettingsProvider settings;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final preview = AppPalette.preview(style);
    final selected = settings.themeStyle == style;
    return Semantics(
      button: true,
      selected: selected,
      label: '${style.label} ${style.colorName}',
      child: InkWell(
        onTap: () => settings.setThemeStyle(style),
        borderRadius: BorderRadius.circular(16),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOut,
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: selected
                ? scheme.primary.withValues(alpha: 0.055)
                : scheme.surfaceContainerLow,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: selected
                  ? scheme.primary.withValues(alpha: 0.62)
                  : scheme.outlineVariant,
              width: selected ? 1.6 : 1,
            ),
            boxShadow: selected
                ? [
                    BoxShadow(
                      color: scheme.primary.withValues(alpha: 0.16),
                      blurRadius: 18,
                      offset: const Offset(0, 8),
                    ),
                  ]
                : null,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _MiniThemePreview(palette: preview),
              const SizedBox(height: 9),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          style.label,
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w800,
                            color: scheme.onSurface,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${style.colorName} · ${style.englishName}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 10.5,
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 6),
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    width: 18,
                    height: 18,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: selected ? scheme.primary : Colors.transparent,
                      border: Border.all(
                        color: selected
                            ? scheme.primary
                            : scheme.outline.withValues(alpha: 0.55),
                        width: 1.3,
                      ),
                    ),
                    child: selected
                        ? const Icon(
                            Icons.check_rounded,
                            size: 12,
                            color: Colors.white,
                          )
                        : null,
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Container(
                height: 5,
                decoration: BoxDecoration(
                  gradient: LinearGradient(colors: preview.brandGradient),
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 用真实色板绘制的迷你界面：侧边栏 + 顶部栏 + 两张卡片 + 柱状图。
///
/// 只使用 [AppPalette] 中的颜色，不依赖当前主题，
/// 因此无论当前是浅蓝还是浅紫、浅色还是深色，预览都稳定对应目标风格。
class _MiniThemePreview extends StatelessWidget {
  const _MiniThemePreview({required this.palette});

  final AppPalette palette;

  static const Color _ink = Color(0xFF1B2440);

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 94,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(11),
        child: Stack(
          fit: StackFit.expand,
          children: [
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: palette.heroGradient,
                ),
              ),
            ),
            Positioned(
              right: -20,
              top: -26,
              child: Container(
                width: 76,
                height: 76,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: palette.heroGlow.withValues(alpha: 0.16),
                ),
              ),
            ),
            Row(
              children: [
                Container(
                  width: 36,
                  padding: const EdgeInsets.fromLTRB(6, 7, 6, 7),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(colors: palette.sidebarGradient),
                    border: Border(
                      right: BorderSide(color: palette.sidebarBorder),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 12,
                        height: 12,
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: palette.brandGradient,
                          ),
                          borderRadius: BorderRadius.circular(3.5),
                        ),
                      ),
                      const SizedBox(height: 9),
                      for (var i = 0; i < 4; i++) ...[
                        Container(
                          width: i == 0 ? 23 : 18,
                          height: 4,
                          decoration: BoxDecoration(
                            color: i == 0
                                ? palette.style.primary.withValues(alpha: 0.85)
                                : palette.style.primary.withValues(alpha: 0.28),
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                        const SizedBox(height: 5),
                      ],
                    ],
                  ),
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(7, 7, 7, 6),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 34,
                              height: 4,
                              decoration: BoxDecoration(
                                color: _ink.withValues(alpha: 0.52),
                                borderRadius: BorderRadius.circular(2),
                              ),
                            ),
                            const Spacer(),
                            Container(
                              width: 8,
                              height: 8,
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.88),
                                shape: BoxShape.circle,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            Expanded(
                              child: _miniCard(
                                palette.style.primary,
                                trailing: palette.navAccents[1],
                              ),
                            ),
                            const SizedBox(width: 4),
                            Expanded(
                              child: _miniCard(
                                palette.navAccents[3],
                                trailing: palette.navAccents[2],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Expanded(
                          child: Container(
                            padding: const EdgeInsets.fromLTRB(5, 4, 5, 3),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.78),
                              borderRadius: BorderRadius.circular(5),
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                for (var i = 0; i < 5; i++) ...[
                                  Expanded(
                                    child: Container(
                                      height: const [
                                        7.0,
                                        13.0,
                                        10.0,
                                        17.0,
                                        14.0,
                                      ][i],
                                      decoration: BoxDecoration(
                                        gradient: LinearGradient(
                                          begin: Alignment.bottomCenter,
                                          end: Alignment.topCenter,
                                          colors: [
                                            palette.navAccents[i].withValues(
                                              alpha: 0.92,
                                            ),
                                            palette.navAccents[i].withValues(
                                              alpha: 0.52,
                                            ),
                                          ],
                                        ),
                                        borderRadius: BorderRadius.circular(
                                          1.5,
                                        ),
                                      ),
                                    ),
                                  ),
                                  if (i < 4) const SizedBox(width: 3),
                                ],
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _miniCard(Color accent, {required Color trailing}) {
    return Container(
      height: 26,
      padding: const EdgeInsets.fromLTRB(4, 4, 4, 3),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.86),
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: Colors.white.withValues(alpha: 0.9)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 4,
                height: 4,
                decoration: BoxDecoration(
                  color: accent,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 2.5),
              Expanded(
                child: Container(
                  height: 2.6,
                  decoration: BoxDecoration(
                    color: _ink.withValues(alpha: 0.40),
                    borderRadius: BorderRadius.circular(1.3),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              Container(
                width: 15,
                height: 3.2,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.85),
                  borderRadius: BorderRadius.circular(1.6),
                ),
              ),
              const Spacer(),
              Container(
                width: 6,
                height: 2.6,
                decoration: BoxDecoration(
                  color: trailing.withValues(alpha: 0.55),
                  borderRadius: BorderRadius.circular(1.3),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// 数据管理。
class _DataCard extends StatelessWidget {
  const _DataCard({required this.provider, this.embedded = false});

  /// 弹窗内使用：不套卡片外壳，直接给内容。
  final bool embedded;

  final StudentProvider provider;

  Future<void> _export(BuildContext context, {bool excel = true}) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      final path = excel
          ? await provider.exportXlsx()
          : await provider.exportCsv();
      _showFilePath(
        messenger,
        path,
        title: '成绩单已导出',
        shareText: excel ? '学生成绩单 Excel' : '学生成绩单 CSV',
      );
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('导出失败：$e')));
    }
  }

  Future<void> _importCsv(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    final result = await showCsvImportDialog(context);
    if (result == null) return;
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          '导入完成：新增 ${result.inserted} 人、更新 ${result.updated} 人、'
          '跳过 ${result.skipped} 人、失败 ${result.failed} 行',
        ),
        duration: const Duration(seconds: 4),
      ),
    );
  }

  Future<void> _backup(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      final path = await provider.createBackup();
      _showFilePath(
        messenger,
        path,
        title: 'JSON 备份已生成',
        shareText: '学生成绩管理系统 JSON 备份',
      );
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('备份失败：$e')));
    }
  }

  Future<void> _openBackupCenter(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    List<BackupFileInfo> backups;
    try {
      backups = await context.read<StudentProvider>().listBackups();
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('读取备份列表失败：$e')));
      return;
    }
    if (!context.mounted) return;
    final selected = await showDialog<BackupFileInfo>(
      context: context,
      builder: (dialogContext) => _BackupCenterDialog(backups: backups),
    );
    if (selected == null || !context.mounted) return;
    await _restoreSelected(context, selected);
  }

  /// 恢复前先展示备份时间、数据量，再执行“安全备份 → 恢复”。
  Future<void> _restoreSelected(
    BuildContext context,
    BackupFileInfo backup,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    if (!backup.readable) {
      messenger.showSnackBar(
        SnackBar(content: Text(backup.error ?? '该备份无法解析，未执行恢复')),
      );
      return;
    }
    final counts =
        '${backup.studentCount ?? 0} 名学生 · '
        '${backup.courseCount ?? 0} 门课程 · '
        '${backup.examCount ?? 0} 场考试 · '
        '${backup.scoreCount ?? 0} 条成绩';
    final ok = await showConfirmDialog(
      context,
      title: '恢复备份：${_formatBackupTime(backup.modified)}',
      message:
          '将读取：${backup.fileName}\n'
          '包含：$counts\n'
          '覆盖当前全部学生、课程与成绩数据。确认后会先自动备份当前数据，再执行恢复。',
      confirmText: '备份并恢复',
      icon: Icons.restore_rounded,
    );
    if (!ok) return;
    final safetyPath = await _safetyBackup(messenger, '恢复');
    if (safetyPath == null) return;
    final restoredPath = await context
        .read<StudentProvider>()
        .restoreBackupFromPath(backup.path);
    messenger.showSnackBar(
      SnackBar(
        content: Text('已从备份恢复：$restoredPath\n恢复前安全备份：$safetyPath'),
        duration: const Duration(seconds: 8),
      ),
    );
  }

  String _formatBackupTime(DateTime time) {
    String two(int value) => value.toString().padLeft(2, '0');
    return '${time.year}-${two(time.month)}-${two(time.day)} '
        '${two(time.hour)}:${two(time.minute)}:${two(time.second)}';
  }

  /// 选择设备上的任意 JSON 备份恢复（Android 走系统文件选择器）。
  Future<void> _restoreFromFile(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      final file = await FileExchangeService.pickJson();
      if (file == null || !context.mounted) return;
      final info = await context.read<StudentProvider>().inspectBackup(
        file.path,
      );
      if (!context.mounted) return;
      await _restoreSelected(context, info);
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('恢复失败：$e')));
    }
  }

  /// 显示文件路径；移动端提供“分享”，桌面端提供“打开所在文件夹”。
  void _showFilePath(
    ScaffoldMessengerState messenger,
    String path, {
    required String title,
    required String shareText,
  }) {
    final canShare = FileExchangeService.canShare;
    messenger.showSnackBar(
      SnackBar(
        content: Text(canShare ? '$title，可分享到其他应用' : '$title：$path'),
        duration: const Duration(seconds: 6),
        action: canShare
            ? SnackBarAction(
                label: '分享',
                onPressed: () async {
                  try {
                    await FileExchangeService.shareFile(path, text: shareText);
                  } catch (e) {
                    messenger.showSnackBar(SnackBar(content: Text('分享失败：$e')));
                  }
                },
              )
            : SnackBarAction(
                label: '打开文件夹',
                onPressed: () => ReportExportService.openInExplorer(path),
              ),
      ),
    );
  }

  /// 危险操作前的最后防线：备份失败时返回 null，调用方必须停止后续写入。
  Future<String?> _safetyBackup(
    ScaffoldMessengerState messenger,
    String operation,
  ) async {
    try {
      return await provider.createBackup();
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(content: Text('$operation已取消：安全备份失败（$e），原数据未修改')),
      );
      return null;
    }
  }

  Future<void> _reset(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    final ok = await showConfirmDialog(
      context,
      title: '重置为演示数据',
      message:
          '${resetDemoIntro()}\n'
          '确认后会先自动留存当前数据的安全备份；备份失败则取消重置。',
      confirmText: '备份并重置',
      danger: true,
      icon: Icons.settings_backup_restore_rounded,
    );
    if (!ok) return;
    try {
      final safetyPath = await _safetyBackup(messenger, '重置');
      if (safetyPath == null) return;
      await provider.resetDemoData();
      messenger.showSnackBar(
        SnackBar(
          content: Text('已重置为演示数据\n重置前安全备份：$safetyPath'),
          duration: const Duration(seconds: 8),
        ),
      );
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('重置失败：$e')));
    }
  }

  Future<void> _clear(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    final ok = await showConfirmDialog(
      context,
      title: '清空全部学生',
      message:
          '将删除数据库中全部学生与成绩记录（课程与考试场次保留）。\n'
          '确认后会先自动留存安全备份；备份失败则取消清空。',
      confirmText: '备份并清空',
      danger: true,
      icon: Icons.delete_forever_rounded,
    );
    if (!ok) return;
    try {
      final safetyPath = await _safetyBackup(messenger, '清空');
      if (safetyPath == null) return;
      await provider.clearAllData();
      messenger.showSnackBar(
        SnackBar(
          content: Text('已清空全部学生数据\n清空前安全备份：$safetyPath'),
          duration: const Duration(seconds: 8),
        ),
      );
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('清空失败：$e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final palette = context.palette;
    return _CollapsibleSection(
      title: '数据管理',
      subtitle: '本地 SQLite 与 JSON 备份',
      summary:
          '${provider.students.length} 名学生 · ${provider.courses.length} 门课程',
      icon: Icons.storage_rounded,
      flat: embedded,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: scheme.surfaceContainerHighest.withValues(alpha: 0.45),
              borderRadius: BorderRadius.circular(9),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _pathRow(context, '数据库文件', provider.dataPath, isExport: false),
                const SizedBox(height: 7),
                _pathRow(
                  context,
                  '导出目录',
                  provider.exportDirectory,
                  isExport: true,
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          _action(
            context,
            Icons.table_view_rounded,
            '导出成绩（Excel）',
            '列宽已适配、表头冻结、学号按文本保存，打开即完整显示',
            scheme.primary,
            () => _export(context, excel: true),
          ),
          _action(
            context,
            Icons.file_download_outlined,
            '导出成绩（CSV）',
            '通用文本格式；Excel 打开后若列宽不足需手动拉宽',
            scheme.primary,
            () => _export(context, excel: false),
          ),
          _action(
            context,
            Icons.upload_file_rounded,
            '导入成绩（CSV / Excel）',
            '支持 .csv 与 .xlsx，可选择文件或读取导出目录中的成绩单',
            scheme.primary,
            () => _importCsv(context),
          ),
          _action(
            context,
            Icons.backup_outlined,
            '生成 JSON 备份',
            '保存完整的四表结构与全部成绩记录，可分享到其他应用',
            palette.success,
            () => _backup(context),
          ),
          _action(
            context,
            Icons.history_rounded,
            '备份中心 / 恢复',
            '查看备份时间、数据量与完整清单，再决定恢复',
            scheme.secondary,
            () => _openBackupCenter(context),
          ),
          if (FileExchangeService.canPick)
            _action(
              context,
              Icons.file_open_outlined,
              '选择备份文件恢复',
              '从设备选择任意 JSON 备份，适合换机或从网盘恢复',
              palette.navAccents[4],
              () => _restoreFromFile(context),
            ),
          _action(
            context,
            Icons.settings_backup_restore_rounded,
            '重置演示数据',
            '恢复 ${kSeedClasses.length} 个班级 · ${kSeedStudents.length} 名学生 × '
              '${kSeedCourses.length} 门课程的初始数据',
            palette.warning,
            () => _reset(context),
          ),
          _action(
            context,
            Icons.delete_forever_rounded,
            '清空全部学生',
            '删除所有学生及成绩记录',
            scheme.error,
            () => _clear(context),
          ),
        ],
      ),
    );
  }

  Widget _pathRow(
    BuildContext context,
    String label,
    String path, {
    required bool isExport,
  }) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                letterSpacing: 0.3,
                fontWeight: FontWeight.w600,
                color: scheme.onSurfaceVariant,
              ),
            ),
            const Spacer(),
            IconButton(
              tooltip: '复制完整路径',
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: path));
                if (!context.mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('完整路径已复制'),
                    duration: Duration(seconds: 1),
                  ),
                );
              },
              icon: const Icon(Icons.copy_rounded, size: 13),
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints.tightFor(width: 24, height: 24),
              visualDensity: VisualDensity.compact,
            ),
          ],
        ),
        const SizedBox(height: 2),
        Tooltip(
          message: path,
          child: Text(
            _displayPath(path, isExport: isExport),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 10.5,
              fontFamily: 'Consolas',
              height: 1.35,
            ),
          ),
        ),
      ],
    );
  }

  /// 设置页只显示用户可理解的路径；完整路径放在复制按钮和 Tooltip 中。
  String _displayPath(String path, {required bool isExport}) {
    final normalized = path.replaceAll('\\', '/');
    if (normalized.contains('/data/user/') ||
        normalized.contains('/data/data/')) {
      return isExport
          ? '应用私有目录 / files/export'
          : '应用私有目录 / databases/student_score.db';
    }
    if (isExport) {
      if (normalized.endsWith('/Documents/学生成绩管理系统')) {
        return r'文档\学生成绩管理系统';
      }
      if (normalized.endsWith('/export')) return r'...\export';
      return '.../${normalized.split('/').last}';
    }
    if (normalized.endsWith('/student_score.db')) {
      return r'%APPDATA%\StudentScoreApp\student_score.db';
    }
    return normalized.split('/').last;
  }

  Widget _action(
    BuildContext context,
    IconData icon,
    String title,
    String subtitle,
    Color color,
    VoidCallback onTap,
  ) {
    final scheme = Theme.of(context).colorScheme;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 4),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, size: 18, color: color),
            ),
            const SizedBox(width: 13),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 13.5,
                      height: 1.25,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontSize: 11.5,
                      height: 1.4,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              Icons.chevron_right_rounded,
              size: 16,
              color: scheme.onSurfaceVariant.withValues(alpha: 0.75),
            ),
          ],
        ),
      ),
    );
  }
}

/// 班级管理入口：显示班级数量与当前班级，点击打开管理对话框。
class _ClassEntryCard extends StatelessWidget {
  const _ClassEntryCard();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final provider = context.watch<StudentProvider>();
    return AppCard(
      padding: EdgeInsets.zero,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => showClassManageDialog(context),
          borderRadius: BorderRadius.circular(18),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 14, 14, 14),
            child: Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: scheme.secondary.withValues(alpha: 0.10),
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: Icon(
                    Icons.groups_2_outlined,
                    size: 20,
                    color: scheme.secondary,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        '班级管理',
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${provider.classes.length} 个班级 · 当前 '
                        '${provider.selectedClassName}'
                        '（${provider.selectedClassStudentCount} 人）',
                        style: TextStyle(
                          fontSize: 10.5,
                          color: scheme.onSurfaceVariant,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                Icon(
                  Icons.chevron_right_rounded,
                  size: 18,
                  color: scheme.onSurfaceVariant,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 备份中心：列出时间、数据量与大小，选中后才进入恢复确认。
class _BackupCenterDialog extends StatelessWidget {
  const _BackupCenterDialog({required this.backups});

  final List<BackupFileInfo> backups;

  String _time(DateTime time) {
    String two(int value) => value.toString().padLeft(2, '0');
    return '${time.year}-${two(time.month)}-${two(time.day)} '
        '${two(time.hour)}:${two(time.minute)}:${two(time.second)}';
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 560,
          maxHeight: MediaQuery.sizeOf(context).height * 0.78,
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: context.palette.brandGradient,
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: const Icon(
                      Icons.history_rounded,
                      color: Colors.white,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          '备份中心',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '选择要恢复的备份；恢复前会先自动备份当前数据',
                          style: TextStyle(
                            fontSize: 10.5,
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: '关闭',
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close_rounded, size: 18),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              if (backups.isEmpty)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(vertical: 28),
                  decoration: BoxDecoration(
                    color: scheme.surfaceContainerHighest.withValues(
                      alpha: 0.4,
                    ),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    children: [
                      Icon(
                        Icons.inventory_2_outlined,
                        size: 28,
                        color: scheme.onSurfaceVariant,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        '还没有 JSON 备份',
                        style: TextStyle(
                          fontSize: 12,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                )
              else
                Flexible(
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: backups.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 6),
                    itemBuilder: (context, index) {
                      final backup = backups[index];
                      final readable = backup.readable;
                      return Material(
                        color: scheme.surfaceContainerHighest.withValues(
                          alpha: index == 0 ? 0.38 : 0.22,
                        ),
                        borderRadius: BorderRadius.circular(11),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(11),
                          onTap: readable
                              ? () => Navigator.pop(context, backup)
                              : null,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 11,
                              vertical: 9,
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  readable
                                      ? Icons.restore_rounded
                                      : Icons.error_outline_rounded,
                                  size: 17,
                                  color: readable
                                      ? scheme.secondary
                                      : scheme.error,
                                ),
                                const SizedBox(width: 9),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Text(
                                            _time(backup.modified),
                                            style: const TextStyle(
                                              fontSize: 11.5,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                          if (index == 0) ...[
                                            const SizedBox(width: 6),
                                            Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 5,
                                                    vertical: 1,
                                                  ),
                                              decoration: BoxDecoration(
                                                color:
                                                    scheme.secondaryContainer,
                                                borderRadius:
                                                    BorderRadius.circular(5),
                                              ),
                                              child: Text(
                                                '最近',
                                                style: TextStyle(
                                                  fontSize: 8.5,
                                                  color: scheme
                                                      .onSecondaryContainer,
                                                  fontWeight: FontWeight.w700,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ],
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        readable
                                            ? '${backup.studentCount ?? 0} 学生 · '
                                                  '${backup.courseCount ?? 0} 课程 · '
                                                  '${backup.examCount ?? 0} 考试 · '
                                                  '${backup.scoreCount ?? 0} 成绩 · '
                                                  '${backup.sizeLabel}'
                                            : (backup.error ?? '无法解析'),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 9.5,
                                          color: readable
                                              ? scheme.onSurfaceVariant
                                              : scheme.error,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Icon(
                                  readable
                                      ? Icons.chevron_right_rounded
                                      : Icons.block_rounded,
                                  size: 18,
                                  color: scheme.onSurfaceVariant,
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Text(
                    '共 ${backups.length} 份备份',
                    style: TextStyle(
                      fontSize: 10,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  const Spacer(),
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('关闭'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 关于信息。
class _AboutCard extends StatelessWidget {
  const _AboutCard({required this.provider, this.embedded = false});

  /// 弹窗内使用：不套卡片外壳，直接给内容。
  final bool embedded;

  final StudentProvider provider;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final palette = context.palette;
    return _CollapsibleSection(
      title: '系统信息与隐私',
      subtitle: AppInfo.appNameEn,
      summary: 'v${AppInfo.version} · 构建号 ${AppInfo.build}',
      icon: Icons.info_outline_rounded,
      flat: embedded,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: palette.brandGradient,
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.school_rounded,
                  color: Colors.white,
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${AppInfo.appName} v${AppInfo.version}',
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '构建号 ${AppInfo.build} · Flutter + Provider + SQLite',
                      style: TextStyle(
                        fontSize: 10,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Divider(color: scheme.outlineVariant.withValues(alpha: 0.5)),
          const SizedBox(height: 8),
          const InfoLine(
            label: '开发者',
            value: '${AppInfo.developer}（${AppInfo.studentNo}）',
          ),
          const InfoLine(
            label: '班级',
            value: '${AppInfo.college} ${AppInfo.className}',
          ),
          const InfoLine(label: '课程', value: AppInfo.course),
          const InfoLine(label: '指导教师', value: AppInfo.teacher),
          const SizedBox(height: 12),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final tech in [
                'Flutter',
                'Dart 3',
                'Provider',
                'SQLite',
                'Material 3',
                'CustomPainter',
              ])
                Pill(label: tech, color: scheme.primary),
            ],
          ),
          const SizedBox(height: 14),
          Divider(color: scheme.outlineVariant.withValues(alpha: 0.5)),
          const SizedBox(height: 10),
          Row(
            children: [
              // 与下方条目同一套图标槽：18 宽居中，图标 18，间距 7
              SizedBox(
                width: 18,
                height: 18,
                child: Center(
                  child: Icon(
                    Icons.shield_outlined,
                    size: 18,
                    color: scheme.primary,
                  ),
                ),
              ),
              const SizedBox(width: 7),
              Text(
                '数据与隐私',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.2,
                  color: scheme.onSurface,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Divider(
                  height: 1,
                  color: scheme.primary.withValues(alpha: 0.16),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          _privacyRow(scheme, Icons.storage_rounded, '数据只存本机',
              '数据库路径：${provider.dataPath}'),
          _privacyRow(scheme, Icons.wifi_off_rounded, '不联网、不上传',
              '未申请网络权限，没有云端同步，也没有任何统计上报。'),
          _privacyRow(scheme, Icons.lock_outline_rounded, '无需账号密码',
              '单机单人使用，启动即用；不保存任何账号信息。'),
          _privacyRow(scheme, Icons.save_alt_rounded, '备份由你掌握',
              '在「数据管理」导出 JSON 备份，文件保存在本机目录，不经过服务器。'),
          const SizedBox(height: 0),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: scheme.surfaceContainerHighest.withValues(alpha: 0.4),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              '当前数据：${provider.students.length} 名学生 · '
              '${provider.courses.length} 门课程 · ${provider.exams.length} 场考试',
              style: TextStyle(fontSize: 10, color: scheme.onSurfaceVariant),
            ),
          ),
        ],
      ),
    );
  }
}


/// 可折叠设置分组：默认收起，只显示标题 + 当前取值摘要，
/// 点击标题展开具体选项，避免设置页把所有控件一次性铺开显得杂乱。
class _CollapsibleSection extends StatefulWidget {
  const _CollapsibleSection({
    required this.title,
    required this.icon,
    required this.summary,
    required this.child,
    this.subtitle,
    this.initiallyExpanded = true,
    this.flat = false,
  });

  final String title;
  final String? subtitle;
  final String summary;
  final IconData icon;
  final Widget child;
  final bool initiallyExpanded;

  /// 弹窗内使用：不要卡片外壳和折叠头，直接返回内容。
  final bool flat;

  @override
  State<_CollapsibleSection> createState() => _CollapsibleSectionState();
}

class _CollapsibleSectionState extends State<_CollapsibleSection> {
  late bool _open = widget.initiallyExpanded;

  @override
  Widget build(BuildContext context) {
    if (widget.flat) return widget.child;
    final scheme = Theme.of(context).colorScheme;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            onTap: () => setState(() => _open = !_open),
            borderRadius: BorderRadius.circular(10),
            child: SectionHeader(
              title: widget.title,
              subtitle: _open ? widget.subtitle : widget.summary,
              icon: widget.icon,
              trailing: AnimatedRotation(
                turns: _open ? 0.5 : 0,
                duration: const Duration(milliseconds: 200),
                curve: Curves.easeOutCubic,
                child: Icon(
                  Icons.expand_more_rounded,
                  size: 22,
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: _open
                ? Padding(
                    padding: const EdgeInsets.only(top: 14),
                    child: widget.child,
                  )
                : const SizedBox(width: double.infinity),
          ),
        ],
      ),
    );
  }
}


/// 设置页顶部：当前登录教师的个人资料卡。
///
/// 把「我是谁、当前策略是什么、怎么退出」集中放在最上方，
/// 下面的分组设置只负责具体参数，避免一进页面就面对一堆开关。
class _ProfileCard extends StatelessWidget {
  const _ProfileCard({required this.provider, required this.settings});

  final StudentProvider provider;
  final SettingsProvider settings;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final palette = context.palette;
    const userName = AppInfo.developer;
    final compact = MediaQuery.sizeOf(context).width < 900;

    final pills = Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        Pill(
          label: '及格线 ${provider.passingLine.toStringAsFixed(0)} 分',
          color: scheme.primary,
          icon: Icons.rule_rounded,
        ),
        Pill(
          label: settings.appearanceLabel,
          color: scheme.tertiary,
          icon: Icons.palette_outlined,
        ),
        Pill(
          label: '本地 SQLite',
          color: palette.success,
          icon: Icons.storage_rounded,
        ),
      ],
    );

    final identity = Row(
      children: [
        Container(
          width: 52,
          height: 52,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: palette.brandGradient,
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(17),
            boxShadow: [
              BoxShadow(
                color: scheme.primary.withValues(alpha: 0.22),
                blurRadius: 14,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Text(
            userName.substring(0, 1),
            style: const TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              color: Colors.white,
            ),
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Flexible(
                    child: Text(
                      userName,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        height: 1.2,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Pill(
                    label: '本地用户',
                    color: palette.success,
                    filled: true,
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                '成绩维护员 · ${AppInfo.className} · '
                '${AppInfo.college}',
                style: TextStyle(
                  fontSize: 11.5,
                  height: 1.4,
                  color: scheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                '账号 ${AppInfo.studentNo}',
                style: TextStyle(
                  fontSize: 10.5,
                  color: scheme.onSurfaceVariant.withValues(alpha: 0.9),
                ),
              ),
            ],
          ),
        ),
      ],
    );

    final actions = Column(
      crossAxisAlignment: compact
          ? CrossAxisAlignment.start
          : CrossAxisAlignment.end,
      mainAxisSize: MainAxisSize.min,
      children: [
        pills,
        const SizedBox(height: 12),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.shield_outlined,
              size: 14,
              color: palette.sidebarMuted,
            ),
            const SizedBox(width: 5),
            Text(
              '单机离线 · 无需登录',
              style: TextStyle(
                fontSize: compact ? 9.5 : 10.5,
                color: palette.sidebarMuted,
              ),
            ),
          ],
        ),
      ],
    );

    return AppCard(
      child: compact
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                identity,
                const SizedBox(height: 14),
                actions,
              ],
            )
          : Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(child: identity),
                const SizedBox(width: 16),
                actions,
              ],
            ),
    );
  }
}


/// 「课程与考试管理」入口：与班级管理卡同款式，点击进入课程与考试页。
class _ManageEntryCard extends StatelessWidget {
  const _ManageEntryCard({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final provider = context.watch<StudentProvider>();
    final courses = provider.courses.length;
    final exams = provider.exams.length;

    return AppCard(
      padding: EdgeInsets.zero,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(18),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 14, 14, 14),
            child: Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: scheme.primary.withValues(alpha: 0.10),
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: Icon(
                    Icons.school_outlined,
                    size: 20,
                    color: scheme.primary,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        '课程与考试管理',
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '$courses 门课程 · $exams 场考试，可增删改与调整排序',
                        style: TextStyle(
                          fontSize: 10.5,
                          color: scheme.onSurfaceVariant,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                Icon(
                  Icons.chevron_right_rounded,
                  size: 18,
                  color: scheme.onSurfaceVariant,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}


/// 顶部资料卡：左身份 + 一句职责说明，右侧账号操作卡，背景沿用共用装饰。
class _ProfileHero extends StatelessWidget {
  const _ProfileHero({required this.provider, required this.settings});

  final StudentProvider provider;
  final SettingsProvider settings;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final scheme = Theme.of(context).colorScheme;
    final compact = MediaQuery.sizeOf(context).width < 940;
    final auth = context.watch<AuthProvider>();

    final identity = Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Container(
          width: 68,
          height: 68,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: palette.brandGradient,
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(19),
            boxShadow: [
              BoxShadow(
                color: palette.heroShadow.withValues(alpha: 0.22),
                blurRadius: 16,
                offset: const Offset(0, 7),
              ),
            ],
          ),
          child: Text(
            AppInfo.developer.substring(0, 1),
            style: const TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.w800,
              color: Colors.white,
            ),
          ),
        ),
        const SizedBox(width: 18),
        Expanded(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
              Wrap(
                spacing: 10,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    AppInfo.developer,
                    style: TextStyle(
                      fontSize: 24,
                      height: 1.1,
                      letterSpacing: -0.3,
                      fontWeight: FontWeight.w800,
                      color: palette.sidebarTitle,
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.fromLTRB(9, 3, 9, 3),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.86),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: scheme.primary.withValues(alpha: 0.14),
                      ),
                    ),
                    child: Text(
                      '成绩管理员',
                      style: TextStyle(
                        fontSize: 11,
                        height: 1.2,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.2,
                        color: scheme.primary,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 0,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    AppInfo.college,
                    style: TextStyle(
                      fontSize: 13,
                      height: 1.2,
                      fontWeight: FontWeight.w600,
                      color: palette.navInactiveLabel,
                    ),
                  ),
                  Container(
                    width: 1,
                    height: 11,
                    margin: const EdgeInsets.symmetric(horizontal: 10),
                    color: palette.sidebarTitle.withValues(alpha: 0.16),
                  ),
                  Text(
                    AppInfo.className,
                    style: TextStyle(
                      fontSize: 13,
                      height: 1.2,
                      fontWeight: FontWeight.w600,
                      color: palette.navInactiveLabel,
                    ),
                  ),
                ],
              ),
              ],
            ),
          ),
        ),
      ],
    );

    final panel = Container(
      // 窄屏铺满整张卡，避免右侧留出一条空白
      width: compact ? double.infinity : 250,
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
      decoration: BoxDecoration(
        // 与首页「本次考试概览」面板同材质：半透明白 + 白描边
        color: palette.isDark
            ? Colors.white.withValues(alpha: 0.105)
            : Colors.white.withValues(alpha: 0.92),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: palette.isDark
              ? Colors.white.withValues(alpha: 0.16)
              : Colors.white,
        ),
        boxShadow: [
          BoxShadow(
            color: palette.heroPanelShadow.withValues(alpha: 0.20),
            blurRadius: 28,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                '登录账号',
                style: TextStyle(
                  fontSize: 10,
                  letterSpacing: 0.8,
                  fontWeight: FontWeight.w700,
                  color: palette.sidebarMuted,
                ),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.fromLTRB(7, 3, 8, 3),
                decoration: BoxDecoration(
                  color: (auth.isLoggedIn
                          ? const Color(0xFF22B07D)
                          : palette.sidebarMuted)
                      .withValues(alpha: 0.13),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 5,
                      height: 5,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: auth.isLoggedIn
                            ? const Color(0xFF1E9E70)
                            : palette.sidebarMuted,
                      ),
                    ),
                    const SizedBox(width: 5),
                    Text(
                      auth.isLoggedIn ? '已登录' : '未登录',
                      style: TextStyle(
                        fontSize: 9.5,
                        letterSpacing: 0.2,
                        fontWeight: FontWeight.w700,
                        color: auth.isLoggedIn
                            ? const Color(0xFF15805A)
                            : palette.sidebarMuted,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            AppInfo.studentNo,
            style: TextStyle(
              fontFamily: 'Manrope',
              fontSize: 19,
              height: 1.15,
              letterSpacing: -0.3,
              fontWeight: FontWeight.w800,
              color: palette.sidebarTitle,
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 34,
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: () => showLoginDialog(context),
              icon: Icon(
                auth.isLoggedIn ? Icons.logout_rounded : Icons.login_rounded,
                size: 15,
              ),
              label: Text(
                auth.isLoggedIn ? '退出登录' : '登录',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
              style: FilledButton.styleFrom(
                padding: EdgeInsets.zero,
                minimumSize: const Size(0, 36),
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                backgroundColor: scheme.primary.withValues(alpha: 0.10),
                foregroundColor: scheme.primary,
              ),
            ),
          ),
        ],
      ),
    );

    final content = compact
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              identity,
              const SizedBox(height: 18),
              panel,
            ],
          )
        : Row(
            children: [
              Expanded(child: identity),
              const SizedBox(width: 24),
              panel,
            ],
          );

    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: palette.heroGradient,
          stops: palette.isDark ? null : const [0, 0.42, 0.76, 1],
        ),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: palette.isDark
              ? Colors.white.withValues(alpha: 0.06)
              : Colors.white.withValues(alpha: 0.92),
        ),
        boxShadow: [
          BoxShadow(
            color: palette.heroShadow.withValues(
              alpha: palette.isDark ? 0.22 : 0.14,
            ),
            blurRadius: 28,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(22),
        child: Stack(
          children: [
            const Positioned.fill(child: HeroDecor()),
            // 在外层渐变上再叠一层品牌色薄雾，让资料卡底更有层次
            Positioned.fill(
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        scheme.primary.withValues(
                          alpha: palette.isDark ? 0.16 : 0.075,
                        ),
                        scheme.secondary.withValues(
                          alpha: palette.isDark ? 0.10 : 0.045,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(
                compact ? 20 : 28,
                compact ? 20 : 24,
                compact ? 20 : 24,
                compact ? 20 : 24,
              ),
              child: content,
            ),
          ],
        ),
      ),
    );
  }
}


Widget _privacyRow(
  ColorScheme scheme,
  IconData icon,
  String title,
  String body,
) => Padding(
  padding: const EdgeInsets.only(bottom: 10),
  child: Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      // 与上方小节标题共用 18 宽图标槽，保证图标中心列对齐
      SizedBox(
        width: 18,
        height: 18,
        child: Center(child: Icon(icon, size: 13, color: scheme.primary)),
      ),
      const SizedBox(width: 7),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              body,
              style: TextStyle(
                fontSize: 11,
                height: 1.5,
                color: scheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    ],
  ),
);

class _SettingTile extends StatelessWidget {
  const _SettingTile({
    required this.icon,
    required this.accent,
    required this.title,
    required this.value,
    required this.caption,
    this.unit = '',
    this.onTap,
  });

  final IconData icon;
  final Color accent;
  final String title;
  final String value;
  final String unit;
  final String caption;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final compact = MediaQuery.sizeOf(context).width < 620;

    return AppCard(
      padding: EdgeInsets.zero,
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          accent.withValues(alpha: 0.085),
          accent.withValues(alpha: 0.012),
        ],
      ),
      borderSide: BorderSide(color: accent.withValues(alpha: 0.15)),
      onTap: onTap,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          compact ? 12 : 16,
          compact ? 12 : 18,
          compact ? 12 : 16,
          compact ? 12 : 18,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Container(
                  width: compact ? 28 : 34,
                  height: compact ? 28 : 34,
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.13),
                    borderRadius: BorderRadius.circular(compact ? 8 : 10),
                    border: Border.all(
                      color: accent.withValues(alpha: 0.10),
                    ),
                  ),
                  child: Icon(icon, size: compact ? 15 : 18, color: accent),
                ),
                SizedBox(width: compact ? 7 : 10),
                Expanded(
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: compact ? 11.5 : 12.5,
                      fontWeight: FontWeight.w700,
                      color: palette.sidebarTitle,
                    ),
                  ),
                ),
                Icon(
                  Icons.chevron_right_rounded,
                  size: 17,
                  color: accent.withValues(alpha: 0.65),
                ),
              ],
            ),
            SizedBox(height: compact ? 9 : 16),
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Flexible(
                  child: Text(
                    value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: 'Manrope',
                      fontSize: compact ? 20 : 26,
                      height: 1.05,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.6,
                      color: accent,
                    ),
                  ),
                ),
                if (unit.isNotEmpty) ...[
                  const SizedBox(width: 3),
                  Text(
                    unit,
                    style: TextStyle(
                      fontSize: compact ? 10 : 11.5,
                      fontWeight: FontWeight.w600,
                      color: accent.withValues(alpha: 0.85),
                    ),
                  ),
                ],
              ],
            ),
            SizedBox(height: compact ? 4 : 7),
            Text(
              caption,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 10.5,
                color: palette.sidebarMuted,
              ),
            ),
            SizedBox(height: compact ? 9 : 15),
            Container(
              height: 3,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(99),
                gradient: LinearGradient(
                  colors: [
                    accent.withValues(alpha: 0.85),
                    accent.withValues(alpha: 0.35),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

}
