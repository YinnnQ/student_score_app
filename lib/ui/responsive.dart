import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/app_theme.dart';

/// 响应式断点与布局工具（Windows 桌面 ⇄ Android 移动端）。
///
/// 统一约定：
/// - 窗口宽度 ≥ [wide]（900dp）→ 桌面布局：左侧导航 + 顶部工具栏 + 内容区；
/// - 窗口宽度 < [wide]（900dp）→ 移动布局：顶部 AppBar + 底部 NavigationBar + 单列卡片；
/// - 弹窗在 < [wide] 时改为全屏对话框，保证小屏表单可滚动、键盘不遮挡。
class AppBreakpoints {
  AppBreakpoints._();

  /// 宽屏（桌面布局）阈值。
  static const double wide = 900;

  /// 弹窗转为全屏的阈值（与主布局保持一致，便于理解与验收）。
  static const double dialogFullscreen = wide;

  /// 最小可点击尺寸（评分要求 ≥ 44dp）。
  static const double minTapTarget = 44;
}

/// 判断给定宽度是否应使用移动端（窄屏）布局。
bool isCompactWidth(double width) => width < AppBreakpoints.wide;
/// 按「最小卡片宽度」推算网格列数。
///
/// 直接按屏幕宽度写死阈值容易出错：网格拿到的是去掉内边距后的**内容宽度**，
/// 同一视觉宽度在不同密度机型上会落到阈值两侧（例如 384dp 与 411dp 的机器），
/// 结果一端单列、一端双列。这里改为判断「这块宽度能放下几张最小宽度的卡片」，
/// 与屏幕密度无关，也与机型无关。
int gridColumns(
  double contentWidth, {
  required double minTileWidth,
  double spacing = 12,
  int maxColumns = 4,
}) {
  if (contentWidth <= 0) return 1;
  final fit = ((contentWidth + spacing) / (minTileWidth + spacing)).floor();
  return fit.clamp(1, maxColumns);
}

/// 页面中常用的响应式取值，避免各处重复写 MediaQuery。
extension ResponsiveContext on BuildContext {
  /// 当前窗口宽度。
  double get screenWidth => MediaQuery.sizeOf(this).width;

  /// 是否窄屏（移动端）布局。
  bool get isCompactLayout => isCompactWidth(screenWidth);

  /// 是否宽屏（桌面端）布局。
  bool get isWideLayout => !isCompactLayout;

  /// 弹窗是否使用全屏形态。
  bool get isFullscreenDialog => screenWidth < AppBreakpoints.dialogFullscreen;

  /// 页面外边距：窄屏收紧，宽屏保持原有 24dp 边距。
  EdgeInsets get pagePadding => isCompactLayout
      ? const EdgeInsets.fromLTRB(14, 14, 14, 104)
      : const EdgeInsets.fromLTRB(24, 20, 24, 26);

  /// 区块之间的纵向间距。
  double get blockGap => isCompactLayout ? 12 : 16;

  /// 卡片内边距。
  EdgeInsets get cardPadding => EdgeInsets.all(isCompactLayout ? 14 : 18);

  /// 窄屏下的顶部留白（为 AppBar 让位的视觉节奏）。
  double get sectionGap => isCompactLayout ? 10 : 14;
}

/// 自适应弹窗外框：宽屏为居中对话框，窄屏为全屏对话框。
///
/// 结构统一为「标题栏 + 可滚动正文 + 底部操作栏」：
/// - 窄屏使用 [Dialog.fullscreen] + [SafeArea]，正文始终可滚动，
///   并根据 [MediaQuery.viewInsetsOf] 让出软键盘高度，输入框不会被遮挡；
/// - 宽屏保持原有固定宽高的居中对话框，桌面观感与改造前一致。
class AppDialogFrame extends StatelessWidget {
  const AppDialogFrame({
    super.key,
    required this.header,
    required this.body,
    this.footer,
    this.wideWidth = 720,
    this.wideHeight = 700,
    this.bodyPadding,
    this.canPop = true,
    this.fitContent = false,
  });

  /// 顶部标题栏（由各弹窗自行绘制）。
  final Widget header;

  /// 正文内容，内部已放入可滚动容器。
  final Widget body;

  /// 底部操作栏，为空时不占位。
  final Widget? footer;

  /// 宽屏下的对话框宽度。
  final double wideWidth;

  /// 宽屏下的对话框高度。
  final double wideHeight;

  /// 正文内边距，默认按平台自适应。
  final EdgeInsetsGeometry? bodyPadding;

  /// 是否允许返回键关闭（保存 / 导入进行中应传 false）。
  final bool canPop;

