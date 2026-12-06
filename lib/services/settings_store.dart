import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

import 'app_storage.dart';

/// 轻量级本地配置存储。
///
/// 主题、及格线等少量配置以 JSON 文件形式保存，读写全部为异步，避免阻塞 UI：
/// - 桌面端：`%APPDATA%\StudentScoreApp\settings.json`（Windows），
///   其它桌面系统退回到当前工作目录；
/// - 移动端：应用私有目录 `<数据库目录>/files/settings.json`，
///   无需申请任何存储权限。
///
/// 配置文件损坏或不可写时均按“空配置 / 内存生效”处理，不影响应用启动。
class SettingsStore {
  SettingsStore._();

  static Map<String, Object?>? _cache;
  static Future<void>? _loading;

  /// 解析设置文件位置（异步：移动端需要先确定应用私有目录）。
  static Future<File> _file() async {
    if (AppStorage.isMobile) {
      final dir = await AppStorage.mobileRoot();
      return File(p.join(dir.path, 'settings.json'));
    }
    if (Platform.isWindows) {
      final base = Platform.environment['APPDATA'] ?? Directory.current.path;
      return File(p.join(base, 'StudentScoreApp', 'settings.json'));
    }
    return File(p.join(Directory.current.path, 'settings.json'));
  }

  static Future<Map<String, Object?>> _ensureLoaded() async {
    if (_cache != null) return _cache!;
    if (_loading != null) {
      await _loading;
      return _cache ?? <String, Object?>{};
    }
    _loading = () async {
      try {
        final file = await _file();
        if (await file.exists()) {
          final text = await file.readAsString();
          if (text.trim().isNotEmpty) {
            final decoded = jsonDecode(text);
            if (decoded is Map<String, dynamic>) {
              _cache = Map<String, Object?>.from(decoded);
              return;
            }
          }
        }
      } catch (_) {
        // 配置文件损坏时按空配置处理，不影响应用启动。
      }
      _cache = <String, Object?>{};
    }();
    await _loading;
    return _cache!;
  }

  static Future<T?> get<T>(String key) async {
    final data = await _ensureLoaded();
    final value = data[key];
    return value is T ? value : null;
  }

  static Future<void> set(String key, Object? value) async {
    final data = await _ensureLoaded();
    data[key] = value;
    try {
      final file = await _file();
      final dir = file.parent;
      if (!await dir.exists()) {
        await dir.create(recursive: true);
      }
      await file.writeAsString(
        const JsonEncoder.withIndent('  ').convert(data),
        encoding: utf8,
        flush: true,
      );
    } catch (_) {
      // 写入失败不影响内存中的设置生效。
    }
  }
}
