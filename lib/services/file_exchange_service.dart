import 'dart:io';

import 'package:flutter/services.dart';

/// 跨端文件交换：
/// - Android 通过项目内的 MethodChannel 调起系统分享与 SAF 文件选择；
/// - Windows 保持“导出目录扫描”的既有策略，不依赖第三方插件。
///
/// 不引入第三方文件插件的原因：本项目保持零插件架构，Android 端只需要
/// 一个 ACTION_SEND 和一个 ACTION_OPEN_DOCUMENT，用原生 Kotlin 实现即可，
/// 同时避免插件版本与 Gradle/AGP 的兼容问题。
class FileExchangeService {
  FileExchangeService._();

  static const MethodChannel _channel = MethodChannel(
    'com.yinjunqian.studentscore/file_exchange',
  );

  /// 当前平台是否支持系统分享面板。
  static bool get canShare => Platform.isAndroid || Platform.isIOS;

  /// 当前平台是否支持系统文件选择器。
  static bool get canPick => Platform.isAndroid || Platform.isIOS;

  /// 调起系统分享面板。
  ///
  /// 返回 false 表示当前平台没有分享入口（桌面端）。
  static Future<bool> shareFile(
    String path, {
    String? text,
    String? subject,
  }) async {
    if (!canShare) return false;
    final file = File(path);
    if (!await file.exists()) {
      throw FileSystemException('要分享的文件不存在', path);
    }
    await _channel.invokeMethod<void>('shareFile', <String, dynamic>{
      'path': path,
      'text': text ?? '学生成绩管理系统导出文件',
      'subject': subject,
    });
    return true;
  }

  /// 从设备选择 CSV 成绩单；用户取消时返回 null。
  static Future<File?> pickCsv() {
    return _pick(extensions: const <String>['csv'], dialogTitle: '选择 CSV 成绩单');
  }

  /// 从设备选择 JSON 备份；用户取消时返回 null。
  static Future<File?> pickJson() {
    return _pick(extensions: const <String>['json'], dialogTitle: '选择 JSON 备份');
  }

  static Future<File?> _pick({
    required List<String> extensions,
    required String dialogTitle,
  }) async {
    if (!canPick) return null;
    final path = await _channel.invokeMethod<String>(
      'pickFile',
      <String, dynamic>{'extensions': extensions, 'title': dialogTitle},
    );
    if (path == null || path.isEmpty) return null;
    return File(path);
  }
}
