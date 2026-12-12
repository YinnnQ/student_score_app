import 'package:flutter/services.dart';
import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

import '../models/analysis.dart';
import '../models/entities.dart';
import 'app_storage.dart';
import 'xlsx_writer.dart';

/// 备份文件的轻量元信息：备份中心列表与恢复前预览共用。
class BackupFileInfo {
  const BackupFileInfo({
    required this.path,
    required this.modified,
    required this.size,
    this.studentCount,
    this.courseCount,
    this.examCount,
    this.scoreCount,
    this.exportedAt,
    this.error,
  });

  final String path;
  final DateTime modified;
  final int size;
  final int? studentCount;
  final int? courseCount;
  final int? examCount;
  final int? scoreCount;
  final DateTime? exportedAt;
  final String? error;

  String get fileName => p.basename(path);
  bool get readable => error == null && studentCount != null;

  String get sizeLabel {
    if (size < 1024) return '$size B';
    if (size < 1024 * 1024) return '${(size / 1024).toStringAsFixed(1)} KB';
    return '${(size / 1024 / 1024).toStringAsFixed(1)} MB';
  }
}

/// 数据导出服务：CSV 成绩单、JSON 备份与恢复文件管理。
///
/// 导出目录按平台自适应：
/// - 桌面端：`文档\学生成绩管理系统`（Windows），便于课程验收时直接查看产物；
/// - 移动端：应用私有目录 `<数据库目录>/files/export`，
///   无需申请存储权限，也与系统相册/文档中的用户文件互不干扰。
///
/// 目录不可写时自动退回可执行文件同级目录（桌面）或系统临时目录（移动端）。
class ExportService {
  ExportService._();

  static String? _overrideDirectory;
  static Directory? _cachedDirectory;

  /// 移动端导出的子目录名。
  static const String mobileSubdirectoryName = 'export';

  /// 测试用：指定导出目录（传 null 恢复平台默认策略）。
  static void overrideDirectory(String? path) {
    _overrideDirectory = path;
    _cachedDirectory = null;
  }

  /// 同步获取导出目录（用于界面展示；真正写入前请调用 [ensureDirectory]）。
  static Directory outputDirectory() {
    final override = _overrideDirectory;
    if (override != null) return Directory(override);
    final cached = _cachedDirectory;
    if (cached != null) return cached;
    if (AppStorage.isMobile) {
      // 移动端目录需异步创建，这里先给出预期路径供界面展示
      return Directory(AppStorage.mobilePreview(mobileSubdirectoryName));
    }
    return _desktopDefault();
  }

  /// 可执行文件所在目录（便携演示包的根）。
  static Directory get executableDirectory =>
      File(Platform.resolvedExecutable).parent;

  /// 便携模式判定：exe 同级存在「输入示例」或「输出」目录，
  /// 就认为这份程序是从演示包启动的，读写都落在包内（相对路径）。
  static bool get portableMode {
    if (!Platform.isWindows) return false;
    final base = executableDirectory;
    return Directory(p.join(base.path, '输入示例')).existsSync() ||
        Directory(p.join(base.path, '输出')).existsSync();
  }

  /// 输入示例目录（便携包内 `输入示例`；不存在时退回导出目录）。
  static Directory inputDirectory() {
    final candidate = Directory(p.join(executableDirectory.path, '输入示例'));
    if (candidate.existsSync()) return candidate;
    return outputDirectory();
  }

  /// 内置示例文件名（打包在 assets/samples 下）。
  static const List<String> sampleFileNames = <String>[
    'Excel批量导入示例.xlsx',
    '新增学生示例.csv',
  ];

  /// 确保示例导入文件存在：缺失时从内置资源释放到 [inputDirectory]。
  ///
  /// 这样即使交付目录被裁剪、或只拷走了 exe，演示时仍能拿到样例文件。
  static Future<Directory> ensureSampleFiles({bool overwrite = false}) async {
    final dir = inputDirectory();
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    for (final name in sampleFileNames) {
      final target = File(p.join(dir.path, name));
      if (!overwrite && await target.exists() && await target.length() > 0) {
        continue;
      }
      try {
        final data = await rootBundle.load('assets/samples/$name');
        await target.writeAsBytes(
          data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
          flush: true,
        );
      } catch (_) {
        // 资源缺失时静默跳过，不影响其它流程
      }
    }
    return dir;
  }

