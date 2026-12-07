import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'core/app_info.dart';
import 'core/app_theme.dart';
import 'providers/auth_provider.dart';
import 'providers/settings_provider.dart';
import 'providers/student_provider.dart';
import 'ui/app_shell.dart';
import 'ui/pages/login_page.dart';

/// 应用根组件：注入全局状态、配置主题与首页。
///
/// 桌面端（Windows）与移动端（Android）共用同一套 MaterialApp，
/// 具体布局差异由 [AppShell] 根据窗口宽度切换。
class StudentScoreApp extends StatelessWidget {
  const StudentScoreApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => SettingsProvider()),
        ChangeNotifierProvider(create: (_) => AuthProvider()..restore()),
        ChangeNotifierProvider(create: (_) => StudentProvider()),
      ],
      child: Consumer<SettingsProvider>(
        builder: (context, settings, _) {
          return MaterialApp(
            title: AppInfo.appName,
            debugShowCheckedModeBanner: false,
            // 两套浅色系配色 × 明暗模式：配色由本机设置决定，
            // Windows 与 Android 共用同一份 MaterialApp 配置。
            theme: AppTheme.light(style: settings.themeStyle),
            darkTheme: AppTheme.dark(style: settings.themeStyle),
            themeMode: settings.themeMode,
            themeAnimationDuration: const Duration(milliseconds: 260),
            themeAnimationCurve: Curves.easeOutCubic,
            // 限制系统字体放大倍率：超过 1.3 倍时表格与卡片容易溢出，
            // 在移动端“超大字体”设置下仍能保证布局完整可用。
            builder: (context, child) {
              final media = MediaQuery.of(context);
              return MediaQuery(
                data: media.copyWith(
                  textScaler: media.textScaler.clamp(
                    minScaleFactor: 1.0,
                    maxScaleFactor: 1.3,
                  ),
                ),
                child: child ?? const SizedBox.shrink(),
              );
            },
            home: const _AuthGate(),
          );
        },
      ),
    );
  }
}


/// 登录门禁：未登录时显示登录页，登录后进入主界面。
///
/// 采集/截图模式下由 `CaptureApp` 直接注入已登录状态，不会停在登录页。
class _AuthGate extends StatelessWidget {
  const _AuthGate();

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    if (!auth.restored) {
      return const Scaffold(
        body: Center(
          child: SizedBox(
            width: 26,
            height: 26,
            child: CircularProgressIndicator(strokeWidth: 2.4),
          ),
        ),
      );
    }
    return auth.isLoggedIn ? const AppShell() : const LoginPage();
  }
}
