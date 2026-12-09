import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/app_theme.dart';
import '../../models/entities.dart';
import '../../providers/student_provider.dart';
import '../responsive.dart';
import '../widgets/common.dart';
import 'batch_transfer_dialog.dart';
import 'confirm_dialog.dart';

/// 打开班级管理对话框（新增 / 重命名 / 删除 / 切换）。
Future<void> showClassManageDialog(BuildContext context) {
  return showDialog<void>(
    context: context,
    builder: (_) => const ClassManageDialog(),
  );
}

/// 班级管理：所有操作都立即写入数据库并刷新当前页面。
class ClassManageDialog extends StatelessWidget {
  const ClassManageDialog({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<StudentProvider>();
    final scheme = Theme.of(context).colorScheme;
    final compact = context.isCompactLayout;
    final classes = provider.classes;

    return AlertDialog(
      backgroundColor: scheme.surface,
      insetPadding: compact
          ? const EdgeInsets.symmetric(horizontal: 16, vertical: 22)
          : const EdgeInsets.all(24),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(
          color: scheme.outlineVariant.withValues(alpha: 0.85),
        ),
      ),
      contentPadding: EdgeInsets.fromLTRB(
        compact ? 18 : 26,
        0,
        compact ? 18 : 26,
        compact ? 20 : 28,
      ),
      titlePadding: EdgeInsets.fromLTRB(
        compact ? 18 : 26,
        compact ? 16 : 22,
        14,
        compact ? 12 : 18,
      ),
      title: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: scheme.primary.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              Icons.groups_2_rounded,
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
                  '班级管理',
                  style: TextStyle(
                    fontSize: 16.5,
                    letterSpacing: -0.3,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  '切换班级后，概览、学生、分析与成绩单都只看该班数据',
                  style: TextStyle(
                    fontSize: 10.5,
                    height: 1.4,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: '关闭',
            icon: const Icon(Icons.close_rounded, size: 19),
            onPressed: () => Navigator.of(context).pop(),
          ),
        ],
      ),
      content: SizedBox(
        width: 560,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              height: 1,
              color: scheme.outlineVariant.withValues(alpha: 0.7),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${classes.length} 个班级 · 当前 ${provider.selectedClassName}',
                    style: TextStyle(
                      fontSize: 11,
                      color: scheme.onSurfaceVariant,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton.icon(
                  onPressed: () => _add(context, provider),
                  icon: const Icon(Icons.add_rounded, size: 16),
                  label: const Text('新增班级'),
                  style: FilledButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (classes.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 24),
                child: Center(
                  child: Text(
                    '还没有班级，先新增一个班级再录入学生。',
                    style: TextStyle(
                      fontSize: 12,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ),
              )
            else
              // 列表高度按整行取整，避免出现半截卡片；可滚动时底部渐隐提示
              Builder(
                builder: (context) {
                  const rowHeight = 74.0;
                  const gap = 8.0;
                  final visibleRows = classes.length < 5 ? classes.length : 5;
                  final listHeight = visibleRows * (rowHeight + gap) - gap;
                  final canScroll = classes.length > visibleRows;
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SizedBox(
                        height: listHeight,
                        child: Stack(
                          children: [
                            ListView.builder(
                              padding: EdgeInsets.zero,
                              itemCount: classes.length,
                              itemBuilder: (context, index) {
                                final item = classes[index];
                                return Padding(
                                  padding: EdgeInsets.only(
                                    bottom: index == classes.length - 1 ? 0 : gap,
                                  ),
                                  child: SizedBox(
                                    height: rowHeight,
                                    child: _ClassRow(
                                      item: item,
                                      count: provider.studentCountOfClass(item.name),
                                      isCurrent:
                                          item.name == provider.selectedClassName,
                                      onSwitch: () async {
                                        final navigator = Navigator.of(context);
                                        await provider.selectClass(item.name);
                                        if (context.mounted) navigator.pop();
                                      },
                                      onRename: () =>
                                          _rename(context, provider, item),
                                      onTransfer: () => showBatchTransferDialog(
                                        context,
                                        sourceClassName: item.name,
                                      ),
                                      onDelete: () =>
                                          _delete(context, provider, item),
                                    ),
                                  ),
                                );
                              },
                            ),
                          ],
                        ),
                      ),
                      if (canScroll) ...[
                        const SizedBox(height: 12),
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
                              '共 ${classes.length} 个班，向下滚动查看更多',
                              style: TextStyle(
                                fontSize: 10,
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                      ],
                    ],
                  );
                },
              ),
          ],
        ),
      ),
      actionsPadding: EdgeInsets.fromLTRB(
        compact ? 12 : 22,
        8,
        compact ? 12 : 22,
        compact ? 12 : 18,
      ),
    );
  }

  Future<void> _add(BuildContext context, StudentProvider provider) async {
    final name = await _askName(context, title: '新增班级');
    if (name == null || name.trim().isEmpty) return;
    try {
      await provider.addClass(name);
      if (!context.mounted) return;
      _toast(context, '已新增班级「${provider.selectedClassName}」');
    } on AppException catch (e) {
      if (context.mounted) _toast(context, e.message, error: true);
    }
  }

  Future<void> _rename(
    BuildContext context,
    StudentProvider provider,
    SchoolClass item,
  ) async {
    final name = await _askName(context, title: '重命名班级', initial: item.name);
    if (name == null || name.trim().isEmpty || name.trim() == item.name) {
      return;
    }
    try {
      await provider.renameClass(item.name, name);
      if (!context.mounted) return;
      _toast(context, '已重命名为「${name.trim()}」');
    } on AppException catch (e) {
      if (context.mounted) _toast(context, e.message, error: true);
    }
  }

  Future<void> _delete(
    BuildContext context,
    StudentProvider provider,
    SchoolClass item,
  ) async {
    final count = provider.studentCountOfClass(item.name);
    if (count > 0) {
      _toast(context, '该班还有 $count 名学生，请先转出或删除学生', error: true);
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => ConfirmDialog(
        title: '删除班级',
        message: '确定删除空班级「${item.name}」吗？删除后不可恢复。',
        confirmText: '删除',
        danger: true,
        icon: Icons.delete_outline_rounded,
      ),
    );
    if (confirmed != true) return;
    try {
      await provider.deleteClass(item.name);
      if (!context.mounted) return;
      _toast(context, '已删除班级「${item.name}」');
    } on AppException catch (e) {
      if (context.mounted) _toast(context, e.message, error: true);
    }
  }

  Future<String?> _askName(
    BuildContext context, {
    required String title,
    String? initial,
  }) async {
    final controller = TextEditingController(text: initial ?? '');
    final result = await showDialog<String>(
      context: context,
      builder: (dialogContext) {
        void submit() {
          final value = controller.text.trim();
          if (value.isEmpty) return;
          Navigator.of(dialogContext).pop(value);
        }

        return AlertDialog(
          title: Text(title),
          content: SizedBox(
            width: 360,
            child: TextField(
              controller: controller,
              autofocus: true,
              maxLength: 32,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => submit(),
              decoration: const InputDecoration(
                labelText: '班级名称',
                hintText: '例如：23人工智能3班',
                counterText: '',
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('取消'),
            ),
            FilledButton(onPressed: submit, child: const Text('保存')),
          ],
        );
      },
    );
    controller.dispose();
    return result;
  }

  void _toast(BuildContext context, String message, {bool error = false}) {
    final scheme = Theme.of(context).colorScheme;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: error ? scheme.error : null,
        duration: const Duration(seconds: 2),
      ),
    );
  }
}

