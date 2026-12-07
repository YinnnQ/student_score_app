import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/app_info.dart';
import '../../core/app_theme.dart';
import '../../providers/auth_provider.dart';
import '../responsive.dart';
import '../widgets/common.dart';

/// 登录页。
///
/// 直接复用主界面的材质：内容区底色（[AppPalette.shellGradient] + 两处品牌光斑）、
/// 侧栏渐变（[AppPalette.sidebarGradient]）与 [AppCard] 卡片，
/// 因此与默认的「靛蓝色系」在配色、圆角、阴影、字号上完全一致。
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
        child: _LoginBackdrop(
          child: SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: EdgeInsets.symmetric(
                  horizontal: wide ? 36 : 16,
                  vertical: 26,
                ),
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: wide ? 960 : 420),
                  child: SizedBox(
                    height: wide ? 520 : null,
                    child: wide
                        ? Row(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              const Expanded(child: _BrandPanel()),
                              const SizedBox(width: 18),
                              SizedBox(width: 372, child: _buildLoginCard()),
                            ],
                          )
                        : _buildLoginCard(compact: true),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // 登录卡（直接使用主界面的 AppCard 材质）
  // ---------------------------------------------------------------------------
  Widget _buildLoginCard({bool compact = false}) {
    final scheme = Theme.of(context).colorScheme;
    final palette = context.palette;

    return AppCard(
      radius: 22,
      padding: EdgeInsets.fromLTRB(
        compact ? 20 : 28,
        compact ? 22 : 30,
        compact ? 20 : 28,
        compact ? 20 : 26,
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (compact) ...[
            Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: palette.brandGradient,
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: const Icon(
                    Icons.school_rounded,
                    color: Colors.white,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 10),
                const Expanded(
                  child: Text(
                    AppInfo.appName,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      height: 1.2,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
          ],
          Row(
            children: [
              Icon(
                Icons.lock_outline_rounded,
                size: 17,
                color: palette.sidebarGlowPrimary,
              ),
              const SizedBox(width: 7),
              Text(
                '教师登录',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.3,
                  color: palette.sidebarGlowPrimary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          const Text(
            '欢迎回来',
            style: TextStyle(
              fontSize: 26,
              height: 1.2,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.3,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            '登录后进入 ${AppInfo.className} 的成绩工作台',
            style: TextStyle(
              fontSize: 12,
              height: 1.5,
              color: palette.sidebarMuted,
            ),
          ),
          const SizedBox(height: 22),
          _field(
            controller: _accountCtrl,
            focusNode: _accountFocus,
            hint: '账号（学号或姓名）',
            icon: Icons.person_outline_rounded,
            action: TextInputAction.next,
            onSubmitted: (_) => _passwordFocus.requestFocus(),
          ),
          const SizedBox(height: 11),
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
                size: 18,
              ),
              onPressed: () => setState(() => _obscure = !_obscure),
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                Icon(
                  Icons.error_outline_rounded,
                  size: 15,
                  color: scheme.error,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    _error!,
                    style: TextStyle(fontSize: 11.5, color: scheme.error),
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 18),
          SizedBox(
            height: 46,
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: palette.brandGradient,
                  begin: Alignment.centerLeft,
                  end: Alignment.centerRight,
                ),
                borderRadius: BorderRadius.circular(12),
                boxShadow: [
                  BoxShadow(
                    color: palette.sidebarGlowPrimary.withValues(alpha: 0.28),
                    blurRadius: 16,
                    offset: const Offset(0, 7),
                  ),
                ],
              ),
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: _submit,
                  child: const Center(
                    child: Text(
                      '登 录',
                      style: TextStyle(
                        fontSize: 14.5,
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
          const SizedBox(height: 14),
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
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    minimumSize: const Size(0, 28),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  child: const Text(
                    '一键填入',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Text(
            'v${AppInfo.version} · ${AppInfo.college} · 指导教师 ${AppInfo.teacher}',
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
        style: const TextStyle(fontSize: 13),
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: TextStyle(
            fontSize: 12.5,
            color: palette.sidebarMuted.withValues(alpha: 0.9),
          ),
          prefixIcon: Icon(icon, size: 18, color: palette.sidebarMuted),
          suffixIcon: suffix,
          filled: true,
          fillColor: palette.fieldFill,
          isDense: true,
          contentPadding: const EdgeInsets.symmetric(vertical: 13),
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

// -----------------------------------------------------------------------------
// 左侧品牌面板：复用侧边栏的渐变与描边
// -----------------------------------------------------------------------------
class _BrandPanel extends StatelessWidget {
  const _BrandPanel();

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Container(
      padding: const EdgeInsets.fromLTRB(32, 34, 32, 26),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: palette.sidebarGradient,
        ),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: palette.sidebarBorder),
        boxShadow: [
          BoxShadow(
            color: palette.sidebarShadow.withValues(alpha: 0.10),
            blurRadius: 34,
            offset: const Offset(0, 14),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: palette.brandGradient,
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(12),
                  boxShadow: [
                    BoxShadow(
                      color: palette.sidebarGlowPrimary.withValues(alpha: 0.28),
                      blurRadius: 12,
                      offset: const Offset(0, 5),
                    ),
                  ],
                ),
                child: const Icon(
                  Icons.school_rounded,
                  color: Colors.white,
                  size: 22,
                ),
              ),
              const SizedBox(width: 11),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    AppInfo.appName,
                    style: TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w800,
                      height: 1.2,
                      color: palette.sidebarTitle,
                    ),
                  ),
                  Text(
                    AppInfo.appNameEn,
                    style: TextStyle(
                      fontSize: 8.5,
                      letterSpacing: 0.6,
                      color: palette.sidebarMuted,
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 34),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
            decoration: BoxDecoration(
              color: palette.sidebarGlowPrimary.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              '课程设计 · 单机离线',
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.8,
                color: palette.sidebarGlowPrimary,
              ),
            ),
          ),
          const SizedBox(height: 14),
          Text(
            '把每一次成绩，\n变成看得见的成长',
            style: TextStyle(
              fontSize: 30,
              height: 1.34,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.5,
              color: palette.sidebarTitle,
            ),
          ),
          const SizedBox(height: 14),
          Text(
            '面向 9 个教学班、432 名学生，覆盖成绩录入、\n'
            '统计分析、智能预警与成绩单导出。',
            style: TextStyle(
              fontSize: 12,
              height: 1.8,
              color: palette.sidebarMuted,
            ),
          ),
          const Spacer(),
          Container(height: 1, color: palette.sidebarBorder),
          const SizedBox(height: 12),
          Text(
            '${AppInfo.className} · 指导教师 ${AppInfo.teacher}\n'
            '${AppInfo.developer}（${AppInfo.studentNo}）',
            style: TextStyle(
              fontSize: 10,
              height: 1.7,
              color: palette.sidebarMuted,
            ),
          ),
        ],
      ),
    );
  }
}

/// 与主界面内容区一致的品牌环境光（[AppPalette.shellGlowPrimary] /
/// [AppPalette.shellGlowSecondary]）。
class _LoginBackdrop extends StatelessWidget {
  const _LoginBackdrop({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final isDark = palette.isDark;
    return Stack(
      fit: StackFit.expand,
      children: [
        Positioned(
          top: -210,
          right: -150,
          child: Container(
            width: 560,
            height: 560,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(
                colors: [
                  palette.shellGlowPrimary.withValues(
                    alpha: isDark ? 0.16 : 0.13,
                  ),
                  palette.shellGlowSecondary.withValues(
                    alpha: isDark ? 0.05 : 0.06,
                  ),
                  palette.shellGlowPrimary.withValues(alpha: 0),
                ],
                stops: const [0, 0.58, 1],
              ),
            ),
          ),
        ),
        Positioned(
          bottom: -260,
          left: -120,
          child: Container(
            width: 540,
            height: 540,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(
                colors: [
                  palette.shellGlowSecondary.withValues(
                    alpha: isDark ? 0.10 : 0.11,
                  ),
                  palette.shellGlowPrimary.withValues(
                    alpha: isDark ? 0.04 : 0.045,
                  ),
                  palette.shellGlowSecondary.withValues(alpha: 0),
                ],
                stops: const [0, 0.58, 1],
              ),
            ),
          ),
        ),
        child,
      ],
    );
  }
}