  /// 桌面端默认导出目录：
  /// 便携包（exe 同级有 `输入示例` / `输出`）→ exe 同级 `输出`；
  /// 否则退回「文档\学生成绩管理系统」，保持旧行为。
  static Directory _desktopDefault() {
    if (Platform.isWindows) {
      if (portableMode) {
        return Directory(p.join(executableDirectory.path, '输出'));
      }
      final profile = Platform.environment['USERPROFILE'];
      if (profile != null && profile.isNotEmpty) {
        return Directory(p.join(profile, 'Documents', '学生成绩管理系统'));
      }
    }
    return Directory(p.join(Directory.current.path, 'export'));
  }

  /// 确保导出目录存在且可写，返回最终使用的目录。
  static Future<Directory> ensureDirectory() async {
    final override = _overrideDirectory;
    final Directory primary;
    if (override != null) {
      primary = Directory(override);
    } else if (AppStorage.isMobile) {
      primary = await AppStorage.mobileSubdirectory(mobileSubdirectoryName);
    } else {
      primary = _desktopDefault();
    }
    try {
      if (!await primary.exists()) {
        await primary.create(recursive: true);
      }
      final probe = File(p.join(primary.path, '.write_probe'));
      await probe.writeAsString('ok', flush: true);
      await probe.delete();
      _cachedDirectory = primary;
      return primary;
    } catch (_) {
      // 目录不可写时的兜底：桌面退回可执行文件同级 export 目录，
      // 移动端退回系统临时目录。
      final Directory fallback;
      if (AppStorage.isMobile) {
        fallback = Directory(
          p.join(Directory.systemTemp.path, 'StudentScoreApp', 'export'),
        );
      } else {
        fallback = Directory(
          p.join(File(Platform.resolvedExecutable).parent.path, 'export'),
        );
      }
      if (!await fallback.exists()) {
        await fallback.create(recursive: true);
      }
      _cachedDirectory = fallback;
      return fallback;
    }
  }

  static String _timestamp() {
    final now = DateTime.now();
    String two(int v) => v.toString().padLeft(2, '0');
    final milliseconds = now.millisecond.toString().padLeft(3, '0');
    return '${now.year}${two(now.month)}${two(now.day)}_${two(now.hour)}${two(now.minute)}${two(now.second)}_$milliseconds';
  }

  /// 去掉文件名中的非法字符，避免班级名里的空格 / 斜杠破坏路径。
  static String _filePart(String value) {
    return value
        .trim()
        .replaceAll(RegExp(r'[\\/:*?"<>|\s]+'), '_')
        .replaceAll(RegExp('_+'), '_')
        .replaceAll(RegExp(r'^_|_$'), '');
  }

  /// 生成 CSV 文本（含 BOM，Excel 直接打开不乱码）。
  static String buildCsv({
    required List<StudentAnalysis> analyses,
    required List<Course> courses,
    required List<Exam> exams,
    Exam? currentExam,
  }) {
    final buffer = StringBuffer('\uFEFF');
    final header = <String>[
      '排名',
      '学号',
      '姓名',
      '年龄',
      '班级',
      ...courses.map((c) => '${c.name}(学分${c.credit.toStringAsFixed(1)})'),
      '平均分',
      '学分加权平均分',
      '等级',
      '是否及格',
      '不及格门数',
      '预警等级',
      '趋势',
      '预测下次均分',
    ];
    buffer.writeln(header.map(_csvText).join(','));
    for (final item in analyses) {
      final row = <String>[
        '${item.rank}',
        _csvText(item.student.studentNo),
        _csvText(item.student.name),
        '${item.student.age}',
        _csvText(item.student.className),
        // 未录成绩保持空白；0 分必须来自一条真实存在的成绩记录。
        ...courses.map((c) {
          final score = item.currentScores[c.id];
          return score == null ? '' : score.toStringAsFixed(1);
        }),
        item.average.toStringAsFixed(2),
        item.weightedAverage.toStringAsFixed(2),
        _csvText(item.grade),
        item.passed ? '是' : '否',
        '${item.failCount}',
        _csvText(_riskLabel(item.risk.level)),
        _csvText(item.trend.label),
        item.trend.predicted.toStringAsFixed(2),
      ];
      buffer.writeln(row.map(_escapeCsv).join(','));
    }
    buffer.writeln();
    final now = DateTime.now();
    String two(int v) => v.toString().padLeft(2, '0');
    // 用中文写法并保留分钟，Excel 不会把该单元格识别成日期时间（避免列宽不足显示 ####）
    buffer.writeln('导出时间,${now.year}年${now.month}月${now.day}日 ${two(now.hour)}:${two(now.minute)}');
    final selectedExam =
        currentExam ??
        (exams.isEmpty
            ? null
            : ([...exams]..sort((a, b) => a.seq.compareTo(b.seq))).last);
    buffer.writeln(
      ['考试场次', _csvText(selectedExam?.name ?? '')].map(_escapeCsv).join(','),
    );
    buffer.writeln('统计口径,空白成绩表示未录入；平均分只统计已录入课程，学分加权平均按课程学分加权');
    return buffer.toString();
  }

