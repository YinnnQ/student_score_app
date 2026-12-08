import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/app_theme.dart';
import '../responsive.dart';
import '../../providers/student_provider.dart';
import 'class_manage_dialog.dart';

/// Android 班级切换底部弹层：全宽列表、人数、当前选中与管理入口。
Future<void> showClassPickerSheet(BuildContext context) {
  final hostContext = context;
  // 桌面：居中弹窗（与侧边栏班级卡点击一致）；移动端：底部弹层
  if (!context.isCompactLayout) {
    return showDialog<void>(
      context: context,
      builder: (_) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 430, maxHeight: 620),
          child: _ClassPickerSheet(hostContext: hostContext, asDialog: true),
        ),
      ),
    );
  }
  return showModalBottomSheet<void>(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _ClassPickerSheet(hostContext: hostContext),
  );
}

class _ClassPickerSheet extends StatelessWidget {
  const _ClassPickerSheet({
    required this.hostContext,
    this.asDialog = false,
  });

  final BuildContext hostContext;

  /// 桌面以居中弹窗展示时，四角全圆角且不显示拖拽把手。
  final bool asDialog;

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<StudentProvider>();
    final scheme = Theme.of(context).colorScheme;
    final palette = context.palette;
    final className = provider.selectedClassName;

    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: asDialog
            ? BorderRadius.circular(20)
            : const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      padding: EdgeInsets.fromLTRB(asDialog ? 22 : 18, asDialog ? 20 : 10, asDialog ? 22 : 18, 16),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (!asDialog) ...[
              Center(
                child: Container(
                  width: 38,
                  height: 4,
                  decoration: BoxDecoration(
                    color: scheme.onSurfaceVariant.withValues(alpha: 0.25),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 14),
            ],
            Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: scheme.primary.withValues(alpha: 0.10),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    Icons.groups_2_outlined,
                    size: 21,
                    color: scheme.primary,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        '切换班级',
                        style: TextStyle(
                          fontSize: 16.5,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.3,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '当前 $className · ${provider.classes.length} 个班级',
                        style: TextStyle(
                          fontSize: 11,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: '关闭',
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close_rounded, size: 20),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Divider(
              height: 1,
              color: scheme.outlineVariant.withValues(alpha: 0.7),
            ),
            const SizedBox(height: 14),
            Builder(
              builder: (context) {
                // 行高 54 + 间距 6：按对话框可用高度取整行，最后一行不会被切一半
                const rowH = 56.0;
                const gapY = 6.0;
                // 头部 + 提示行 + 管理班级 + 内边距 的固定高度
                const chromeH = 236.0;
                const dialogMaxH = 620.0;
                final maxH = asDialog
                    ? dialogMaxH - chromeH
                    : (MediaQuery.sizeOf(context).height * 0.48).clamp(
                        220.0,
                        460.0,
                      );
                final maxRows =
                    ((maxH + gapY) / (rowH + gapY)).floor().clamp(1, 12);
                final rows = provider.classes.length < maxRows
                    ? provider.classes.length
                    : maxRows;
                final listH = rows * (rowH + gapY) - gapY;
                final canScroll = provider.classes.length > rows;
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      height: listH,
                      child: ListView.separated(
                          padding: EdgeInsets.zero,
                          itemCount: provider.classes.length,
                          separatorBuilder: (_, _) => const SizedBox(height: gapY),
                          itemBuilder: (context, index) {
                            final item = provider.classes[index];
                            return SizedBox(
                              height: rowH,
                              child: _ClassOption(
                                name: item.name,
                                count: provider.studentCountOfClass(item.name),
                                selected: item.name == className,
                                onTap: () {
                                  Navigator.of(context).pop();
                                  provider.selectClass(item.name);
                                },
                              ),
                            );
                          },
                        ),
                    ),
                    if (canScroll) ...[
                      const SizedBox(height: 10),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.keyboard_double_arrow_down_rounded,
                            size: 13,
                            color: scheme.onSurfaceVariant,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            '共 ${provider.classes.length} 个班，向下滚动查看更多',
                            style: TextStyle(
                              fontSize: 10,
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                );
              },
            ),

            const SizedBox(height: 10),
            Divider(
              height: 1,
              color: scheme.outlineVariant.withValues(alpha: 0.6),
            ),
            const SizedBox(height: 4),
            Material(
              color: Colors.transparent,
              child: ListTile(
                contentPadding: const EdgeInsets.fromLTRB(4, 2, 4, 2),
                minVerticalPadding: 12,
                leading: Icon(
                  Icons.settings_outlined,
                  size: 20,
                  color: palette.sidebarMuted,
                ),
                title: const Text(
                  '管理班级',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                ),
                subtitle: Text(
                  '新增、重命名或删除空班级',
                  style: TextStyle(
                    fontSize: 10.5,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                trailing: Icon(
                  Icons.chevron_right_rounded,
                  size: 19,
                  color: scheme.onSurfaceVariant,
                ),
                onTap: () {
                  Navigator.of(context).pop();
                  showClassManageDialog(hostContext);
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ClassOption extends StatelessWidget {
  const _ClassOption({
    required this.name,
    required this.count,
    required this.selected,
    required this.onTap,
  });

  final String name;
  final int count;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: selected
          ? scheme.primary.withValues(alpha: 0.07)
          : scheme.surfaceContainerLow.withValues(alpha: 0.55),
      borderRadius: BorderRadius.circular(13),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(13),
        child: Container(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: selected
                  ? scheme.primary.withValues(alpha: 0.24)
                  : scheme.outlineVariant.withValues(alpha: 0.55),
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: selected
                      ? scheme.primary.withValues(alpha: 0.13)
                      : scheme.surfaceContainerHighest.withValues(alpha: 0.7),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Icon(
                  Icons.groups_2_outlined,
                  size: 17,
                  color: selected ? scheme.primary : scheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: selected ? scheme.primary : scheme.onSurface,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      count == 0 ? '暂无学生' : '$count 名学生',
                      style: TextStyle(
                        fontSize: 10,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              if (selected)
                Icon(
                  Icons.check_circle_rounded,
                  size: 20,
                  color: scheme.primary,
                )
              else
                Icon(
                  Icons.radio_button_unchecked_rounded,
                  size: 19,
                  color: scheme.onSurfaceVariant.withValues(alpha: 0.45),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