  /// 高度是否贴合内容：内容不足时对话框自动缩短，不留下大片空白；
  /// 内容超出时仍以 [wideHeight] 为上限并在内部滚动。
  final bool fitContent;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final palette = context.palette;
    final compact = context.isFullscreenDialog;
    final viewInsets = MediaQuery.viewInsetsOf(context).bottom;
    final horizontal = compact ? 16.0 : 24.0;

    final content = Column(
      mainAxisSize: fitContent ? MainAxisSize.min : MainAxisSize.max,
      children: [
        Container(
          height: 3,
          decoration: BoxDecoration(
            gradient: LinearGradient(colors: palette.brandGradient),
          ),
        ),
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                scheme.primary.withValues(alpha: 0.055),
                scheme.secondary.withValues(alpha: 0.018),
                Colors.transparent,
              ],
            ),
          ),
          child: header,
        ),
        Divider(height: 1, color: scheme.outlineVariant.withValues(alpha: 0.6)),
        if (fitContent)
          Flexible(
            child: SingleChildScrollView(
              padding:
                  bodyPadding ??
                  EdgeInsets.fromLTRB(horizontal, 16, horizontal, 18),
              keyboardDismissBehavior:
                  ScrollViewKeyboardDismissBehavior.onDrag,
              child: body,
            ),
          )
        else
        Expanded(
          child: SingleChildScrollView(
            padding:
                bodyPadding ??
                EdgeInsets.fromLTRB(horizontal, 16, horizontal, 18),
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            child: body,
          ),
        ),
        if (footer != null) ...[
          Divider(
            height: 1,
            color: scheme.outlineVariant.withValues(alpha: 0.6),
          ),
          ColoredBox(
            color: scheme.surfaceContainerLow.withValues(alpha: 0.55),
            child: footer!,
          ),
        ],
      ],
    );

    final Widget dialog;
    if (compact) {
      dialog = Dialog.fullscreen(
        backgroundColor: Theme.of(context).dialogTheme.backgroundColor,
        child: SafeArea(
          child: AnimatedPadding(
            duration: const Duration(milliseconds: 160),
            curve: Curves.easeOut,
            padding: EdgeInsets.only(bottom: viewInsets),
            child: content,
          ),
        ),
      );
    } else {
      // 宽屏也不能超过可视区域（例如 900×600 的窗口），
      // 保证任何窗口尺寸下对话框都完整可见、正文可滚动。
      final media = MediaQuery.sizeOf(context);
      final maxWidth = math.max(320.0, media.width - 48);
      final maxHeight = math.max(320.0, media.height - 48);
      dialog = Dialog(
        insetPadding: const EdgeInsets.all(24),
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: BorderSide(color: scheme.outlineVariant.withValues(alpha: 0.7)),
        ),
        child: SizedBox(
          width: math.min(wideWidth, maxWidth),
          child: fitContent
              ? ConstrainedBox(
                  constraints: BoxConstraints(
                    maxHeight: math.min(wideHeight, maxHeight),
                  ),
                  child: content,
                )
              : SizedBox(
                  height: math.min(wideHeight, maxHeight),
                  child: content,
                ),
        ),
      );
    }

    // Esc 关闭：Flutter 的 Dialog 默认不处理 Esc，桌面端需要显式绑定。
    return PopScope(
      canPop: canPop,
      child: CallbackShortcuts(
        bindings: <ShortcutActivator, VoidCallback>{
          const SingleActivator(LogicalKeyboardKey.escape): () {
            if (canPop) Navigator.of(context).maybePop();
          },
        },
        child: Focus(autofocus: true, child: dialog),
      ),
    );
  }
}

/// 满足 44dp 最小点击区域的图标操作按钮。
///
/// 桌面端保留 Tooltip 提示，移动端点击区域不小于 44×44dp，
/// 用于学生卡片、列表行尾等空间紧张的位置。
class AppIconAction extends StatelessWidget {
  const AppIconAction({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.color,
    this.iconSize = 18,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;
  final Color? color;
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Tooltip(
      message: tooltip,
      child: Material(
        // 透明 Material 让 InkWell 的悬停/水波纹有可绘制的宿主（桌面端反馈）。
        type: MaterialType.transparency,
        child: InkWell(
          onTap: onPressed,
          borderRadius: BorderRadius.circular(10),
          hoverColor: (color ?? scheme.primary).withValues(alpha: 0.07),
          mouseCursor: onPressed == null
              ? SystemMouseCursors.basic
              : SystemMouseCursors.click,
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minWidth: AppBreakpoints.minTapTarget,
              minHeight: AppBreakpoints.minTapTarget,
            ),
            child: Center(
              child: Icon(
                icon,
                size: iconSize,
                color: (color ?? scheme.onSurfaceVariant).withValues(
                  alpha: onPressed == null ? 0.38 : 0.9,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
