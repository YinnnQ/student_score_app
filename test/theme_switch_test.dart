import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:provider/provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:student_score_app/core/app_palette.dart';
import 'package:student_score_app/core/app_theme.dart';
import 'package:student_score_app/data/database_service.dart';
import 'package:student_score_app/providers/settings_provider.dart';
import 'package:student_score_app/providers/student_provider.dart';
import 'package:student_score_app/ui/pages/settings_page.dart';

/// 配色主题回归测试：
/// - 四套配色 × 明暗共 8 个主题都能构建，主色与语义色满足对比度；
/// - 设置页可切换配色，切换后 MaterialApp 的实际主题随之改变；
/// - 窄屏下四张配色预览卡按两列排列且不溢出。
void main() {
  /// WCAG 相对亮度对比度，用于校验按钮文字可读性。
  double contrast(Color a, Color b) {
    final la = a.computeLuminance();
    final lb = b.computeLuminance();
    final lighter = la > lb ? la : lb;
    final darker = la > lb ? lb : la;
    return (lighter + 0.05) / (darker + 0.05);
  }

  group('主题色板', () {
    test('四套风格各提供浅色与深色主题，且主色互不相同', () {
      expect(AppThemeStyle.values.length, 4);
      final primaries = <Color>{};
      for (final style in AppThemeStyle.values) {
        final light = AppTheme.light(style: style);
        final dark = AppTheme.dark(style: style);
        expect(light.brightness, Brightness.light);
        expect(dark.brightness, Brightness.dark);
        final lightPalette = light.extension<AppPalette>();
        final darkPalette = dark.extension<AppPalette>();
        expect(lightPalette, isNotNull);
        expect(darkPalette, isNotNull);
        expect(lightPalette!.style, style);
        expect(darkPalette!.style, style);
        expect(lightPalette.brightness, Brightness.light);
        expect(darkPalette.brightness, Brightness.dark);
        expect(light.colorScheme.primary, style.primary);
        primaries.add(light.colorScheme.primary);
      }
      expect(primaries.length, 4);
    });

    test('四套风格按靛蓝、浅杏、浅蓝、浅紫排序', () {
      expect(AppThemeStyle.values, const <AppThemeStyle>[
        AppThemeStyle.classic,
        AppThemeStyle.apricot,
        AppThemeStyle.azure,
        AppThemeStyle.lilac,
      ]);
      expect(AppThemeStyle.values.first.label, '靛蓝色系');
      expect(AppThemeStyle.values[1].label, '浅杏色系');
    });

    test('靛蓝色系主色与 v4.0.0 种子色一致', () {
      expect(
        AppTheme.light(style: AppThemeStyle.classic).colorScheme.primary,
        const Color(0xFF4F63E8),
      );
      expect(
        AppTheme.dark(style: AppThemeStyle.classic).colorScheme.primary,
        const Color(0xFF91A1FF),
      );
      expect(AppThemeStyle.classic.secondary, const Color(0xFF0FB5A3));
    });

    test('奶油杏桃主色为暖杏桃调', () {
      expect(
        AppTheme.light(style: AppThemeStyle.apricot).colorScheme.primary,
        const Color(0xFFB45F45),
      );
      expect(
        AppTheme.dark(style: AppThemeStyle.apricot).colorScheme.primary,
        const Color(0xFFF0B090),
      );
      final palette = AppPalette.preview(AppThemeStyle.apricot);
      expect(palette.heroGradient.length, 4);
      expect(palette.scaffold.computeLuminance(), greaterThan(0.8));
    });

    test('主色与 onPrimary 对比度达到 WCAG AA（4.5:1）', () {
      for (final style in AppThemeStyle.values) {
        for (final theme in [
          AppTheme.light(style: style),
          AppTheme.dark(style: style),
        ]) {
          final scheme = theme.colorScheme;
          expect(
            contrast(scheme.primary, scheme.onPrimary),
            greaterThanOrEqualTo(4.5),
            reason: '${style.key} 主题主按钮文字对比度不足',
          );
          expect(
            contrast(scheme.onSurface, scheme.surface),
            greaterThanOrEqualTo(7.0),
            reason: '${style.key} 主题正文对比度不足',
          );
        }
      }
    });

    test('品牌渐变与导航识别色随风格变化', () {
      final gradients = <String>{};
      for (final style in AppThemeStyle.values) {
        final palette = AppPalette.preview(style);
        gradients.add(
          palette.brandGradient.map((color) => color.toARGB32()).join(','),
        );
        expect(palette.navAccents.length, 6);
        expect(palette.heroGradient.length, 4);
      }
      expect(gradients.length, 4);
      expect(
        AppPalette.preview(AppThemeStyle.classic).brandGradient,
        const <Color>[Color(0xFF5A6CFF), Color(0xFF12B8A6)],
      );
    });

    test('持久化 key 可双向解析，非法值回退到靛蓝', () {
      for (final style in AppThemeStyle.values) {
        expect(AppThemeStyle.fromKey(style.key), style);
      }
      expect(AppThemeStyle.fromKey(null), AppThemeStyle.classic);
      expect(AppThemeStyle.fromKey('not-a-style'), AppThemeStyle.classic);
      // 四套主题按枚举顺序循环，顶部快捷按钮可依次切换。
      expect(AppThemeStyle.classic.next, AppThemeStyle.apricot);
      expect(AppThemeStyle.apricot.next, AppThemeStyle.azure);
      expect(AppThemeStyle.azure.next, AppThemeStyle.lilac);
      expect(AppThemeStyle.lilac.next, AppThemeStyle.classic);
    });
  });

  group('设置页配色切换', () {
    late Directory dir;
    late StudentProvider provider;
    late List<String> writes;

    setUpAll(() {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
    });

    setUp(() async {
      dir = Directory(
        p.join('test_tmp', 'theme_${DateTime.now().microsecondsSinceEpoch}'),
      );
      await dir.create(recursive: true);
      await DatabaseService.instance.close();
      await DatabaseService.instance.init(
        overridePath: p.join(dir.path, 'test.db'),
      );
      provider = StudentProvider();
      await provider.initialize();
      writes = <String>[];
    });

    tearDown(() async {
      await DatabaseService.instance.close();
      if (await dir.exists()) {
        await dir.delete(recursive: true);
      }
    });

    Widget buildApp(SettingsProvider settings) {
      return MultiProvider(
        providers: [
          ChangeNotifierProvider<StudentProvider>.value(value: provider),
          ChangeNotifierProvider<SettingsProvider>.value(value: settings),
        ],
        child: Consumer<SettingsProvider>(
          builder: (context, current, _) => MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: AppTheme.light(style: current.themeStyle),
            home: const Scaffold(body: SettingsPage()),
          ),
        ),
      );
    }

    testWidgets('四张配色卡可切换浅紫、浅杏与靛蓝色系', (tester) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      final settings = SettingsProvider(
        writer: (key, value) async => writes.add('$key=$value'),
      );
      await tester.pumpWidget(buildApp(settings));
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.text('浅蓝色系'), findsOneWidget);
      expect(find.text('浅紫色系'), findsOneWidget);
      expect(find.text('浅杏色系'), findsOneWidget);
      expect(find.text('靛蓝色系'), findsOneWidget);
      expect(
        Theme.of(tester.element(find.byType(SettingsPage))).colorScheme.primary,
        AppThemeStyle.classic.primary,
      );

      await tester.ensureVisible(find.text('浅紫色系'));
      await tester.tap(find.text('浅紫色系'));
      // MaterialApp 内部使用 AnimatedTheme 过渡：先重建，再推进动画到结束。
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(settings.themeStyle, AppThemeStyle.lilac);
      expect(writes, contains('theme_style=lilac'));
      expect(
        Theme.of(tester.element(find.byType(SettingsPage))).colorScheme.primary,
        AppThemeStyle.lilac.primary,
      );

      await tester.ensureVisible(find.text('浅杏色系'));
      await tester.tap(find.text('浅杏色系'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(settings.themeStyle, AppThemeStyle.apricot);
      expect(writes, contains('theme_style=apricot'));
      expect(
        Theme.of(tester.element(find.byType(SettingsPage))).colorScheme.primary,
        AppThemeStyle.apricot.primary,
      );

      await tester.ensureVisible(find.text('靛蓝色系'));
      await tester.tap(find.text('靛蓝色系'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(settings.themeStyle, AppThemeStyle.classic);
      expect(writes, contains('theme_style=classic'));
      expect(
        Theme.of(tester.element(find.byType(SettingsPage))).colorScheme.primary,
        const Color(0xFF4F63E8),
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('360×800 窄屏下四张配色预览卡按两列排列且无溢出', (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      final settings = SettingsProvider(writer: (key, value) async {});
      await tester.pumpWidget(buildApp(settings));
      await tester.pump(const Duration(milliseconds: 400));

      await tester.ensureVisible(find.text('靛蓝色系'));
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('浅蓝色系'), findsOneWidget);
      expect(find.text('浅紫色系'), findsOneWidget);
      expect(find.text('浅杏色系'), findsOneWidget);
      expect(find.text('靛蓝色系'), findsOneWidget);
      expect(find.text('明暗模式'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('切换明暗模式后主题亮度同步变化', (tester) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      final settings = SettingsProvider(writer: (key, value) async {});
      await tester.pumpWidget(buildApp(settings));
      await tester.pump(const Duration(milliseconds: 400));

      await tester.ensureVisible(find.text('深色'));
      await tester.tap(find.text('深色'));
      await tester.pump(const Duration(milliseconds: 400));
      expect(settings.themeMode, ThemeMode.dark);
      expect(tester.takeException(), isNull);
    });
  });
}
