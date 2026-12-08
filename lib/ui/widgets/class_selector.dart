import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/app_theme.dart';
import '../../providers/student_provider.dart';
import '../dialogs/class_manage_dialog.dart';
import '../dialogs/class_picker_sheet.dart';

/// 班级选择器：点击即可切换，菜单底部提供“管理班级”入口。
///
/// - 桌面侧边栏品牌卡内使用 [inline] = true 的两行式选择器；
/// - Android AppBar 使用 [compact] = true 的胶囊；
/// - 也保留默认的标准按钮样式，供其他页面复用。
class ClassSelector extends StatelessWidget {
  const ClassSelector({
    super.key,
    this.onDark = false,
    this.compact = false,
    this.inline = false,
  });

  final bool onDark;
  final bool compact;
  final bool inline;

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<StudentProvider>();
    final scheme = Theme.of(context).colorScheme;
    final palette = context.palette;
    final foreground = onDark
        ? Colors.white.withValues(alpha: 0.82)
        : scheme.onSurfaceVariant;
    final className = provider.selectedClassName;
    final count = provider.selectedClassStudentCount;
    final classes = provider.classes;

    final Widget content;
    if (inline) {
      content = SizedBox(
        width: double.infinity,
        child: Row(
          children: [
            Icon(
              Icons.groups_2_outlined,
              size: 15,
              color: scheme.primary.withValues(alpha: 0.9),
            ),
            const SizedBox(width: 7),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        '当前班级',
                        style: TextStyle(
                          fontSize: 9,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 0.3,
                          color: palette.sidebarMuted.withValues(alpha: 0.9),
                        ),
                      ),
                      const Spacer(),
                      Text(
                        '${classes.length} 个班',
                        style: TextStyle(
                          fontSize: 9,
                          color: palette.sidebarMuted.withValues(alpha: 0.8),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          className,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w800,
                            color: palette.sidebarTitle,
                          ),
                        ),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        '$count 人',
                        style: TextStyle(
                          fontSize: 9.5,
                          color: palette.sidebarMuted,
                        ),
                      ),
                      Icon(
                        Icons.expand_more_rounded,
                        size: 16,
                        color: palette.sidebarMuted,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    } else if (compact) {
      content = Container(
        constraints: const BoxConstraints(maxWidth: 138),
        padding: const EdgeInsets.fromLTRB(9, 6, 7, 6),
        decoration: BoxDecoration(
          color: onDark
              ? Colors.white.withValues(alpha: 0.10)
              : (Theme.of(context).cardTheme.color ??
                    scheme.surfaceContainerHighest),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: onDark
                ? Colors.white.withValues(alpha: 0.14)
                : scheme.outlineVariant.withValues(alpha: 0.7),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.groups_2_outlined, size: 14, color: foreground),
            const SizedBox(width: 5),
            Flexible(
              child: Text(
                className,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  color: foreground,
                ),
              ),
            ),
            const SizedBox(width: 2),
            Icon(Icons.expand_more_rounded, size: 15, color: foreground),
          ],
        ),
      );
    } else {
      content = Container(
        padding: const EdgeInsets.fromLTRB(11, 8, 9, 8),
        decoration: BoxDecoration(
          color: Theme.of(context).cardTheme.color ?? scheme.surface,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: scheme.outlineVariant.withValues(alpha: 0.7),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.groups_2_outlined, size: 16, color: scheme.primary),
            const SizedBox(width: 7),
            Text(
              className,
              style: const TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(width: 4),
            Text(
              '$count 人',
              style: TextStyle(fontSize: 10, color: scheme.onSurfaceVariant),
            ),
            const SizedBox(width: 2),
            Icon(
              Icons.expand_more_rounded,
              size: 17,
              color: scheme.onSurfaceVariant,
            ),
          ],
        ),
      );
    }

    if (inline) {
      return Tooltip(
        message: '切换班级（当前 $className，$count 人）',
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => showClassPickerSheet(context),
          child: content,
        ),
      );
    }

    return PopupMenuButton<String>(
      tooltip: '切换班级（当前 $className，$count 人）',
      position: PopupMenuPosition.under,
      onSelected: (value) {
        if (value == 'manage') {
          showClassManageDialog(context);
          return;
        }
        if (value.startsWith('class:')) {
          provider.selectClass(value.substring(6));
        }
      },
      itemBuilder: (context) => <PopupMenuEntry<String>>[
        PopupMenuItem<String>(
          enabled: false,
          height: 34,
          child: Text(
            '切换班级（${classes.length} 个）',
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              color: scheme.onSurfaceVariant,
            ),
          ),
        ),
        for (final item in classes)
          PopupMenuItem<String>(
            value: 'class:${item.name}',
            child: Row(
              children: [
                Icon(
                  item.name == className
                      ? Icons.radio_button_checked_rounded
                      : Icons.radio_button_unchecked_rounded,
                  size: 16,
                  color: item.name == className
                      ? scheme.primary
                      : scheme.onSurfaceVariant.withValues(alpha: 0.5),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    item.name,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: item.name == className
                          ? FontWeight.w700
                          : FontWeight.w500,
                    ),
                  ),
                ),
                Text(
                  '${provider.studentCountOfClass(item.name)} 人',
                  style: TextStyle(
                    fontSize: 10,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        const PopupMenuDivider(),
        const PopupMenuItem<String>(
          value: 'manage',
          child: Row(
            children: [
              Icon(Icons.settings_outlined, size: 16),
              SizedBox(width: 8),
              Text('管理班级…', style: TextStyle(fontSize: 12)),
            ],
          ),
        ),
      ],
      child: content,
    );
  }
}
