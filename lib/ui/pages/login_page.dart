import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/app_info.dart';
import '../../core/app_theme.dart';
import '../../providers/auth_provider.dart';

/// 登录页。
///
/// 版式直接对齐「数据概览」首屏那张 hero 卡：
/// 整页是一张 [AppPalette.heroGradient] 渐变大卡（浅蓝→薄荷→暖橙），
/// 左侧放系统名与一句话定位，右侧浮一张白色小卡放登录表单，
/// 按钮沿用品牌渐变，与主界面完全同一套颜色。
class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _accountCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _accountFocus = FocusNode();
  final _passwordFocus = FocusNode();
  bool _obscure = true;
  String? _error;

  @override
  void dispose() {
    _accountCtrl.dispose();
    _passwordCtrl.dispose();
    _accountFocus.dispose();
    _passwordFocus.dispose();
    super.dispose();
  }

  void _fillDemo() {
    setState(() {
      _accountCtrl.text = AuthProvider.demoAccount;
      _passwordCtrl.text = AuthProvider.demoPassword;
      _error = null;
    });
  }

  void _submit() {
    final message = context.read<AuthProvider>().signIn(
      _accountCtrl.text,
      _passwordCtrl.text,
    );
    setState(() => _error = message);
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final scheme = Theme.of(context).colorScheme;
    final width = MediaQuery.sizeOf(context).width;
    final wide = width >= 980;

    return Scaffold(
      backgroundColor: palette.scaffold,
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: palette.shellGradient,
          ),
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            Positioned(
              top: -200,
              right: -140,
              child: _glow(
                palette.shellGlowPrimary.withValues(alpha: 0.13),
                540,
              ),
            ),
            Positioned(
              bottom: -240,
              left: -140,
              child: _glow(
                palette.shellGlowSecondary.withValues(alpha: 0.11),
                520,
              ),
            ),
            SafeArea(
              child: Center(
                child: SingleChildScrollView(
                  padding: EdgeInsets.symmetric(
                    horizontal: wide ? 34 : 16,
                    vertical: 24,
                  ),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: wide ? 980 : 420),
                    child: Container(
                      clipBehavior: Clip.antiAlias,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: palette.heroGradient,
                          stops: palette.isDark
                              ? null
                              : const [0, 0.42, 0.76, 1],
                        ),
                        borderRadius: BorderRadius.circular(wide ? 24 : 20),
                        border: Border.all(
                          color: palette.isDark
                              ? Colors.white.withValues(alpha: 0.06)
                              : Colors.white.withValues(alpha: 0.92),
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: palette.heroShadow.withValues(
                              alpha: palette.isDark ? 0.24 : 0.16,
                            ),
                            blurRadius: 40,
                            offset: const Offset(0, 18),
                          ),
                        ],
                      ),
                      padding: EdgeInsets.fromLTRB(
                        wide ? 34 : 20,
                        wide ? 30 : 22,
                        wide ? 34 : 20,
                        wide ? 26 : 18,
                      ),
                      child: wide
                          ? Row(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                const Expanded(child: _HeroCopy()),
                                const SizedBox(width: 26),
                                SizedBox(width: 352, child: _loginCard()),
                              ],
                            )
                          : Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                const _HeroCopy(compact: true),
                                const SizedBox(height: 18),
                                _loginCard(),
                              ],
                            ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _glow(Color color, double size) => IgnorePointer(
    child: Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          colors: [color, color.withValues(alpha: 0)],
        ),
      ),
    ),
  );

  // ---------------------------------------------------------------------------
  // 白色登录卡（对应 hero 里那张「本次考试概览」白卡）
  // ---------------------------------------------------------------------------
  Widget _loginCard() {
    final palette = context.palette;
    final scheme = Theme.of(context).colorScheme;

    return Container(
      padding: const EdgeInsets.fromLTRB(22, 22, 22, 20),
      decoration: BoxDecoration(
        color: palette.isDark
            ? scheme.surfaceContainerHigh
            : Colors.white.withValues(alpha: 0.96),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: palette.isDark
              ? Colors.white.withValues(alpha: 0.06)
              : Colors.white,
        ),
        boxShadow: [
          BoxShadow(
            color: palette.heroPanelShadow.withValues(
              alpha: palette.isDark ? 0.30 : 0.12,
            ),
            blurRadius: 26,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(
                Icons.lock_outline_rounded,
                size: 16,
                color: palette.sidebarGlowPrimary,
              ),
              const SizedBox(width: 6),
              Text(
                '教师登录',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: palette.sidebarGlowPrimary,
                ),
              ),
              const Spacer(),
              Text(
                'v${AppInfo.version}',
                style: TextStyle(fontSize: 9.5, color: palette.sidebarMuted),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            '欢迎回来',
            style: TextStyle(
              fontSize: 23,
              height: 1.2,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.3,
              color: palette.sidebarTitle,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            '登录后进入 ${AppInfo.className} 的成绩工作台',
            style: TextStyle(
              fontSize: 11.5,
              height: 1.5,
              color: palette.sidebarMuted,
            ),
          ),
          const SizedBox(height: 18),
          _field(
            controller: _accountCtrl,
            focusNode: _accountFocus,
            hint: '账号（学号或姓名）',
            icon: Icons.person_outline_rounded,
            action: TextInputAction.next,
            onSubmitted: (_) => _passwordFocus.requestFocus(),
          ),
          const SizedBox(height: 10),
          _field(
            controller: _passwordCtrl,
            focusNode: _passwordFocus,
            hint: '密码',
            icon: Icons.lock_outline_rounded,
            obscure: _obscure,
            action: TextInputAction.done,
            onSubmitted: (_) => _submit(),
            suffix: IconButton(
              tooltip: _obscure ? '显示密码' : '隐藏密码',
              icon: Icon(
                _obscure
                    ? Icons.visibility_off_rounded
                    : Icons.visibility_rounded,
                size: 17,
              ),
              onPressed: () => setState(() => _obscure = !_obscure),
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 9),
            Row(
              children: [
                Icon(
                  Icons.error_outline_rounded,
                  size: 14,
                  color: scheme.error,
                ),
                const SizedBox(width: 5),
                Expanded(
                  child: Text(
                    _error!,
                    style: TextStyle(fontSize: 11, color: scheme.error),
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 16),
          SizedBox(
            height: 44,
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: palette.brandGradient,
                  begin: Alignment.centerLeft,
                  end: Alignment.centerRight,
                ),
                borderRadius: BorderRadius.circular(11),
                boxShadow: [
                  BoxShadow(
                    color: palette.heroShadow.withValues(alpha: 0.26),
                    blurRadius: 14,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  borderRadius: BorderRadius.circular(11),
                  onTap: _submit,
                  child: const Center(
                    child: Text(
                      '登 录',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 3,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Text(
                  '演示账号 ${AuthProvider.demoAccount} / '
                  '${AuthProvider.demoPassword}',
                  style: TextStyle(
                    fontSize: 10,
                    height: 1.4,
                    color: palette.sidebarMuted,
                  ),
                ),
              ),
              TextButton(
                onPressed: _fillDemo,
                style: TextButton.styleFrom(
                  foregroundColor: palette.sidebarGlowPrimary,
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  minimumSize: const Size(0, 26),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: const Text(
                  '一键填入',
                  style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _field({
    required TextEditingController controller,
    required FocusNode focusNode,
    required String hint,
    required IconData icon,
    TextInputAction? action,
    ValueChanged<String>? onSubmitted,
    bool obscure = false,
    Widget? suffix,
  }) {
    final scheme = Theme.of(context).colorScheme;
    final palette = context.palette;
    return SizedBox(
      height: 44,
      child: TextField(
        controller: controller,
        focusNode: focusNode,
        obscureText: obscure,
        textInputAction: action,
        onSubmitted: onSubmitted,
        style: TextStyle(fontSize: 12.5, color: palette.sidebarTitle),
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: TextStyle(fontSize: 12, color: palette.sidebarMuted),
          prefixIcon: Icon(icon, size: 17, color: palette.sidebarMuted),
          suffixIcon: suffix,
          filled: true,
          fillColor: palette.fieldFill,
          isDense: true,
          contentPadding: const EdgeInsets.symmetric(vertical: 12),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: BorderSide(color: palette.sidebarBorder),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: BorderSide(color: scheme.primary, width: 1.3),
          ),
        ),
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// 左半部分：品牌 + 定位说明（对应 hero 卡里的标题区）
// -----------------------------------------------------------------------------
class _HeroCopy extends StatelessWidget {
  const _HeroCopy({this.compact = false});

  final bool compact;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        // 班级胶囊（与 hero 顶部那颗一致：白底 + 圆点）
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.92),
            borderRadius: BorderRadius.circular(999),
            boxShadow: [
              BoxShadow(
                color: palette.heroPanelShadow.withValues(alpha: 0.08),
                blurRadius: 10,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 6,
                height: 6,
                decoration: BoxDecoration(
                  color: palette.sidebarGlowSecondary,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 7),
              Text(
                AppInfo.appName,
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  color: palette.sidebarTitle,
                ),
              ),
            ],
          ),
        ),
        SizedBox(height: compact ? 16 : 22),
        Text(
          compact ? '把每一次成绩，\n变成看得见的成长' : '把每一次成绩，\n变成看得见的成长',
          style: TextStyle(
            fontSize: compact ? 26 : 33,
            height: 1.3,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.5,
            color: palette.sidebarTitle,
          ),
        ),
        SizedBox(height: compact ? 8 : 12),
        Text(
          '面向 9 个教学班、432 名学生，覆盖成绩录入、统计分析、\n'
          '智能预警与成绩单导出，数据全部保存在本机。',
          style: TextStyle(
            fontSize: compact ? 11.5 : 12.5,
            height: 1.75,
            color: palette.navInactiveLabel,
          ),
        ),
        if (!compact) ...[
          const SizedBox(height: 24),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _chip(palette, '9 个班级'),
              _chip(palette, '432 名学生'),
              _chip(palette, '10368 条成绩'),
              _chip(palette, '4 套配色'),
            ],
          ),
          const SizedBox(height: 26),
          Text(
            '${AppInfo.className} · 指导教师 ${AppInfo.teacher}　'
            '${AppInfo.developer}（${AppInfo.studentNo}）',
            style: TextStyle(
              fontSize: 10,
              height: 1.6,
              color: palette.sidebarMuted,
            ),
          ),
        ],
      ],
    );
  }

  Widget _chip(AppPalette palette, String text) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
    decoration: BoxDecoration(
      color: Colors.white.withValues(alpha: 0.72),
      borderRadius: BorderRadius.circular(999),
      border: Border.all(color: Colors.white.withValues(alpha: 0.9)),
    ),
    child: Text(
      text,
      style: TextStyle(
        fontSize: 10.5,
        fontWeight: FontWeight.w600,
        color: palette.navInactiveLabel,
      ),
    ),
  );
}
