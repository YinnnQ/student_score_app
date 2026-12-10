import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/app_theme.dart';
import '../../providers/student_provider.dart';
import 'package:file_selector/file_selector.dart';

import '../../services/csv_import_service.dart';
import '../../services/xlsx_import_service.dart';
import '../../services/app_storage.dart';
import '../../services/export_service.dart';
import '../../services/file_exchange_service.dart';
import '../responsive.dart';
import '../widgets/common.dart';

/// 导入文件类型过滤：用于「Excel 导入 / CSV 导入 / 批量导入」三个入口。
enum ImportFileFilter { all, csv, xlsx }

/// 从 CSV / Excel 成绩单导入数据的对话框。
///
/// 流程：扫描导出目录中的 CSV → 选择文件 → 解析并逐行校验 →
/// 预览有效行、已存在学号与错误行 → 选择覆盖/跳过策略 → 事务写入。
///
/// 宽屏为居中对话框，窄屏（Android）自动切换为全屏对话框；
/// 预览表格在窄屏改为卡片列表，避免固定列宽横向溢出。
class CsvImportDialog extends StatefulWidget {
  const CsvImportDialog({super.key, this.filter = ImportFileFilter.all});

  /// 只显示某一类文件（Excel / CSV），[ImportFileFilter.all] 表示都显示。
  final ImportFileFilter filter;

  @override
  State<CsvImportDialog> createState() => _CsvImportDialogState();
}

class _CsvImportDialogState extends State<CsvImportDialog> {
  bool _accept(File file) {
    final lower = file.path.toLowerCase();
    switch (widget.filter) {
      case ImportFileFilter.csv:
        return lower.endsWith('.csv');
      case ImportFileFilter.xlsx:
        return lower.endsWith('.xlsx');
      case ImportFileFilter.all:
        return lower.endsWith('.csv') || lower.endsWith('.xlsx');
    }
  }

  List<File> _files = const [];
  File? _selected;
  CsvParseResult? _parsed;
  bool _loadingFiles = true;
  bool _importing = false;
  bool _overwrite = false;
  String? _error;
  int _existingCount = 0;

  @override
  void initState() {
    super.initState();
    _loadFiles();
  }

  Future<void> _loadFiles() async {
    setState(() {
      _loadingFiles = true;
      _error = null;
    });
    // 桌面端：如果示例文件缺失（例如只拷了 exe 或交付目录被裁剪），
    // 先把内置示例释放到输入目录，保证列表里一定有可导入的样例。
    if (Platform.isWindows) {
      await ExportService.ensureSampleFiles();
    }
    final files = (await ExportService.listCsvFiles())
        .where(_accept)
        .toList(growable: false);
    if (!mounted) return;
    setState(() {
      _files = files;
      _loadingFiles = false;
    });
    if (files.isNotEmpty) {
      await _select(files.first);
    }
  }

  Future<void> _select(File file) async {
    final provider = context.read<StudentProvider>();
    setState(() {
      _selected = file;
      _parsed = null;
      _error = null;
    });
    try {
      final content = await _readContent(file);
      final parsed = CsvImportService.parse(content, provider.courses);
      var existing = 0;
      // 与写库判重口径保持一致：按 students 表的学号判断，而不是当前考试有成绩的人。
      for (final row in parsed.rows) {
        if (provider.students.any((s) => s.studentNo == row.studentNo)) {
          existing++;
        }
      }
      if (!mounted) return;
      setState(() {
        _parsed = parsed;
        _existingCount = existing;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = '读取文件失败：$e');
    }
  }

  /// 用系统文件选择器挑 CSV / Excel；桌面端默认打开本系统的导出目录，
  /// 这样把演示成绩单放进去后一键即可选中。
  Future<void> _pickFromSystem() async {
    try {
      final typeGroup = XTypeGroup(
        label: switch (widget.filter) {
          ImportFileFilter.csv => '成绩单（CSV）',
          ImportFileFilter.xlsx => '成绩单（Excel）',
          ImportFileFilter.all => '成绩单（CSV / Excel）',
        },
        extensions: switch (widget.filter) {
          ImportFileFilter.csv => <String>['csv'],
          ImportFileFilter.xlsx => <String>['xlsx'],
          ImportFileFilter.all => <String>['csv', 'xlsx'],
        },
      );
      final groups = <XTypeGroup>[typeGroup];
      final picked = await openFile(
        acceptedTypeGroups: groups,
        initialDirectory: ExportService.inputDirectory().path,
        confirmButtonText: '选择',
      );
      if (picked == null || !mounted) return;
      final file = File(picked.path);
      setState(() {
        _files = <File>[file, ..._files.where((item) => item.path != file.path)];
        _error = null;
      });
      await _select(file);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = '选择文件失败：$e');
    }
  }

