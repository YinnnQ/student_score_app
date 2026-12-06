import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:provider/provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:student_score_app/core/app_theme.dart';
import 'package:student_score_app/data/database_service.dart';
import 'package:student_score_app/providers/settings_provider.dart';
import 'package:student_score_app/providers/student_provider.dart';
import 'package:student_score_app/services/export_service.dart';
import 'package:student_score_app/services/jpeg_encoder.dart';
import 'package:student_score_app/services/pdf_writer.dart';
import 'package:student_score_app/services/report_export_service.dart';
import 'package:student_score_app/ui/pages/report_card_page.dart';

/// 成绩单（A4 预览 + PNG/PDF 导出）与自研 PDF / JPEG 编码器测试。
void main() {
  group('PdfWriter', () {
    Uint8List fakeJpeg(int seed) =>
        Uint8List.fromList(<int>[0xFF, 0xD8, 0xFF, seed, 0x00, 0xFF, 0xD9]);

    test('生成 %PDF-1.4 文件头、%%EOF 与 N 个 /Type /Page 对象', () {
      final writer = PdfWriter(title: '学生成绩单 · 期末考试');
      for (var i = 0; i < 3; i++) {
        writer.addJpegPage(fakeJpeg(i), width: 794, height: 1123);
      }
      expect(writer.pageCount, 3);
      final bytes = writer.build();
      final text = latin1.decode(bytes);
      expect(text.startsWith('%PDF-1.4'), isTrue);
      expect(text.contains('%%EOF'), isTrue);
      // 注意排除 /Type /Pages（页树）节点。
      expect(RegExp(r'/Type\s*/Page\b').allMatches(text).length, 3);
      expect(text.contains('/Count 3'), isTrue);
      expect(text.contains('/Filter /DCTDecode'), isTrue);
      expect(text.contains('/MediaBox [0 0 595.28 841.89]'), isTrue);
      // 交叉引用表中的 startxref 必须指向真实的 xref 关键字。
      final startxref = int.parse(
        RegExp(r'startxref\s+(\d+)').firstMatch(text)!.group(1)!,
      );
      expect(text.substring(startxref, startxref + 4), 'xref');
    });

    test('单页 PDF 的页数与长度声明一致', () {
      final writer = PdfWriter();
      final jpeg = fakeJpeg(7);
      writer.addJpegPage(jpeg, width: 100, height: 200);
      final text = latin1.decode(writer.build());
      expect(RegExp(r'/Type\s*/Page\b').allMatches(text).length, 1);
      expect(text.contains('/Length ${jpeg.length}'), isTrue);
    });

    test('空 PDF 拒绝生成', () {
      expect(() => PdfWriter().build(), throwsStateError);
    });
  });

  group('JpegEncoder', () {
    testWidgets('输出 JPEG 标记且可被 Flutter 解码回原始尺寸', (tester) async {
      const width = 64;
      const height = 48;
      final rgba = Uint8List(width * height * 4);
      for (var i = 0; i < width * height; i++) {
        rgba[i * 4] = 200;
        rgba[i * 4 + 1] = 40;
        rgba[i * 4 + 2] = 60;
        rgba[i * 4 + 3] = 255;
      }
      final jpeg = JpegEncoder.encodeRgba(rgba, width, height, quality: 90);
      expect(jpeg[0], 0xFF);
      expect(jpeg[1], 0xD8); // SOI
      expect(jpeg[jpeg.length - 2], 0xFF);
      expect(jpeg[jpeg.length - 1], 0xD9); // EOI
      expect(latin1.decode(jpeg.sublist(0, 20)).contains('JFIF'), isTrue);

      await tester.runAsync(() async {
        final codec = await ui.instantiateImageCodec(jpeg);
        final frame = await codec.getNextFrame();
        expect(frame.image.width, width);
        expect(frame.image.height, height);
        final pixels = await frame.image.toByteData(
          format: ui.ImageByteFormat.rawRgba,
        );
        expect(pixels, isNotNull);
        final bytes = pixels!.buffer.asUint8List();
        final center = (((height ~/ 2) * width) + width ~/ 2) * 4;
        // 有损压缩允许一定误差，颜色应显著偏红。
        expect(bytes[center], closeTo(200, 30));
        expect(bytes[center + 1], closeTo(40, 30));
        expect(bytes[center + 2], closeTo(60, 30));
        frame.image.dispose();
        codec.dispose();
      });
    });

    test('尺寸或数据非法时抛出 ArgumentError', () {
      expect(
        () => JpegEncoder.encodeRgba(Uint8List(4), 0, 1),
        throwsArgumentError,
      );
      expect(
        () => JpegEncoder.encodeRgba(Uint8List(4), 2, 2),
        throwsArgumentError,
      );
    });
  });

  group('成绩单导出文件', () {
    test('命名规则与 exports 子目录', () async {
      final dir = Directory(
        p.join('test_tmp', 'report_${DateTime.now().microsecondsSinceEpoch}'),
      );
      await dir.create(recursive: true);
      ExportService.overrideDirectory(dir.path);
      try {
        final pdfPath = await ReportExportService.savePdf(
          Uint8List.fromList(<int>[1, 2, 3]),
          studentNo: '20230309430301',
          examName: '期末考试',
        );
        expect(File(pdfPath).existsSync(), isTrue);
        expect(p.basename(pdfPath), '成绩单_20230309430301_期末考试.pdf');
        expect(p.basename(p.dirname(pdfPath)), 'exports');

        final pngPath = await ReportExportService.savePng(
          Uint8List.fromList(<int>[4, 5]),
          studentNo: '20230309430301',
          examName: '期末考试',
        );
        expect(p.basename(pngPath), '成绩单_20230309430301_期末考试.png');

        final classPath = await ReportExportService.saveClassPdf(
          Uint8List.fromList(<int>[6]),
          className: '23人工智能2班',
          examName: '期末考试',
        );
        expect(p.basename(classPath), '成绩单_23人工智能2班_期末考试_全班.pdf');
        expect(File(classPath).existsSync(), isTrue);
      } finally {
        ExportService.overrideDirectory(null);
        if (await dir.exists()) {
          await dir.delete(recursive: true);
        }
      }
    });

    test('文件名中的非法字符被替换', () {
      expect(ReportExportService.sanitize('期末/考试 2026'), '期末_考试_2026');
    });
  });

  group('成绩单组件', () {
    late Directory dir;
    late StudentProvider provider;

    setUpAll(() {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
    });

    setUp(() async {
      dir = Directory(
        p.join(
          'test_tmp',
          'report_card_${DateTime.now().microsecondsSinceEpoch}',
        ),
      );
      await dir.create(recursive: true);
      await DatabaseService.instance.close();
      await DatabaseService.instance.init(
        overridePath: p.join(dir.path, 'test.db'),
      );
      provider = StudentProvider();
      await provider.initialize();
    });

    tearDown(() async {
      await DatabaseService.instance.close();
      if (await dir.exists()) {
        await dir.delete(recursive: true);
      }
    });

    Widget wrap(Widget child) {
      return MultiProvider(
        providers: [
          ChangeNotifierProvider<StudentProvider>.value(value: provider),
          ChangeNotifierProvider<SettingsProvider>(
            create: (_) => SettingsProvider(),
          ),
        ],
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light(),
          home: Scaffold(body: child),
        ),
      );
    }

    test('ReportCardData 使用 Provider 已有分析数据', () {
      final analysis = provider.analyses.first;
      final data = ReportCardData.from(analysis: analysis, provider: provider);
      expect(data.rows, hasLength(provider.courses.length));
      expect(data.classSize, provider.analyses.length);
      expect(data.examName, provider.currentExam!.name);
      expect(data.studentNo, analysis.student.studentNo);
      expect(
        data.totalScore,
        closeTo(analysis.currentScores.values.reduce((a, b) => a + b), 0.001),
      );
      // 第 1 名的课程排名应为 1。
      final top = data.rows.first;
      expect(top.rank, greaterThanOrEqualTo(1));
      expect(data.rows.every((row) => row.rank >= 1), isTrue);
    });

    testWidgets('900×1200 下成绩单渲染全部区块', (tester) async {
      tester.view.physicalSize = const Size(900, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      final analysis = provider.analyses.first;
      await tester.pumpWidget(wrap(ReportCardPage(analysis: analysis)));
      await tester.pump(const Duration(milliseconds: 600));
      expect(tester.takeException(), isNull);

      // 表头与学期
      expect(find.text('广州理工学院'), findsOneWidget);
      expect(find.text('学生成绩单'), findsOneWidget);
      expect(find.textContaining('2026—2027 学年第一学期'), findsOneWidget);
      // 基本信息行
      for (final label in ['学号', '姓名', '班级', '考试']) {
        expect(find.text(label), findsOneWidget);
      }
      // 课程表列（“班级均分”同时是列头与对比区图例，故单独断言）
      for (final header in ['课程', '学分', '成绩', '课程排名']) {
        expect(find.text(header), findsOneWidget);
      }
      expect(find.text('班级均分'), findsNWidgets(2));
      // 汇总行（“等级”同时出现在列头与汇总，故用 findsWidgets）
      for (final label in ['总分', '平均分', '学分加权', '班级排名', '学业预警']) {
        expect(find.text(label), findsOneWidget);
      }
      expect(find.text('等级'), findsNWidgets(2));
      // 下半版：各科与班级均分对比 + 改进建议
      expect(find.text('各科成绩与班级均分对比'), findsOneWidget);
      expect(find.text('本人成绩'), findsOneWidget);
      expect(find.textContaining('改进建议'), findsOneWidget);
      // 教师评语留白区
      expect(find.text('教师评语'), findsOneWidget);
      // 签字栏与自动生成说明
      expect(find.text('班主任签字'), findsOneWidget);
      expect(find.text('日期'), findsOneWidget);
      expect(find.textContaining('系统自动生成'), findsOneWidget);
      // 导出入口
      expect(find.text('导出 PNG'), findsOneWidget);
      expect(find.text('导出 PDF'), findsOneWidget);
      expect(find.text('导出全班 PDF'), findsOneWidget);
    });

    testWidgets('360×800 窄屏下成绩单页面无溢出', (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        wrap(ReportCardPage(analysis: provider.analyses.first)),
      );
      await tester.pump(const Duration(milliseconds: 600));
      expect(tester.takeException(), isNull);
      expect(find.text('导出 PNG'), findsOneWidget);
      // 预览整体缩放，但 RepaintBoundary 内的卡片仍按 A4 固定尺寸布局，
      // 因此 toImage(pixelRatio) 导出始终是 A4 分辨率。
      expect(
        tester.getSize(find.byType(ReportCardView)),
        const Size(ReportCardView.width, ReportCardView.height),
      );
    });
  });
}
