import 'package:flutter/material.dart';

import 'data/database_service.dart';
import 'dev/capture_mode.dart';

/// 界面截图采集专用入口（仅用于课程设计报告素材）。
///
/// 该入口不会被生产 `flutter build` 使用，必须显式指定 target：
///   flutter run -d windows --release -t lib/capture_main.dart \
///       --dart-define=SHOT_DIR=D:/report_assets/shots
///
/// 注意：不要使用该入口构建交付包；生产入口是 `lib/main.dart`。
void main() {
  WidgetsFlutterBinding.ensureInitialized();
  DatabaseService.configurePlatformFactory();
  runApp(const CaptureApp());
}
