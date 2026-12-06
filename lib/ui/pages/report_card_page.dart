import 'dart:io';
import 'dart:isolate';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:provider/provider.dart';

import '../../core/app_info.dart';
import '../../core/app_theme.dart';
import '../../models/analysis.dart';
import '../../models/entities.dart';
import '../../providers/student_provider.dart';
import '../../services/analytics_service.dart';
import '../../services/app_storage.dart';
import '../../services/file_exchange_service.dart';
import '../../services/jpeg_encoder.dart';
import '../../services/pdf_writer.dart';
import '../../services/report_export_service.dart';
import '../responsive.dart';

/// 成绩单中的一门课程行。
class ReportCourseRow {
  const ReportCourseRow({
    required this.course,
    required this.score,
    required this.grade,
    required this.classAverage,
    required this.rank,
  });

  final Course course;
  final double score;
  final String grade;
  final double classAverage;

  /// 该课程在班级内的排名（同分同名次）。
  final int rank;
}

/// 成绩单数据：全部取自 Provider 已有的分析结果（不重新查库、不重算统计算法）。
class ReportCardData {
  const ReportCardData({
    required this.analysis,
    required this.examName,
    required this.semester,
    required this.rows,
    required this.classSize,
    required this.totalScore,
  });

  final StudentAnalysis analysis;
  final String examName;
  final String semester;
  final List<ReportCourseRow> rows;
  final int classSize;

  /// 本次考试各科总分。
  final double totalScore;

  String get studentName => analysis.student.name;

  String get studentNo => analysis.student.studentNo;

  String get className => analysis.student.className;

  /// 学业预警文字（低风险 / 中风险 / 高风险）。
  String get riskLabel => AppTheme.riskLabel(analysis.risk.level);

  /// 从 Provider 的分析结果组装成绩单。
  factory ReportCardData.from({
    required StudentAnalysis analysis,
    required StudentProvider provider,
  }) {
    final statsByCourse = <int, double>{
      for (final stat in provider.courseStats) stat.course.id: stat.average,
    };
    final rows = <ReportCourseRow>[];
    var total = 0.0;
    for (final course in provider.courses) {
      final score = analysis.currentScores[course.id];
      if (score == null) continue;
      total += score;
      var better = 0;
      for (final other in provider.analyses) {
        final value = other.currentScores[course.id];
        if (value != null && value > score + 1e-9) better++;
      }
      rows.add(
        ReportCourseRow(
          course: course,
          score: score,
          grade: AnalyticsService.gradeOf(score, provider.passingLine),
          classAverage: statsByCourse[course.id] ?? score,
          rank: better + 1,
        ),
      );
    }
    return ReportCardData(
      analysis: analysis,
      examName: provider.currentExam?.name ?? '—',
      semester: AppInfo.semester,
      rows: rows,
      classSize: provider.analyses.length,
      totalScore: total,
    );
  }
}

/// A4 纵向成绩单卡片（打印友好、固定浅色配色，导出 PNG / PDF 与预览完全一致）。
///
/// 纸张本身保持白色底与深墨文字以保证打印可读性，
/// 只把品牌主色 / 辅助色跟随当前主题（晴空蓝或丁香紫），
/// 让成绩单在两种配色下都保持统一的视觉身份。
class ReportCardView extends StatelessWidget {
  const ReportCardView({
    super.key,
    required this.data,
    this.primary,
    this.accent,
  });

  final ReportCardData data;

  /// 品牌主色；为空时取当前主题风格的主色。
  final Color? primary;

  /// 品牌辅助色；为空时取当前主题风格的辅助色。
  final Color? accent;

  /// A4 纵向尺寸（96dpi 下的逻辑像素，794 × 1123 ≈ 210mm × 297mm）。
  static const double width = 794;
  static const double height = 1123;

  /// 最多展示的课程行数（超出一页容量时截断并提示）。
  static const int maxRows = 18;