class _ClassRow extends StatelessWidget {
  const _ClassRow({
    required this.item,
    required this.count,
    required this.isCurrent,
    required this.onSwitch,
    required this.onRename,
    required this.onTransfer,
    required this.onDelete,
  });

  final SchoolClass item;
  final int count;
  final bool isCurrent;
  final VoidCallback onSwitch;
  final VoidCallback onRename;
  final VoidCallback onTransfer;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final palette = context.palette;
    return GestureDetector(
      onTap: isCurrent ? null : onSwitch,
      behavior: HitTestBehavior.opaque,
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 10, 6, 10),
        decoration: BoxDecoration(
          color: isCurrent
              ? scheme.primary.withValues(alpha: 0.06)
              : scheme.surfaceContainerLow.withValues(alpha: 0.55),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isCurrent
                ? scheme.primary.withValues(alpha: 0.20)
                : scheme.outlineVariant.withValues(alpha: 0.55),
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: isCurrent
                    ? scheme.primary.withValues(alpha: 0.12)
                    : scheme.surfaceContainerHighest.withValues(alpha: 0.7),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(
                Icons.groups_2_outlined,
                size: 18,
                color: isCurrent ? scheme.primary : scheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          item.name,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: isCurrent
                                ? scheme.primary
                                : scheme.onSurface,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (isCurrent) ...[
                        const SizedBox(width: 7),
                        Pill(label: '当前', color: scheme.primary, filled: true),
                      ],
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    count == 0 ? '暂无学生' : '$count 名学生',
                    style: TextStyle(
                      fontSize: 10.5,
                      color: count == 0
                          ? palette.warning
                          : scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            if (!isCurrent)
              IconButton(
                tooltip: '切换到该班',
                visualDensity: VisualDensity.compact,
                onPressed: onSwitch,
                icon: Icon(
                  Icons.swap_horiz_rounded,
                  size: 18,
                  color: scheme.primary,
                ),
              ),
            PopupMenuButton<String>(
              tooltip: '班级操作',
              icon: Icon(
                Icons.more_vert_rounded,
                size: 19,
                color: scheme.onSurfaceVariant,
              ),
              onSelected: (value) {
                if (value == 'switch') onSwitch();
                if (value == 'rename') onRename();
                if (value == 'transfer') onTransfer();
                if (value == 'delete') onDelete();
              },
              itemBuilder: (context) => [
                if (!isCurrent)
                  const PopupMenuItem(
                    value: 'switch',
                    child: ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(Icons.swap_horiz_rounded, size: 18),
                      title: Text('切换到该班', style: TextStyle(fontSize: 12)),
                    ),
                  ),
                const PopupMenuItem(
                  value: 'rename',
                  child: ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(Icons.edit_outlined, size: 18),
                    title: Text('重命名', style: TextStyle(fontSize: 12)),
                  ),
                ),
                PopupMenuItem(
                  value: 'transfer',
                  enabled: count > 0,
                  child: const ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(Icons.swap_horiz_rounded, size: 18),
                    title: Text('批量转班…', style: TextStyle(fontSize: 12)),
                  ),
                ),
                PopupMenuItem(
                  value: 'delete',
                  child: ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(
                      Icons.delete_outline_rounded,
                      size: 18,
                      color: scheme.error,
                    ),
                    title: Text(
                      '删除班级',
                      style: TextStyle(fontSize: 12, color: scheme.error),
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
}
