import 'package:flutter/material.dart';

import 'app.dart';
import 'data/database_service.dart';

/// 生产程序入口。
///
/// 双端数据库工厂在 [DatabaseService.configurePlatformFactory] 中按平台选择：
/// - Windows / Linux / macOS：桌面端没有 sqflite 平台实现，
///   需要初始化 sqlite3 FFI（本机走 winsqlite3），因此仅在桌面分支调用
///   `sqfliteFfiInit()`；
/// - Android / iOS：使用 sqflite 插件调用系统自带 SQLite，
///   不能初始化 FFI，也不需要打包任何动态库。
///
/// 界面截图采集使用独立入口 `lib/capture_main.dart`，普通构建不会包含
/// 自动演示或自动退出的逻辑，避免把开发工具误打进交付程序。
void main() {
  WidgetsFlutterBinding.ensureInitialized();
  // 长截图/导出会产生较大的临时位图，限制 Flutter 图片缓存，
  // 避免长时间运行后缓存无限增长导致内存压力。
  PaintingBinding.instance.imageCache
    ..maximumSize = 80
    ..maximumSizeBytes = 64 << 20;
  DatabaseService.configurePlatformFactory();
  runApp(const StudentScoreApp());
}
