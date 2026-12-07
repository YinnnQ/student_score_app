import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/app_info.dart';
import '../../core/app_theme.dart';
import '../../providers/auth_provider.dart';

/// 登录页。
///
/// 卡片层级对齐参考稿（Fallen-Detection）：
/// 外层是一张 30px 圆角的「大壳」，白色 96% 描边 + 蓝色调大投影；
/// 壳内左侧是品牌区（用首页 hero 卡的浅蓝→薄荷→暖橙渐变），
/// 右侧再浮一张 24px 圆角白色登录卡（浅蓝描边 + 双层投影）。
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
    final width = MediaQuery.sizeOf(context).width;
    final wide = width >= 1000;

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
              right: -150,
              child: _glow(
                palette.shellGlowPrimary.withValues(alpha: 0.13),
                560,
              ),
            ),
            Positioned(
              bottom: -250,
              left: -130,
              child: _glow(
                palette.shellGlowSecondary.withValues(alpha: 0.11),
                540,
              ),
            ),
            SafeArea(
              child: Center(
                child: SingleChildScrollView(
                  padding: EdgeInsets.symmetric(
                    horizontal: wide ? 34 : 16,
                    vertical: 26,
                  ),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: wide ? 1020 : 400),
                    child: wide ? _wideShell() : _narrowShell(),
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

  /// 外层大壳：30 圆角 + 白描边 + 蓝色调投影，内部铺 hero 渐变。
  BoxDecoration _shellDecoration() {
    final palette = context.palette;
    return BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: palette.heroGradient,
        stops: palette.isDark ? null : const [0, 0.42, 0.76, 1],
      ),
      borderRadius: BorderRadius.circular(30),
      border: Border.all(
        color: palette.isDark
            ? Colors.white.withValues(alpha: 0.06)
            : Colors.white.withValues(alpha: 0.96),
      ),
      boxShadow: [
        BoxShadow(
          color: palette.heroShadow.withValues(
            alpha: palette.isDark ? 0.26 : 0.18,
          ),
          blurRadius: 64,
          offset: const Offset(0, 28),
        ),
        BoxShadow(
          color: palette.heroPanelShadow.withValues(
            alpha: palette.isDark ? 0.14 : 0.06,
          ),
          blurRadius: 14,
          offset: const Offset(0, 4),
        ),
      ],
    );
  }

  Widget _wideShell() {
    return Container(
      height: 596,
      decoration: _shellDecoration(),
      padding: const EdgeInsets.fromLTRB(42, 30, 26, 30),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Expanded(child: _BrandCopy()),
          const SizedBox(width: 28),
          SizedBox(width: 372, child: _loginCard()),
        ],
      ),
    );
  }

  Widget _narrowShell() {
    return Container(
      decoration: _shellDecoration(),
      padding: const EdgeInsets.fromLTRB(18, 22, 18, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const _BrandCopy(compact: true),
          const SizedBox(height: 18),
          _loginCard(),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // 内层白色登录卡：24 圆角 + 浅蓝描边 + 双层投影（参考稿 .login-box）
  // ---------------------------------------------------------------------------
  Widget _loginCard() {
    final palette = context.palette;
    final scheme = Theme.of(context).colorScheme;

    return Container(
      padding: const EdgeInsets.fromLTRB(30, 30, 30, 26),
      decoration: BoxDecoration(
        color: palette.isDark
            ? scheme.surfaceContainerHigh
            : Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: palette.isDark
              ? Colors.white.withValues(alpha: 0.06)
              : palette.sidebarBorder,
        ),
        boxShadow: [
          BoxShadow(
            color: palette.heroPanelShadow.withValues(
              alpha: palette.isDark ? 0.30 : 0.19,
            ),
            blurRadius: 44,
            offset: const Offset(0, 20),
          ),
          BoxShadow(
            color: palette.heroShadow.withValues(
              alpha: palette.isDark ? 0.10 : 0.06,
            ),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: Container(
              height: 26,
              padding: const EdgeInsets.symmetric(horizontal: 11),
              decoration: BoxDecoration(
                color: palette.sidebarGlowPrimary.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(999),
                border: Border.all(
                  color: palette.sidebarGlowPrimary.withValues(alpha: 0.18),
                ),
              ),
              child: Text(
                'TEACHER  ACCESS',
                style: TextStyle(
                  fontSize: 9.5,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.4,
                  color: palette.sidebarGlowPrimary,
                ),
              ),
            ),
          ),
          const SizedBox(height: 18),
          Text(
            '欢迎回来',
            style: TextStyle(
              fontSize: 26,
              height: 1.15,
              letterSpacing: -0.4,
              fontWeight: FontWeight.w800,
              color: palette.sidebarTitle,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            '登录教师工作台 · ${AppInfo.className}',
            style: TextStyle(
              fontSize: 11.5,
              height: 1.5,
              color: palette.sidebarMuted,
            ),
          ),
          const SizedBox(height: 24),
          _field(
            controller: _accountCtrl,
            focusNode: _accountFocus,
            hint: '请输入账号（学号或姓名）',
            icon: Icons.person_outline_rounded,
            action: TextInputAction.next,
            onSubmitted: (_) => _passwordFocus.requestFocus(),
          ),
          const SizedBox(height: 12),
          _field(
            controller: _passwordCtrl,
            focusNode: _passwordFocus,
            hint: '请输入密码',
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
                size: 18,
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
          const SizedBox(height: 20),
          SizedBox(
            height: 50,
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: palette.brandGradient,
                  begin: Alignment.centerLeft,
                  end: Alignment.centerRight,
                ),
                borderRadius: BorderRadius.circular(14),
                boxShadow: [
                  BoxShadow(
                    color: palette.heroShadow.withValues(alpha: 0.26),
                    blurRadius: 18,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: _submit,
                  child: const Center(
                    child: Text(
                      '登 录',
                      style: TextStyle(
                        fontSize: 15,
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
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.fromLTRB(11, 7, 4, 7),
            decoration: BoxDecoration(
              color: palette.fieldFill,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: palette.sidebarBorder),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.info_outline_rounded,
                  size: 14,
                  color: palette.sidebarGlowPrimary,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    '演示账号 ${AuthProvider.demoAccount} / '
                    '${AuthProvider.demoPassword}',
                    style: TextStyle(
                      fontSize: 10.5,
                      height: 1.4,
                      color: palette.navInactiveLabel,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: _fillDemo,
                  style: TextButton.styleFrom(
                    foregroundColor: palette.sidebarGlowPrimary,
                    padding: const EdgeInsets.symmetric(horizontal: 7),
                    minimumSize: const Size(0, 26),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  child: const Text(
                    '一键填入',
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Text(
            'v${AppInfo.version} · ${AppInfo.college}',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 9.5, color: palette.sidebarMuted),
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
      height: 46,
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
            borderRadius: BorderRadius.circular(11),
            borderSide: BorderSide(color: palette.sidebarBorder),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(11),
            borderSide: BorderSide(color: scheme.primary, width: 1.3),
          ),
        ),
      ),
    );
  }
}

/// 壳内左侧品牌区：直接铺在 hero 渐变上，不再单独套卡片。
class _BrandCopy extends StatelessWidget {
  const _BrandCopy({this.compact = false});

  final bool compact;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.center,
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.82),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: Colors.white.withValues(alpha: 0.95)),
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
                AppInfo.className,
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  color: palette.sidebarTitle,
                ),
              ),
            ],
          ),
        ),
        SizedBox(height: compact ? 14 : 24),
        Text(
          '把每一次成绩，\n变成看得见的成长',
          style: TextStyle(
            fontSize: compact ? 25 : 36,
            height: 1.3,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.6,
            color: palette.sidebarTitle,
          ),
        ),
        SizedBox(height: compact ? 8 : 14),
        Text(
          '学生成绩管理系统 · 9 个教学班 · 432 名学生\n'
          '成绩录入、统计分析、智能预警与成绩单导出',
          style: TextStyle(
            fontSize: compact ? 11.5 : 12.5,
            height: 1.8,
            color: palette.navInactiveLabel,
          ),
        ),
        if (!compact) ...[
          const SizedBox(height: 28),
          Text(
            '${AppInfo.college}　指导教师 ${AppInfo.teacher}\n'
            '${AppInfo.developer}（${AppInfo.studentNo}）',
            style: TextStyle(
              fontSize: 10,
              height: 1.7,
              color: palette.sidebarMuted,
            ),
          ),
        ],
      ],
    );
  }
}
