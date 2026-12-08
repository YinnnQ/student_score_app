import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../providers/student_provider.dart';

/// 打开“批量转班”对话框：默认勾选源班全部学生，也可只勾选部分。
Future<void> showBatchTransferDialog(
  BuildContext context, {
  required String sourceClassName,
}) {
  return showDialog<void>(
    context: context,
    builder: (_) => _BatchTransferDialog(sourceClassName: sourceClassName),
  );
}

class _BatchTransferDialog extends StatefulWidget {
  const _BatchTransferDialog({required this.sourceClassName});

  final String sourceClassName;

  @override
  State<_BatchTransferDialog> createState() => _BatchTransferDialogState();
}

class _BatchTransferDialogState extends State<_BatchTransferDialog> {
  final Set<int> _selected = <int>{};
  String? _target;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final provider = context.read<StudentProvider>();
    for (final student in provider.students.where(
      (item) => item.className == widget.sourceClassName,
    )) {
      if (student.id != null) _selected.add(student.id!);
    }
    final targets = provider.classes
        .where((item) => item.name != widget.sourceClassName)
        .toList(growable: false);
    if (targets.isNotEmpty) _target = targets.first.name;
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<StudentProvider>();
    final scheme = Theme.of(context).colorScheme;
    final source = widget.sourceClassName;
    final students = provider.students
        .where((item) => item.className == source)
        .toList(growable: false);
    final targets = provider.classes
        .where((item) => item.name != source)
        .toList(growable: false);
    final allSelected =
        students.isNotEmpty && _selected.length == students.length;
    final count = _selected.length;

    return AlertDialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 24),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
      ),
      titlePadding: const EdgeInsets.fromLTRB(22, 20, 22, 0),
      contentPadding: const EdgeInsets.fromLTRB(22, 14, 22, 10),
      title: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: scheme.primary.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(
              Icons.swap_horiz_rounded,
              size: 21,
              color: scheme.primary,
            ),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  '批量转班',
                  style: TextStyle(
              fontSize: 16.5,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.3,
            ),
                ),
                const SizedBox(height: 2),
                Text(
                  '$source · ${students.length} 名学生',
                  style: TextStyle(
                    fontSize: 10.5,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      content: SizedBox(
        width: 520,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            DropdownButtonFormField<String>(
              initialValue: _target,
              isExpanded: true,
              decoration: const InputDecoration(
                labelText: '转入班级',
                prefixIcon: Icon(Icons.groups_2_outlined, size: 18),
              ),
              items: [
                for (final item in targets)
                  DropdownMenuItem(
                    value: item.name,
                    child: Text(
                      '${item.name}（${provider.studentCountOfClass(item.name)} 人）',
                      style: const TextStyle(fontSize: 12),
                    ),
                  ),
              ],
              onChanged: _saving
                  ? null
                  : (value) => setState(() => _target = value),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: Text(
                    '勾选要转出的学生（默认全选）',
                    style: TextStyle(
                      fontSize: 10.5,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: _saving
                      ? null
                      : () {
                          setState(() {
                            if (allSelected) {
                              _selected.clear();
                            } else {
                              _selected
                                ..clear()
                                ..addAll(
                                  students
                                      .map((item) => item.id)
                                      .whereType<int>(),
                                );
                            }
                          });
                        },
                  child: Text(allSelected ? '取消全选' : '全选'),
                ),
              ],
            ),
            const SizedBox(height: 2),
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 310),
              child: students.isEmpty
                  ? Padding(
                      padding: const EdgeInsets.all(24),
                      child: Center(
                        child: Text(
                          '该班暂无学生',
                          style: TextStyle(
                            fontSize: 12,
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                    )
                  : ListView.builder(
                      shrinkWrap: true,
                      itemCount: students.length,
                      itemBuilder: (context, index) {
                        final student = students[index];
                        final id = student.id;
                        final checked = id != null && _selected.contains(id);
                        return CheckboxListTile(
                          value: checked,
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          controlAffinity: ListTileControlAffinity.leading,
                          onChanged: _saving || id == null
                              ? null
                              : (value) {
                                  setState(() {
                                    if (value == true) {
                                      _selected.add(id);
                                    } else {
                                      _selected.remove(id);
                                    }
                                  });
                                },
                          title: Text(
                            student.name,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          subtitle: Text(
                            student.studentNo,
                            style: TextStyle(
                              fontSize: 9.5,
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        );
                      },
                    ),
            ),
            const SizedBox(height: 4),
            Text(
              '只改所属班级，学生成绩与考试记录全部保留；源班转空后可直接删除。',
              style: TextStyle(
                fontSize: 9.5,
                height: 1.4,
                color: scheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
      actionsPadding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(),
          child: const Text('取消'),
        ),
        FilledButton.icon(
          onPressed: _saving || count == 0 || _target == null
              ? null
              : () => _submit(provider),
          icon: _saving
              ? const SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.swap_horiz_rounded, size: 17),
          label: Text(_saving ? '转班中…' : '转班（$count）'),
        ),
      ],
    );
  }

  Future<void> _submit(StudentProvider provider) async {
    final target = _target;
    if (target == null || _selected.isEmpty) return;
    setState(() => _saving = true);
    try {
      final moved = await provider.moveStudentsToClass(
        sourceClassName: widget.sourceClassName,
        studentIds: _selected.toList(growable: false),
        targetClassName: target,
      );
      if (!mounted) return;
      final messenger = ScaffoldMessenger.of(context);
      Navigator.of(context).pop();
      messenger.showSnackBar(
        SnackBar(
          content: Text('已将 $moved 名学生转到「$target」'),
          duration: const Duration(seconds: 2),
        ),
      );
    } on AppException catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.message),
          backgroundColor: Theme.of(context).colorScheme.error,
        ),
      );
    }
  }
}
