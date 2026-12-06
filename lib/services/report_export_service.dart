import 'dart:io';
import 'dart:typed_data';

import 'package:path/path.dart' as p;

import 'app_storage.dart';
import 'export_service.dart';

/// 成绩单导出文件的命名与落盘。
///
/// 目录规则（与 CSV / 备份导出保持一致的可写策略）：
/// - 桌面端：`<文档>\学生成绩管理系统\exports`，不可写时由
///   [ExportService.ensureDirectory] 自动退回可执行文件同级目录；
/// - 移动端：应用私有目录 `<数据库目录>/files/exports`，无需存储权限。
class ReportExportService {
  ReportExportService._();

  /// 成绩单专属子目录名。
  static const String subdirectoryName = 'exports';

  /// 获取（并创建）成绩单导出目录。
  static Future<Directory> exportsDirectory() async {
    if (AppStorage.isMobile) {
      return AppStorage.mobileSubdirectory(subdirectoryName);
    }
    final base = await ExportService.ensureDirectory();
    final dir = Directory(p.join(base.path, subdirectoryName));
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  /// 去掉文件名中不允许的字符（学号 / 考试名来自用户输入）。
  static String sanitize(String value) {
    final cleaned = value
        .replaceAll(RegExp(r'[\\/:*?"<>|\s]+'), '_')
        .replaceAll(RegExp(r'_+'), '_');
    return cleaned.replaceAll(RegExp(r'^_|_$'), '');
  }

  /// 保存单名学生成绩单 PNG。
  static Future<String> savePng(
    Uint8List bytes, {
    required String studentNo,
    required String examName,
  }) {
    return _write(
      bytes,
      '成绩单_${sanitize(studentNo)}_${sanitize(examName)}.png',
    );
  }

  /// 保存单名学生成绩单 PDF。
  static Future<String> savePdf(
    Uint8List bytes, {
    required String studentNo,
    required String examName,
  }) {
    return _write(
      bytes,
      '成绩单_${sanitize(studentNo)}_${sanitize(examName)}.pdf',
    );
  }

  /// 保存全班成绩单 PDF（每名学生一页，按班级排名排序）。
  static Future<String> saveClassPdf(
    Uint8List bytes, {
    required String className,
    required String examName,
  }) {
    return _write(
      bytes,
      '成绩单_${sanitize(className)}_${sanitize(examName)}_全班.pdf',
    );
  }

  static Future<String> _write(Uint8List bytes, String fileName) async {
    final dir = await exportsDirectory();
    final file = File(p.join(dir.path, fileName));
    await file.writeAsBytes(bytes, flush: true);
    return file.path;
  }

  /// 在系统文件管理器中打开文件所在目录（仅 Windows 桌面）。
  ///
  /// 移动端没有“资源管理器”，调用方应根据平台隐藏该入口。
  static Future<bool> openInExplorer(String filePath) async {
    if (!Platform.isWindows) return false;
    try {
      final dir = p.dirname(filePath);
      await Process.run('explorer', <String>[dir]);
      return true;
    } catch (_) {
      return false;
    }
  }

  /// 打开导出目录本身（桌面端工具栏入口）。
  static Future<bool> openDirectory() async {
    if (!Platform.isWindows) return false;
    try {
      final dir = await exportsDirectory();
      await Process.run('explorer', <String>[dir.path]);
      return true;
    } catch (_) {
      return false;
    }
  }
}