  /// 与 [buildCsv] 完全同源的行数据，供 Excel 导出复用，保证两种格式内容一致。
  static ({List<List<String>> rows, List<double> widths}) buildTable({
    required List<StudentAnalysis> analyses,
    required List<Course> courses,
    required List<Exam> exams,
    Exam? currentExam,
  }) {
    final header = <String>[
      '排名',
      '学号',
      '姓名',
      '年龄',
      '班级',
      ...courses.map((c) => '${c.name}(学分${c.credit.toStringAsFixed(1)})'),
      '平均分',
      '学分加权平均分',
      '等级',
      '是否及格',
      '不及格门数',
      '预警等级',
      '趋势',
      '预测下次均分',
    ];
    final rows = <List<String>>[header];
    for (final item in analyses) {
      rows.add(<String>[
        '${item.rank}',
        item.student.studentNo,
        item.student.name,
        '${item.student.age}',
        item.student.className,
        ...courses.map((c) {
          final score = item.currentScores[c.id];
          return score == null ? '' : score.toStringAsFixed(1);
        }),
        item.average.toStringAsFixed(2),
        item.weightedAverage.toStringAsFixed(2),
        item.grade,
        item.passed ? '是' : '否',
        '${item.failCount}',
        _riskLabel(item.risk.level),
        item.trend.label,
        item.trend.predicted.toStringAsFixed(2),
      ]);
    }
    final now = DateTime.now();
    String two(int v) => v.toString().padLeft(2, '0');
    final selectedExam =
        currentExam ??
        (exams.isEmpty
            ? null
            : ([...exams]..sort((a, b) => a.seq.compareTo(b.seq))).last);
    rows.add(const <String>[]);
    rows.add(<String>[
      '导出时间',
      '${now.year}年${now.month}月${now.day}日 ${two(now.hour)}:${two(now.minute)}',
    ]);
    rows.add(<String>['考试场次', selectedExam?.name ?? '']);
    rows.add(<String>['统计口径', '空白成绩表示未录入；平均分只统计已录入课程，学分加权平均按课程学分加权']);

    final widths = <double>[
      6, // 排名
      18, // 学号（14 位数字，留足宽度）
      12, // 姓名
      7, // 年龄
      20, // 班级
      ...courses.map((c) => (c.name.length * 2 + 8).toDouble()),
      10, 12, 7, 8, 9, 10, 12, 12,
    ];
    return (rows: rows, widths: widths);
  }

  /// 导出成绩单 Excel（.xlsx），带列宽与冻结表头，打开即完整显示。
  static Future<String> exportXlsx({
    required List<StudentAnalysis> analyses,
    required List<Course> courses,
    required List<Exam> exams,
    Exam? currentExam,
    String? className,
  }) async {
    final dir = await ensureDirectory();
    final classPart = _filePart(className ?? '');
    final examPart = _filePart(currentExam?.name ?? '');
    final prefix = [
      if (classPart.isNotEmpty) classPart,
      if (examPart.isNotEmpty) examPart,
      '考试成绩单',
    ].join('_');
    final now = DateTime.now();
    String two(int v) => v.toString().padLeft(2, '0');
    final name =
        '${prefix}_${now.year}${two(now.month)}${two(now.day)}_'
        '${two(now.hour)}${two(now.minute)}${two(now.second)}.xlsx';
    final table = buildTable(
      analyses: analyses,
      courses: courses,
      exams: exams,
      currentExam: currentExam,
    );
    final bytes = XlsxWriter.build(
      rows: table.rows,
      columnWidths: table.widths,
      sheetName: '成绩单',
    );
    final file = File(p.join(dir.path, name));
    await file.writeAsBytes(bytes, flush: true);
    return file.path;
  }