  /// 桌面端：直接用资源管理器打开导出目录，方便把演示文件拖进去。
  Future<void> _openExportFolder() async {
    try {
      // 便携包优先打开「输入示例」，没有则打开输出目录；
      // 打开前先把内置示例释放进去，避免出现「文件夹是空的」。
      final dir = await ExportService.ensureSampleFiles();
      await dir.create(recursive: true);
      final refreshed = await ExportService.listCsvFiles();
      if (mounted) {
        setState(() => _files = refreshed);
      }
      if (Platform.isWindows) {
        await Process.run('explorer.exe', <String>[dir.path]);
      } else if (Platform.isMacOS) {
        await Process.run('open', <String>[dir.path]);
      } else if (Platform.isLinux) {
        await Process.run('xdg-open', <String>[dir.path]);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = '打开文件夹失败：$e');
    }
  }

  /// 从系统文件选择器导入设备上的 CSV（Android 走 SAF，无需存储权限）。
  Future<void> _pickExternalFile() async {
    try {
      final file = await FileExchangeService.pickCsv();
      if (file == null || !mounted) return;
      setState(() {
        _files = <File>[
          file,
          ..._files.where((item) => item.path != file.path),
        ];
        _error = null;
      });
      await _select(file);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = '选择文件失败：$e');
    }
  }

  /// 统一读取：Excel（.xlsx）先转成等价 CSV，其它按文本读取。
  Future<String> _readContent(File file) {
    return file.path.toLowerCase().endsWith('.xlsx')
        ? XlsxImportService.toCsvText(file)
        : file.readAsString();
  }

  Future<void> _import() async {
    final parsed = _parsed;
    final file = _selected;
    if (parsed == null || parsed.rows.isEmpty || file == null) return;
    final provider = context.read<StudentProvider>();
    setState(() => _importing = true);
    try {
      final content = await _readContent(file);
      final result = await provider.importCsv(
        content: content,
        overwrite: _overwrite,
      );
      if (!mounted) return;
      Navigator.of(context).pop(result);
    } on AppException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _importing = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = '导入失败：$e';
        _importing = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final size = MediaQuery.sizeOf(context);
    final width = (size.width * 0.74).clamp(640.0, 820.0);
    // 高度跟着预览行数长：行少时不留大片空白，行多时到上限再滚动
    final rowCount = _parsed?.rows.length ?? 0;
    final height = math
        .min(size.height * 0.92, 600.0 + rowCount * 40)
        .clamp(560.0, 800.0)
        .toDouble();
    return AppDialogFrame(
      // 导入过程中禁止返回键关闭，避免事务执行到一半被中断
      canPop: !_importing,
      wideWidth: width,
      wideHeight: height,
      header: _header(scheme),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _filePicker(scheme),
          const SizedBox(height: 14),
          if (_loadingFiles)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 30),
              child: Center(child: CircularProgressIndicator(strokeWidth: 3)),
            )
          else if (_files.isEmpty)
            EmptyState(
              icon: Icons.file_open_outlined,
              title: switch (widget.filter) {
                ImportFileFilter.csv => '还没有可导入的 CSV 成绩单',
                ImportFileFilter.xlsx => '还没有可导入的 Excel 成绩单',
                ImportFileFilter.all => '还没有可导入的成绩单',
              },
              message: switch (widget.filter) {
                ImportFileFilter.csv =>
                  '导出目录里还没有 .csv 成绩单，可点「选择文件…」从别处挑选。',
                ImportFileFilter.xlsx =>
                  '导出目录里还没有 .xlsx 成绩单，可点「选择文件…」从别处挑选。',
                ImportFileFilter.all =>
                  '导出目录里还没有成绩单，可点「选择文件…」挑选，或先用「导出成绩单」生成一份。',
              },
              action: Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.center,
                children: [
                  if (FileExchangeService.canPick)
                    FilledButton.tonalIcon(
                      onPressed: _importing ? null : _pickExternalFile,
                      icon: const Icon(Icons.folder_open_rounded, size: 16),
                      label: const Text('从设备选择'),
                    ),
                  TextButton.icon(
                    onPressed: _loadFiles,
                    icon: const Icon(Icons.refresh_rounded, size: 16),
                    label: const Text('刷新'),
                  ),
                ],
              ),
              compact: true,
            )
          else if (_error != null)
            ErrorView(message: _error!, onRetry: _loadFiles)
          else if (_parsed != null)
            _preview(scheme, _parsed!),
        ],
      ),
      footer: _footer(scheme),
    );
  }

  Widget _header(ColorScheme scheme) {
    final compact = context.isCompactLayout;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        compact ? 14 : 24,
        compact ? 14 : 20,
        compact ? 6 : 16,
        compact ? 12 : 16,
      ),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  scheme.primary,
                  scheme.primary.withValues(alpha: 0.65),
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(
              Icons.upload_file_rounded,
              color: Colors.white,
              size: 21,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  switch (widget.filter) {
                    ImportFileFilter.csv => '从 CSV 导入成绩',
                    ImportFileFilter.xlsx => '从 Excel 导入成绩',
                    ImportFileFilter.all => '批量导入成绩',
                  },
                  style: const TextStyle(
                    fontSize: 16.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.3,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  switch (widget.filter) {
                    ImportFileFilter.csv =>
                      '只读取 .csv 文件；逐行校验后写入当前考试，已存在的学号可覆盖或跳过',
                    ImportFileFilter.xlsx =>
                      '只读取 .xlsx 文件；自动跳过标题行，逐行校验后写入当前考试',
                    ImportFileFilter.all =>
                      '支持 .csv 与 .xlsx；逐行校验后写入当前考试，已存在的学号可覆盖或跳过',
                  },
                  style: TextStyle(
                    fontSize: 12,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            onPressed: _importing ? null : () => Navigator.of(context).pop(),
            icon: const Icon(Icons.close_rounded, size: 20),
            tooltip: '关闭',
          ),
        ],
      ),
    );
  }

  Widget _filePicker(ColorScheme scheme) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(Icons.folder_open_rounded, size: 16, color: scheme.primary),
            const SizedBox(width: 6),
            Text(
              switch (widget.filter) {
                ImportFileFilter.csv => '选择 CSV 文件',
                ImportFileFilter.xlsx => '选择 Excel 文件',
                ImportFileFilter.all => '选择文件',
              },
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
            ),
            const Spacer(),
            IconButton(
              onPressed: _loadingFiles ? null : _loadFiles,
              tooltip: '刷新导出目录',
              visualDensity: VisualDensity.compact,
              icon: const Icon(Icons.refresh_rounded, size: 18),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _loadingFiles || _importing ? null : _pickFromSystem,
                icon: const Icon(Icons.folder_open_rounded, size: 17),
                label: const Text('选择文件…'),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, AppBreakpoints.minTapTarget),
                  textStyle: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ),
            if (!AppStorage.isMobile) ...[
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _loadingFiles || _importing
                      ? null
                      : _openExportFolder,
                  icon: const Icon(Icons.folder_special_outlined, size: 17),
                  label: const Text('打开示例文件夹'),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, AppBreakpoints.minTapTarget),
                    textStyle: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 8),
        Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: scheme.outlineVariant.withValues(alpha: 0.7),
            ),
          ),
          child: Column(
            children: [
              for (final file in _files.take(4))
                InkWell(
                  onTap: _importing ? null : () => _select(file),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: _selected?.path == file.path
                          ? scheme.primary.withValues(alpha: 0.07)
                          : Colors.transparent,
                      border: Border(
                        bottom: BorderSide(
                          color: scheme.outlineVariant.withValues(alpha: 0.35),
                        ),
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          _selected?.path == file.path
                              ? Icons.radio_button_checked_rounded
                              : Icons.radio_button_off_rounded,
                          size: 16,
                          color: _selected?.path == file.path
                              ? scheme.primary
                              : scheme.onSurfaceVariant,
                        ),
                        const SizedBox(width: 9),
                        Expanded(
                          child: Text(
                            file.uri.pathSegments.last,
                            style: const TextStyle(fontSize: 12.5),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Builder(
                          builder: (context) {
                            final isExcel = file.path
                                .toLowerCase()
                                .endsWith('.xlsx');
                            final accent = isExcel
                                ? context.palette.gold
                                : scheme.primary;
                            return Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: accent.withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(5),
                              ),
                              child: Text(
                                isExcel ? 'XLSX' : 'CSV',
                                style: TextStyle(
                                  fontSize: 9,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 0.3,
                                  color: accent,
                                ),
                              ),
                            );
                          },
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '${(file.lengthSync() / 1024).toStringAsFixed(1)} KB',
                          style: TextStyle(
                            fontSize: 11,
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
        if (_files.length > 4)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              '仅显示最近 4 个 CSV，其余文件请在导出目录中查看',
              style: TextStyle(fontSize: 10.5, color: scheme.onSurfaceVariant),
            ),
          ),
      ],
    );
  }

  Widget _preview(ColorScheme scheme, CsvParseResult parsed) {
    final existing = _existingCount;
    final compact = context.isCompactLayout;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 10,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            _stat(
              scheme,
              '有效行',
              '${parsed.rows.length}',
              context.palette.success,
            ),
            _stat(
              scheme,
              '错误行',
              '${parsed.errors.length}',
              context.palette.danger,
            ),
            _stat(scheme, '已存在学号', '$existing', context.palette.warning),
            if (!compact)
              Text(
                '表头列：学号 / 姓名 / 年龄 / 班级 + 课程成绩',
                style: TextStyle(
                  fontSize: 10.5,
                  color: scheme.onSurfaceVariant,
                ),
              ),
          ],
        ),
        const SizedBox(height: 12),
        LayoutBuilder(
          builder: (context, constraints) {
            // 窄屏：预览表格改为卡片行，只保留最关键的字段
            if (constraints.maxWidth < 560) {
              return Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: scheme.outlineVariant.withValues(alpha: 0.7),
                  ),
                ),
                child: Column(
                  children: [
                    for (final row in parsed.rows.take(6))
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 9,
                        ),
                        decoration: BoxDecoration(
                          border: Border(
                            bottom: BorderSide(
                              color: scheme.outlineVariant.withValues(
                                alpha: 0.35,
                              ),
                            ),
                          ),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    row.name,
                                    style: const TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    '${row.studentNo} · ${row.age} 岁 · ${row.className}',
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
                            const SizedBox(width: 8),
                            Text(
                              (row.scores.values.reduce((a, b) => a + b) /
                                      row.scores.length)
                                  .toStringAsFixed(2),
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Pill(label: '有效', color: context.palette.success),
                          ],
                        ),
                      ),
                    if (parsed.rows.length > 6)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: Text(
                          '…… 其余 ${parsed.rows.length - 6} 行将在导入时一并处理',
                          style: TextStyle(
                            fontSize: 10.5,
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                  ],
                ),
              );
            }
            return Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: scheme.outlineVariant.withValues(alpha: 0.7),
                ),
              ),
              child: Column(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: scheme.surfaceContainerHighest.withValues(
                        alpha: 0.4,
                      ),
                      borderRadius: const BorderRadius.vertical(
                        top: Radius.circular(12),
                      ),
                    ),
                    child: Row(
                      children: [
                        _cell('学号', flex: 3, bold: true),
                        _cell('姓名', flex: 2, bold: true),
                        _cell('年龄', width: 48, bold: true, center: true),
                        _cell('班级', flex: 3, bold: true, center: true),
                        _cell('平均分', width: 62, bold: true, center: true),
                        _cell('状态', width: 58, bold: true, center: true),
                      ],
                    ),
                  ),
                  for (final row in parsed.rows.take(6))
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      child: Row(
                        children: [
                          _cell(row.studentNo, flex: 3),
                          _cell(row.name, flex: 2),
                          _cell('${row.age}', width: 48, center: true),
                          _cell(row.className, flex: 3, center: true),
                          _cell(
                            (row.scores.values.reduce((a, b) => a + b) /
                                    row.scores.length)
                                .toStringAsFixed(2),
                            width: 62,
                            center: true,
                          ),
                          SizedBox(
                            width: 58,
                            child: Center(
                              child: Pill(
                                label: '有效',
                                color: context.palette.success,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  if (parsed.rows.length > 6)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Text(
                        '…… 其余 ${parsed.rows.length - 6} 行将在导入时一并处理',
                        style: TextStyle(
                          fontSize: 10.5,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                ],
              ),
            );
          },
        ),
        if (parsed.errors.isNotEmpty) ...[
          const SizedBox(height: 10),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: scheme.error.withValues(alpha: 0.06),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: scheme.error.withValues(alpha: 0.25)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.error_outline_rounded,
                      size: 15,
                      color: scheme.error,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      '有 ${parsed.errors.length} 行未通过校验（导入时自动跳过）',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: scheme.error,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                for (final e in parsed.errors.take(3))
                  Text(
                    '第 ${e.line} 行：${e.message}',
                    style: TextStyle(
                      fontSize: 10.8,
                      height: 1.5,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 10),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          dense: true,
          value: _overwrite,
          onChanged: _importing ? null : (v) => setState(() => _overwrite = v),
          title: const Text('覆盖已存在的学号', style: TextStyle(fontSize: 12.5)),
          subtitle: Text(
            _overwrite ? '将用文件中的姓名、年龄、班级与成绩覆盖原记录（仅当前考试）' : '已存在的学号将被跳过，只导入新学生',
            style: TextStyle(fontSize: 10.8, color: scheme.onSurfaceVariant),
          ),
          secondary: Icon(
            Icons.merge_type_rounded,
            size: 18,
            color: scheme.primary,
          ),
        ),
      ],
    );
  }

  Widget _stat(ColorScheme scheme, String label, String value, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.2)),
      ),
      // 必须 min：否则 Row 会撑满整行，三个统计变成三条通栏色带
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: TextStyle(fontSize: 10.5, color: scheme.onSurfaceVariant),
          ),
          const SizedBox(width: 6),
          Text(
            value,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  Widget _cell(
    String text, {
    int? flex,
    double? width,
    bool bold = false,
    bool center = false,
  }) {
    final child = Text(
      text,
      textAlign: center ? TextAlign.center : TextAlign.start,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        fontSize: 11.5,
        fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
        color: Theme.of(context).colorScheme.onSurface,
      ),
    );
    if (flex != null) return Expanded(flex: flex, child: child);
    return SizedBox(width: width, child: child);
  }

  Widget _footer(ColorScheme scheme) {
    final parsed = _parsed;
    final canImport = parsed != null && parsed.rows.isNotEmpty && !_importing;
    final compact = context.isCompactLayout;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        compact ? 14 : 24,
        10,
        compact ? 14 : 24,
        12,
      ),
      child: Row(
        children: [
          if (!compact) ...[
            Icon(
              Icons.shield_outlined,
              size: 15,
              color: scheme.onSurfaceVariant,
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                '导入在一个事务中完成，失败不会产生半条记录',
                style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ] else
            const Spacer(),
          TextButton(
            onPressed: _importing ? null : () => Navigator.of(context).pop(),
            child: const Text('取消'),
          ),
          const SizedBox(width: 8),
          FilledButton.icon(
            onPressed: canImport ? _import : null,
            icon: _importing
                ? const SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Icon(Icons.upload_rounded, size: 17),
            label: Text(_importing ? '导入中…' : '开始导入'),
          ),
        ],
      ),
    );
  }
}

/// 打开导入对话框，返回导入结果（取消时返回 null）。
Future<CsvImportResult?> showCsvImportDialog(
  BuildContext context, {
  ImportFileFilter filter = ImportFileFilter.all,
}) {
  return showDialog<CsvImportResult>(
    context: context,
    barrierDismissible: false,
    builder: (_) => CsvImportDialog(filter: filter),
  );
}
