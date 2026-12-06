import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart' show getDatabasesPath;

import '../data/database_service.dart';

/// 跨平台可写目录解析。
///
/// 双端差异：
/// - 桌面端（Windows/Linux/macOS）：沿用改造前的目录策略，
///   Windows 使用“文档\学生成绩管理系统”，其它桌面系统使用当前工作目录，
///   行为与原有 Windows 版本完全一致；
/// - 移动端（Android/iOS）：没有用户可见的“文档”目录，也不申请存储权限，
///   统一使用应用私有目录（与数据库同级，即 `<数据库目录>/files`）。
///
/// 移动端目录通过 [DatabaseService.databasePath] 推导，避免额外引入
/// path_provider 等插件依赖；数据库尚未初始化时退回 sqflite 的
/// `getDatabasesPath()` 计算同一位置。
class AppStorage {
  AppStorage._();

  static Directory? _cachedMobileRoot;

  /// 当前是否为移动端。
  static bool get isMobile => DatabaseService.isMobilePlatform;

  /// 移动端应用私有根目录（首次调用时创建并缓存）。
  static Future<Directory> mobileRoot() async {
    final cached = _cachedMobileRoot;
    if (cached != null) return cached;
    Directory dir;
    final dbPath = DatabaseService.instance.databasePath;
    if (dbPath.isNotEmpty) {
      // 数据库位于 `<app>/databases/student_score.db`，同级建 files 目录
      dir = Directory(p.join(p.dirname(dbPath), 'files'));
    } else {
      final base = await getDatabasesPath();
      dir = Directory(p.normalize(p.join(base, '..', 'files')));
    }
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    _cachedMobileRoot = dir;
    return dir;
  }

  /// 移动端根目录下的子目录（如 export），不存在时自动创建。
  static Future<Directory> mobileSubdirectory(String name) async {
    final root = await mobileRoot();
    final dir = Directory(p.join(root.path, name));
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  /// 移动端路径的同步预览（仅用于界面展示，不创建目录）。
  ///
  /// 数据库尚未初始化时返回相对路径 `files/<name>`，界面会提示用户
  /// 首次写入后目录才会真正创建。
  static String mobilePreview(String name) {
    final dbPath = DatabaseService.instance.databasePath;
    if (dbPath.isNotEmpty) {
      return p.join(p.dirname(dbPath), 'files', name);
    }
    return p.join('files', name);
  }
}