  static String _riskLabel(int level) {
    switch (level) {
      case 2:
        return '高风险';
      case 1:
        return '中风险';
      default:
        return '低风险';
    }
  }

  /// 防止姓名、班级、课程名等文本被 Excel 当作公式执行。
  /// 数字列不调用此方法，因此负数预测值仍保持数字格式。
  static String _csvText(String value) {
    final needsProtection =
        value.startsWith('\t') ||
        value.startsWith('\r') ||
        RegExp(r'^\s*[=+\-@]').hasMatch(value);
    return needsProtection ? "'$value" : value;
  }

  static String _escapeCsv(String value) {
    if (value.contains(RegExp(r'[,"\r\n]'))) {
      return '"${value.replaceAll('"', '""')}"';
    }
    return value;
  }

  /// 导出成绩单 CSV，返回文件完整路径。
  static Future<String> exportCsv({
    required List<StudentAnalysis> analyses,
    required List<Course> courses,
    required List<Exam> exams,
    Exam? currentExam,
    String? className,
  }) async {
    final dir = await ensureDirectory();
    final classPart = _filePart(className ?? '');
    final examPart = _filePart(currentExam?.name ?? '');
    final prefix = [
      if (classPart.isNotEmpty) classPart,
      if (examPart.isNotEmpty) examPart,
    ].join('_');
    final name = prefix.isEmpty
        ? '成绩单_${_timestamp()}.csv'
        : '成绩单_${prefix}_${_timestamp()}.csv';
    final file = File(p.join(dir.path, name));
    await file.writeAsString(
      buildCsv(
        analyses: analyses,
        courses: courses,
        exams: exams,
        currentExam: currentExam,
      ),
      encoding: utf8,
      flush: true,
    );
    return file.path;
  }

  /// 保存 JSON 备份，返回文件完整路径。
  static Future<String> saveBackup(String content) async {
    final dir = await ensureDirectory();
    final timestamp = _timestamp();
    var file = File(p.join(dir.path, '备份_$timestamp.json'));
    // 即使系统时间回拨或快速连续操作，也绝不覆盖任何一份历史备份。
    var suffix = 1;
    while (await file.exists()) {
      file = File(p.join(dir.path, '备份_${timestamp}_$suffix.json'));
      suffix++;
    }
    await file.writeAsString(content, encoding: utf8, flush: true);
    return file.path;
  }

  /// 查找最近一次备份文件（不存在时返回 null）。
  static Future<File?> latestBackup() async {
    final dir = await ensureDirectory();
    if (!await dir.exists()) return null;
    final files = await dir
        .list()
        .where(
          (entity) =>
              entity is File && p.basename(entity.path).startsWith('备份_'),
        )
        .cast<File>()
        .toList();
    if (files.isEmpty) return null;
    files.sort((a, b) => b.path.compareTo(a.path));
    return files.first;
  }

  /// 列出导出目录中的备份文件及其元数据，供“备份中心”选择恢复。
  ///
  /// 只读取文件头部的 JSON 计数，不触碰数据库；单个损坏文件也会返回一条
  /// 带 [BackupFileInfo.error] 的记录，而不是让整个列表失败。
  static Future<List<BackupFileInfo>> listBackupFiles({int limit = 50}) async {
    final dirs = <Directory>{await ensureDirectory()};
    if (!AppStorage.isMobile) {
      // 便携包：先看 exe 同级「输入示例」，再兼容旧的 export 目录
      dirs.add(inputDirectory());
      dirs.add(
        Directory(
          p.join(File(Platform.resolvedExecutable).parent.path, 'export'),
        ),
      );
      dirs.add(Directory(p.join(Directory.current.path, 'export')));
    }
    final seen = <String>{};
    final files = <File>[];
    for (final dir in dirs) {
      if (!await dir.exists()) continue;
      await for (final entity in dir.list()) {
        if (entity is! File) continue;
        final name = p.basename(entity.path);
        if (!name.startsWith('备份_') ||
            !entity.path.toLowerCase().endsWith('.json')) {
          continue;
        }
        if (seen.add(entity.absolute.path)) files.add(entity);
      }
    }
    final infos = <BackupFileInfo>[];
    for (final file in files) {
      infos.add(await inspectBackup(file.path));
    }
    infos.sort((a, b) => b.modified.compareTo(a.modified));
    return infos.take(limit).toList();
  }