  static const Color _ink = Color(0xFF141D2E);
  static const Color _muted = Color(0xFF68758C);
  static const Color _line = Color(0xFFDCE3EE);
  static const Color _band = Color(0xFFF4F7FC);

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final brandPrimary = primary ?? palette.style.primary;
    final brandAccent = accent ?? palette.style.secondary;
    final analysis = data.analysis;
    final rows = data.rows.length > maxRows
        ? data.rows.sublist(0, maxRows)
        : data.rows;
    return Container(
      width: width,
      height: height,
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(44, 36, 44, 30),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildHeader(brandPrimary, brandAccent),
          const SizedBox(height: 14),
          _buildInfoLine(analysis),
          const SizedBox(height: 16),
          if (rows.isEmpty)
            Container(
              padding: const EdgeInsets.symmetric(vertical: 26),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: _band,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: _line),
              ),
              child: const Text(
                '本次考试暂无成绩记录',
                style: TextStyle(fontSize: 12, color: _muted),
              ),
            )
          else
            _buildScoreTable(rows),
          if (data.rows.length > maxRows) ...[
            const SizedBox(height: 6),
            Text(
              '注：共 ${data.rows.length} 门课程，本页展示前 $maxRows 门。',
              style: const TextStyle(fontSize: 8.5, color: _muted),
            ),
          ],
          const SizedBox(height: 12),
          _buildSummary(brandPrimary),
          const SizedBox(height: 14),
          _buildCompareSection(rows, brandPrimary, brandAccent),
          const SizedBox(height: 10),
          _buildAdvice(),
          const SizedBox(height: 12),
          _buildCommentBox(),
          const Spacer(),
          _buildFooter(),
        ],
      ),
    );
  }

  Widget _buildHeader(Color brandPrimary, Color brandAccent) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Container(
              width: 50,
              height: 50,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [brandPrimary, brandAccent],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(13),
              ),
              child: const Icon(
                Icons.school_rounded,
                color: Colors.white,
                size: 26,
              ),
            ),
            const SizedBox(width: 13),
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '广州理工学院',
                    style: TextStyle(
                      fontSize: 21,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.5,
                      color: _ink,
                    ),
                  ),
                  SizedBox(height: 2),
                  Text(
                    'GUANGZHOU INSTITUTE OF SCIENCE AND TECHNOLOGY',
                    style: TextStyle(
                      fontSize: 7.5,
                      letterSpacing: 0.5,
                      color: _muted,
                    ),
                  ),
                ],
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  data.semester,
                  style: const TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                    color: _ink,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  '打印日期：${_date(DateTime.now())}',
                  style: const TextStyle(fontSize: 8.5, color: _muted),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 16),
        const Center(
          child: Text(
            '学生成绩单',
            style: TextStyle(
              fontSize: 27,
              fontWeight: FontWeight.w800,
              letterSpacing: 8,
              color: _ink,
            ),
          ),
        ),
        const SizedBox(height: 9),
        Row(
          children: [
            Expanded(
              child: Container(
                height: 2,
                decoration: BoxDecoration(
                  gradient: LinearGradient(colors: [brandPrimary, brandAccent]),
                ),
              ),
            ),
            const SizedBox(width: 6),
            Container(width: 34, height: 2, color: brandAccent),
          ],
        ),
      ],
    );
  }

  Widget _buildInfoLine(StudentAnalysis analysis) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: _band,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: _line),
      ),
      child: Row(
        children: [
          _infoItem('学号', analysis.student.studentNo),
          _infoDivider(),
          _infoItem('姓名', analysis.student.name),
          _infoDivider(),
          _infoItem('班级', analysis.student.className),
          _infoDivider(),
          _infoItem('考试', data.examName),
        ],
      ),
    );
  }

  Widget _infoItem(String label, String value) {
    return Expanded(
      child: Row(
        children: [
          Text(label, style: const TextStyle(fontSize: 9.5, color: _muted)),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: _ink,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }

  Widget _infoDivider() {
    return Container(
      width: 1,
      height: 18,
      margin: const EdgeInsets.symmetric(horizontal: 12),
      color: _line,
    );
  }

  Widget _buildScoreTable(List<ReportCourseRow> rows) {
    final dense = rows.length > 6;
    return Table(
      columnWidths: const <int, TableColumnWidth>{
        0: FlexColumnWidth(3),
        1: FixedColumnWidth(58),
        2: FixedColumnWidth(68),
        3: FixedColumnWidth(52),
        4: FixedColumnWidth(88),
        5: FixedColumnWidth(78),
      },
      border: TableBorder.all(color: _line, width: 0.8),
      defaultVerticalAlignment: TableCellVerticalAlignment.middle,
      children: [
        TableRow(
          decoration: const BoxDecoration(color: _band),
          children: [
            for (final header in const ['课程', '学分', '成绩', '等级', '班级均分', '课程排名'])
              _cell(
                header,
                header: true,
                dense: dense,
                align: header == '课程' ? TextAlign.left : TextAlign.center,
              ),
          ],
        ),
        for (final row in rows)
          TableRow(
            children: [
              _cell(row.course.name, dense: dense),
              _cell(
                row.course.credit.toStringAsFixed(1),
                dense: dense,
                align: TextAlign.center,
              ),
              _cell(
                row.score.toStringAsFixed(1),
                dense: dense,
                align: TextAlign.center,
                bold: true,
              ),
              _cell(
                row.grade,
                dense: dense,
                align: TextAlign.center,
                bold: true,
                color: AppTheme.gradeColor(row.grade),
              ),
              _cell(
                row.classAverage.toStringAsFixed(1),
                dense: dense,
                align: TextAlign.center,
                color: _muted,
              ),
              _cell('${row.rank}', dense: dense, align: TextAlign.center),
            ],
          ),
      ],
    );
  }

  Widget _cell(
    String text, {
    bool header = false,
    bool dense = false,
    TextAlign align = TextAlign.left,
    bool bold = false,
    Color? color,
  }) {
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: 8, vertical: dense ? 4.5 : 8),
      child: Text(
        text,
        textAlign: align,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: header ? (dense ? 9.2 : 10) : (dense ? 9.6 : 10.5),
          fontWeight: header || bold ? FontWeight.w700 : FontWeight.w500,
          color: color ?? (header ? _muted : _ink),
        ),
      ),
    );
  }

  /// 各科成绩与班级均分对比（横向条形 + 班级均分刻度）。
  ///
  /// 复用等级配色（[AppTheme.gradeColor]），让 A4 版面下半部分有可视化内容，
  /// 导出的 PNG / PDF 与预览完全一致。
  Widget _buildCompareSection(
    List<ReportCourseRow> rows,
    Color brandPrimary,
    Color brandAccent,
  ) {
    if (rows.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Container(width: 3, height: 13, color: brandPrimary),
            const SizedBox(width: 7),
            const Text(
              '各科成绩与班级均分对比',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: _ink,
              ),
            ),
            const Spacer(),
            Container(
              width: 14,
              height: 6,
              decoration: BoxDecoration(
                gradient: LinearGradient(colors: [brandPrimary, brandAccent]),
                borderRadius: BorderRadius.circular(3),
              ),
            ),
            const SizedBox(width: 4),
            const Text('本人成绩', style: TextStyle(fontSize: 8.5, color: _muted)),
            const SizedBox(width: 10),
            Container(
              width: 2,
              height: 11,
              color: _ink.withValues(alpha: 0.45),
            ),
            const SizedBox(width: 4),
            const Text('班级均分', style: TextStyle(fontSize: 8.5, color: _muted)),
          ],
        ),
        const SizedBox(height: 7),
        Container(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
          decoration: BoxDecoration(
            color: _band,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: _line),
          ),
          child: rows.length > 6
              ? Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        children: [
                          for (final row in rows.take(4))
                            _compareRow(row, compact: true),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        children: [
                          for (final row in rows.skip(4))
                            _compareRow(row, compact: true),
                        ],
                      ),
                    ),
                  ],
                )
              : Column(children: [for (final row in rows) _compareRow(row)]),
        ),
      ],
    );
  }

  Widget _compareRow(ReportCourseRow row, {bool compact = false}) {
    final color = AppTheme.gradeColor(row.grade);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4.5),
      child: Row(
        children: [
          SizedBox(
            width: compact ? 66 : 96,
            child: Text(
              row.course.name,
              style: TextStyle(fontSize: compact ? 8.4 : 9.5, color: _ink),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final width = constraints.maxWidth;
                final scoreX = (row.score / 100).clamp(0.0, 1.0) * width;
                final averageX =
                    (row.classAverage / 100).clamp(0.0, 1.0) * width;
                return SizedBox(
                  height: 15,
                  child: Stack(
                    children: [
                      Positioned(
                        left: 0,
                        right: 0,
                        top: 4.5,
                        child: Container(
                          height: 6,
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(3),
                            border: Border.all(color: _line, width: 0.6),
                          ),
                        ),
                      ),
                      Positioned(
                        left: 0,
                        top: 4.5,
                        child: Container(
                          width: scoreX < 3 ? 3 : scoreX,
                          height: 6,
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [color.withValues(alpha: 0.55), color],
                            ),
                            borderRadius: BorderRadius.circular(3),
                          ),
                        ),
                      ),
                      Positioned(
                        left: (averageX - 1).clamp(0.0, width - 2),
                        top: 0.5,
                        child: Container(
                          width: 2,
                          height: 14,
                          color: _ink.withValues(alpha: 0.45),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: 40,
            child: Text(
              row.score.toStringAsFixed(1),
              textAlign: TextAlign.right,
              style: TextStyle(
                fontSize: 9.5,
                fontWeight: FontWeight.w700,
                color: color,
              ),
            ),
          ),
          SizedBox(
            width: 52,
            child: Text(
              '班均 ${row.classAverage.toStringAsFixed(1)}',
              textAlign: TextAlign.right,
              style: const TextStyle(fontSize: 8, color: _muted),
            ),
          ),
        ],
      ),
    );
  }

  /// 学业预警与改进建议（取自现有四因子预警结果，不重新计算）。
  Widget _buildAdvice() {
    final analysis = data.analysis;
    final color = AppTheme.riskColor(analysis.risk.level);
    final suggestions = analysis.risk.suggestions;
    final text = suggestions.isEmpty
        ? '本次考试未触发风险因子，建议保持当前学习节奏，并在优势科目上继续拓展提高。'
        : suggestions.take(2).join(' ');
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 9, 12, 9),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: _line),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(5),
              border: Border.all(color: color.withValues(alpha: 0.3)),
            ),
            child: Text(
              data.riskLabel,
              style: TextStyle(
                fontSize: 8.5,
                fontWeight: FontWeight.w700,
                color: color,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              '改进建议：$text',
              style: const TextStyle(
                fontSize: 8.8,
                height: 1.55,
                color: _muted,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSummary(Color brandPrimary) {
    final analysis = data.analysis;
    final items = <({String label, String value, Color color})>[
      (label: '总分', value: data.totalScore.toStringAsFixed(1), color: _ink),
      (label: '平均分', value: analysis.average.toStringAsFixed(2), color: _ink),
      (
        label: '学分加权',
        value: analysis.weightedAverage.toStringAsFixed(2),
        color: _ink,
      ),
      (
        label: '班级排名',
        value: '${analysis.rank} / ${data.classSize}',
        color: brandPrimary,
      ),
      (
        label: '等级',
        value: analysis.grade,
        color: AppTheme.gradeColor(analysis.grade),
      ),
      (
        label: '学业预警',
        value: data.riskLabel,
        color: AppTheme.riskColor(analysis.risk.level),
      ),
    ];
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: _line),
      ),
      clipBehavior: Clip.antiAlias,
      child: Row(
        children: [
          for (var i = 0; i < items.length; i++)
            Expanded(
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 9),
                decoration: BoxDecoration(
                  color: i.isEven ? Colors.white : _band,
                  border: i == items.length - 1
                      ? null
                      : const Border(right: BorderSide(color: _line)),
                ),
                child: Column(
                  children: [
                    Text(
                      items[i].label,
                      style: const TextStyle(fontSize: 9, color: _muted),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      items[i].value,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: items[i].color,
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  /// 教师评语（留白书写区，正式成绩单的常见版式）。
  Widget _buildCommentBox() {
    return Container(
      height: 146,
      padding: const EdgeInsets.fromLTRB(12, 9, 12, 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: _line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            '教师评语',
            style: TextStyle(
              fontSize: 9,
              fontWeight: FontWeight.w700,
              color: _muted,
              letterSpacing: 1,
            ),
          ),
          const SizedBox(height: 6),
          for (var i = 0; i < 3; i++)
            const Expanded(
              child: Align(
                alignment: Alignment.bottomLeft,
                child: SizedBox(
                  height: 1,
                  child: Divider(height: 1, thickness: 0.6, color: _line),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildFooter() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(height: 1, color: _line),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(child: _signatureLine('班主任签字')),
            const SizedBox(width: 40),
            Expanded(child: _signatureLine('日期')),
          ],
        ),
        const SizedBox(height: 14),
        Text(
          '说明：本成绩单由「${AppInfo.appName}」根据本地数据库自动生成，'
          '共 ${data.rows.length} 门课程；等级按 A≥90、B≥80、C≥70、D≥及格线、F<及格线 判定，'
          '学分加权平均分按各科学分占比计算。',
          style: const TextStyle(fontSize: 8.5, height: 1.7, color: _muted),
        ),
        const SizedBox(height: 5),
        Text(
          '${AppInfo.appName} v${AppInfo.version} · 系统自动生成于 ${_dateTime(DateTime.now())} · '
          '本页无需手工填写成绩',
          style: const TextStyle(fontSize: 8, color: _muted),
        ),
      ],
    );
  }

  Widget _signatureLine(String label) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(height: 1, color: _line),
        const SizedBox(height: 5),
        Text(
          label,
          style: const TextStyle(fontSize: 9, color: _muted, letterSpacing: 1),
        ),
      ],
    );
  }

  static String _date(DateTime time) {
    String two(int value) => value.toString().padLeft(2, '0');
    return '${time.year}-${two(time.month)}-${two(time.day)}';
  }

  static String _dateTime(DateTime time) {
    String two(int value) => value.toString().padLeft(2, '0');
    return '${_date(time)} ${two(time.hour)}:${two(time.minute)}';
  }
}

/// 打开学生成绩单（宽屏对话框 / 窄屏全屏），内含 PNG / PDF / 全班 PDF 导出。
Future<void> showReportCardDialog(
  BuildContext context, {
  required StudentAnalysis analysis,
}) {
  final size = MediaQuery.sizeOf(context);
  if (isCompactWidth(size.width)) {
    return showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => Dialog.fullscreen(
        backgroundColor: Theme.of(context).dialogTheme.backgroundColor,
        child: SafeArea(child: ReportCardPage(analysis: analysis)),
      ),
    );
  }
  return showDialog<void>(
    context: context,
    builder: (_) => Dialog(
      insetPadding: const EdgeInsets.all(12),
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: BorderSide(
          color: Theme.of(
            context,
          ).colorScheme.outlineVariant.withValues(alpha: 0.7),
        ),
      ),
      child: SizedBox(
        width: math.min(size.width * 0.94, 1200),
        height: size.height * 0.92,
        child: ReportCardPage(analysis: analysis),
      ),
    ),
  );
}

/// 成绩单页面：预览 + 导出工具栏。
///
/// 预览用 [FittedBox] 缩小到可用区域，但 [RepaintBoundary] 始终以 A4 固定尺寸
/// 参与布局，因此导出的 PNG / PDF 始终是 A4 分辨率，与窗口大小无关。
class ReportCardPage extends StatefulWidget {
  const ReportCardPage({super.key, required this.analysis});

  final StudentAnalysis analysis;

  @override
  State<ReportCardPage> createState() => _ReportCardPageState();
}

class _ReportCardPageState extends State<ReportCardPage> {
  final GlobalKey _cardKey = GlobalKey();

  /// 导出全班 PDF 时逐页替换预览的学生。
  StudentAnalysis? _previewOverride;

  String? _busy;
  String? _progress;

  /// 单份成绩单导出的像素倍率（2 倍 ≈ 192dpi，PNG 清晰且体积可控）。
  static const double _pngPixelRatio = 2.0;

  /// PDF 内嵌图片倍率（1.5 倍 ≈ 144dpi，A4 打印足够）。
  static const double _pdfPixelRatio = 1.5;

  StudentAnalysis get _current => _previewOverride ?? widget.analysis;

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<StudentProvider>();
    final scheme = Theme.of(context).colorScheme;
    final palette = context.palette;
    final data = ReportCardData.from(analysis: _current, provider: provider);
    return Column(
      children: [
        Container(
          height: 3,
          decoration: BoxDecoration(
            gradient: LinearGradient(colors: palette.brandGradient),
          ),
        ),
        _buildHeader(context, data),
        Divider(height: 1, color: scheme.outlineVariant.withValues(alpha: 0.6)),
        _buildToolbar(context, provider),
        Divider(height: 1, color: scheme.outlineVariant.withValues(alpha: 0.6)),
        Expanded(
          child: Container(
            width: double.infinity,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  scheme.surfaceContainerHighest.withValues(alpha: 0.58),
                  scheme.surfaceContainerLow,
                ],
              ),
            ),
            padding: const EdgeInsets.all(18),
            child: Center(
              // contain：A4 卡片始终按可用高度撑满预览区（等比缩放，左右留白）。
              child: FittedBox(
                fit: BoxFit.contain,
                child: Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(2),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.16),
                        blurRadius: 28,
                        offset: const Offset(0, 10),
                      ),
                    ],
                  ),
                  child: SizedBox(
                    width: ReportCardView.width,
                    height: ReportCardView.height,
                    child: RepaintBoundary(
                      key: _cardKey,
                      child: ReportCardView(data: data),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        if (_busy != null) _buildProgress(context),
      ],
    );
  }

  Widget _buildHeader(BuildContext context, ReportCardData data) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 8, 10),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            scheme.primary.withValues(alpha: 0.05),
            scheme.secondary.withValues(alpha: 0.015),
          ],
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: context.palette.brandGradient,
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(11),
              boxShadow: [
                BoxShadow(
                  color: scheme.primary.withValues(alpha: 0.22),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: const Icon(
              Icons.description_rounded,
              color: Colors.white,
              size: 20,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '学生成绩单 · ${data.studentName}',
                  style: const TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w800,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  '${data.studentNo} · ${data.className} · ${data.examName}',
                  style: TextStyle(
                    fontSize: 10.5,
                    color: scheme.onSurfaceVariant,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          IconButton(
            onPressed: _busy == null ? () => Navigator.of(context).pop() : null,
            icon: const Icon(Icons.close_rounded, size: 20),
            tooltip: '关闭',
          ),
        ],
      ),
    );
  }

  Widget _buildToolbar(BuildContext context, StudentProvider provider) {
    final disabled = _busy != null;
    final desktop = !AppStorage.isMobile && Platform.isWindows;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          OutlinedButton.icon(
            onPressed: disabled ? null : () => _exportPng(provider),
            icon: const Icon(Icons.image_outlined, size: 17),
            label: const Text('导出 PNG'),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(0, AppBreakpoints.minTapTarget),
              padding: const EdgeInsets.symmetric(horizontal: 14),
              visualDensity: VisualDensity.compact,
            ),
          ),
          OutlinedButton.icon(
            onPressed: disabled ? null : () => _exportPdf(provider),
            icon: const Icon(Icons.picture_as_pdf_outlined, size: 17),
            label: const Text('导出 PDF'),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(0, AppBreakpoints.minTapTarget),
              padding: const EdgeInsets.symmetric(horizontal: 14),
              visualDensity: VisualDensity.compact,
            ),
          ),
          FilledButton.icon(
            onPressed: disabled ? null : () => _exportClassPdf(provider),
            icon: const Icon(Icons.description_outlined, size: 17),
            label: const Text('导出全班 PDF'),
            style: FilledButton.styleFrom(
              minimumSize: const Size(0, AppBreakpoints.minTapTarget),
              padding: const EdgeInsets.symmetric(horizontal: 14),
            ),
          ),
          if (desktop)
            TextButton.icon(
              onPressed: disabled
                  ? null
                  : () async {
                      final opened = await ReportExportService.openDirectory();
                      if (!mounted) return;
                      _showSnack(opened ? '已打开导出文件夹' : '无法打开文件夹，请手动前往导出目录');
                    },
              icon: const Icon(Icons.folder_open_rounded, size: 17),
              label: const Text('打开所在文件夹'),
            ),
        ],
      ),
    );
  }

  Widget _buildProgress(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
      color: scheme.surface,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          LinearProgressIndicator(
            minHeight: 3,
            borderRadius: BorderRadius.circular(2),
          ),
          const SizedBox(height: 6),
          Text(
            _progress ?? _busy ?? '正在导出…',
            style: TextStyle(fontSize: 10.5, color: scheme.onSurfaceVariant),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // 导出
  // ---------------------------------------------------------------------------

  Future<void> _exportPng(StudentProvider provider) async {
    await _runBusy('正在导出 PNG…', () async {
      final data = ReportCardData.from(analysis: _current, provider: provider);
      final image = await _capture(_pngPixelRatio);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      if (bytes == null) throw StateError('PNG 编码失败');
      final path = await ReportExportService.savePng(
        bytes.buffer.asUint8List(),
        studentNo: data.studentNo,
        examName: data.examName,
      );
      if (!mounted) return;
      _showExportResult('已导出 PNG', path);
    });
  }

  Future<void> _exportPdf(StudentProvider provider) async {
    await _runBusy('正在导出 PDF…', () async {
      final data = ReportCardData.from(analysis: _current, provider: provider);
      final rendered = await _renderJpeg(_pdfPixelRatio);
      final writer = PdfWriter(title: '学生成绩单 · ${data.studentName}')
        ..addJpegPage(
          rendered.jpeg,
          width: rendered.width,
          height: rendered.height,
        );
      final path = await ReportExportService.savePdf(
        writer.build(),
        studentNo: data.studentNo,
        examName: data.examName,
      );
      if (!mounted) return;
      _showExportResult('已导出 PDF', path);
    });
  }

  /// 全班 PDF：按班级排名逐页渲染，每页一名学生。
  Future<void> _exportClassPdf(StudentProvider provider) async {
    if (_busy != null) return;
    final all = [...provider.analyses]
      ..sort((a, b) => a.rank.compareTo(b.rank));
    if (all.isEmpty) {
      _showSnack('当前考试暂无成绩，无法导出全班成绩单');
      return;
    }
    final examName = provider.currentExam?.name ?? '—';
    setState(() {
      _busy = '正在导出全班 PDF…';
      _progress = '正在准备 1 / ${all.length} 页';
    });
    try {
      final writer = PdfWriter(
        title: '学生成绩单 · ${provider.selectedClassName} · $examName',
      );
      for (var i = 0; i < all.length; i++) {
        if (!mounted) return;
        setState(() {
          _previewOverride = all[i];
          _progress =
              '正在生成第 ${i + 1} / ${all.length} 页（${all[i].student.name}）';
        });
        await WidgetsBinding.instance.endOfFrame;
        final rendered = await _renderJpeg(_pdfPixelRatio);
        writer.addJpegPage(
          rendered.jpeg,
          width: rendered.width,
          height: rendered.height,
        );
      }
      final path = await ReportExportService.saveClassPdf(
        writer.build(),
        className: provider.selectedClassName,
        examName: examName,
      );
      if (!mounted) return;
      _showExportResult('已导出全班 PDF（${all.length} 页）', path);
    } catch (e) {
      if (!mounted) return;
      _showSnack('导出失败：$e');
    } finally {
      if (mounted) {
        setState(() {
          _busy = null;
          _progress = null;
          _previewOverride = null;
        });
      }
    }
  }

  Future<void> _runBusy(String label, Future<void> Function() task) async {
    if (_busy != null) return;
    setState(() {
      _busy = label;
      _progress = null;
    });
    try {
      await task();
    } catch (e) {
      if (mounted) _showSnack('导出失败：$e');
    } finally {
      if (mounted) {
        setState(() {
          _busy = null;
          _progress = null;
        });
      }
    }
  }

  Future<ui.Image> _capture(double pixelRatio) async {
    final boundary = _cardKey.currentContext?.findRenderObject();
    if (boundary is! RenderRepaintBoundary) {
      throw StateError('成绩单尚未渲染完成，请稍后重试');
    }
    return boundary.toImage(pixelRatio: pixelRatio);
  }

  Future<({Uint8List jpeg, int width, int height})> _renderJpeg(
    double pixelRatio,
  ) async {
    final image = await _capture(pixelRatio);
    final width = image.width;
    final height = image.height;
    final pixels = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    image.dispose();
    if (pixels == null) throw StateError('像素读取失败');
    // JPEG 编码是纯 CPU 计算；放到 isolate，避免全班 48 页导出时
    // 长时间占用 UI isolate 导致窗口“无响应”。
    final transferable = TransferableTypedData.fromList(<Uint8List>[
      pixels.buffer.asUint8List(),
    ]);
    final jpeg = await Isolate.run(
      () => JpegEncoder.encodeRgba(
        transferable.materialize().asUint8List(),
        width,
        height,
      ),
    );
    return (jpeg: jpeg, width: width, height: height);
  }

  void _showExportResult(String prefix, String path) {
    final messenger = ScaffoldMessenger.of(context);
    final canShare = FileExchangeService.canShare;
    final canOpen = !AppStorage.isMobile && Platform.isWindows;
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        content: Text(canShare ? prefix : '$prefix：$path'),
        duration: const Duration(seconds: 6),
        action: canShare
            ? SnackBarAction(
                label: '分享',
                onPressed: () => _shareFile(path, prefix),
              )
            : canOpen
            ? SnackBarAction(
                label: '打开所在文件夹',
                onPressed: () => ReportExportService.openInExplorer(path),
              )
            : null,
      ),
    );
  }

  Future<void> _shareFile(String path, String label) async {
    try {
      await FileExchangeService.shareFile(path, text: label);
    } catch (e) {
      if (!mounted) return;
      _showSnack('分享失败：$e');
    }
  }

  void _showSnack(String message) {
    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(SnackBar(content: Text(message)));
  }
}