  /// 读取单个备份文件的元数据，不修改数据库。
  static Future<BackupFileInfo> inspectBackup(String path) async {
    final file = File(path);
    DateTime modified;
    int size;
    try {
      final stat = await file.stat();
      modified = stat.modified;
      size = stat.size;
    } catch (_) {
      modified = DateTime.fromMillisecondsSinceEpoch(0);
      size = 0;
    }
    try {
      final decoded = jsonDecode(await file.readAsString());
      if (decoded is! Map) {
        throw const FormatException('备份顶层不是 JSON 对象');
      }
      int? countOf(String key) {
        final value = decoded[key];
        return value is List ? value.length : null;
      }

      return BackupFileInfo(
        path: file.path,
        modified: modified,
        size: size,
        studentCount: countOf('students'),
        courseCount: countOf('courses'),
        examCount: countOf('exams'),
        scoreCount: countOf('scores'),
        exportedAt: DateTime.tryParse('${decoded['exportedAt'] ?? ''}'),
      );
    } catch (_) {
      return BackupFileInfo(
        path: file.path,
        modified: modified,
        size: size,
        error: '无法解析该备份文件',
      );
    }
  }

  /// 列出导出目录（含桌面端历史回退目录）中的 CSV 成绩单，按路径倒序。
  ///
  /// 移动端只扫描应用私有导出目录，避免访问其它目录触发权限问题。
  /// 可导入的成绩单：CSV 与 Excel（.xlsx）。
  /// 判断某个文件能否作为导入素材出现在对话框里。
  ///
  /// 规则：只接受 `.csv` / `.xlsx`；排除程序自己导出的 `备份_*.json`
  /// 与文件名含「成绩单」的成果文件（二者结构都不是「学号 + 各科成绩」）。
  static bool isImportableImportFile(String path) {
    final lower = path.toLowerCase();
    if (!lower.endsWith('.csv') && !lower.endsWith('.xlsx')) {
      return false;
    }
    final name = p.basename(path);
    // 程序自己导出的产物不作为「导入素材」：成绩单是排版后的表格，
    // 备份是 JSON 管线用的，二者都不是「学号/姓名/年龄/班级+课程成绩」结构。
    if (name.startsWith('备份_') || name.contains('成绩单')) {
      return false;
    }
    return true;
  }

  static Future<List<File>> listCsvFiles() async {
    // 顺序即优先级：先「输入示例」，再导出目录，最后兼容旧 export 目录。
    final dirs = <Directory>[];
    if (!AppStorage.isMobile) {
      dirs.add(inputDirectory());
    }
    dirs.add(await ensureDirectory());
    if (!AppStorage.isMobile) {
      dirs.add(
        Directory(
          p.join(File(Platform.resolvedExecutable).parent.path, 'export'),
        ),
      );
      dirs.add(Directory(p.join(Directory.current.path, 'export')));
    }
    final ordered = <File>[];
    final seen = <String>{};
    for (final dir in dirs) {
      try {
        if (!await dir.exists()) continue;
        final batch = <File>[];
        await for (final entity in dir.list()) {
          if (entity is File && isImportableImportFile(entity.path)) {
            batch.add(entity);
          }
        }
        batch.sort((a, b) => p.basename(a.path).compareTo(p.basename(b.path)));
        for (final file in batch) {
          if (seen.add(file.path)) ordered.add(file);
        }
      } catch (_) {
        // 目录不可读时忽略
      }
    }
    return ordered;
  }
}
