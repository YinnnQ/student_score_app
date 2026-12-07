import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/app_info.dart';
import '../../core/app_theme.dart';
import '../../providers/auth_provider.dart';

/// 登录页。
///
/// 用色取自首页 hero 卡的 [AppPalette.heroGradient]（浅蓝 → 薄荷 → 暖橙），
/// 但版式保持干净：左侧只有系统名与一句话定位，右侧一张白色登录卡。
/// 不再把整页包成一张大卡，也不放统计数字，避免喧宾夺主。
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
    final wide = width >= 920;

    return Scaffold(
      backgroundColor: palette.scaffold,
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: palette.heroGradient,
            stops: palette.isDark ? null : const [0, 0.42, 0.76, 1],
          ),
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            // 白色薄纱：把渐变压柔，避免角落颜色过重
            Positioned.fill(
              child: ColoredBox(
                color: Colors.white.withValues(
                  alpha: palette.isDark ? 0.0 : 0.22,
                ),
              ),
            ),
            // 左上柔光，让大片浅色不显平
            Positioned(
              top: -180,
              left: -160,
              child: _glow(
                Colors.white.withValues(
                  alpha: palette.isDark ? 0.04 : 0.55,
                ),
                520,
              ),
            ),
            Positioned(
              bottom: -220,
              right: -160,
              child: _glow(
                palette.heroGlow.withValues(
                  alpha: palette.isDark ? 0.10 : 0.10,
                ),
                560,
              ),
            ),
            SafeArea(
              child: Center(
                child: SingleChildScrollView(
                  padding: EdgeInsets.symmetric(
                    horizontal: wide ? 36 : 18,
                    vertical: 28,
                  ),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: wide ? 900 : 400),
                    child: wide
                        ? Row(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              const Expanded(child: _BrandCopy()),
                              const SizedBox(width: 40),
                              SizedBox(width: 352, child: _loginCard()),
                            ],
                          )
                        : Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              const _BrandCopy(compact: true),
                              const SizedBox(height: 22),
                              _loginCard(),
                            ],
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
  // 白色登录卡
  // ---------------------------------------------------------------------------
  Widget _loginCard() {
    final palette = context.palette;
    final scheme = Theme.of(context).colorScheme;

    return Container(
      padding: const EdgeInsets.fromLTRB(26, 26, 26, 22),
      decoration: BoxDecoration(
        color: palette.isDark
            ? scheme.surfaceContainerHigh
            : Colors.white.withValues(alpha: 0.97),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: palette.heroPanelShadow.withValues(
              alpha: palette.isDark ? 0.32 : 0.10,
            ),
            blurRadius: 34,
            offset: const Offset(0, 16),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 34,
                height: 34,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: palette.brandGradient,
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.school_rounded,
                  color: Colors.white,
                  size: 18,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '教师登录',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: palette.sidebarTitle,
                      ),
                    ),
                    Text(
                      AppInfo.className,
                      style: TextStyle(
                        fontSize: 9.5,
                        color: palette.sidebarMuted,
                      ),
                    ),
                  ],
                ),
              ),
              Text(
                'v${AppInfo.version}',
                style: TextStyle(fontSize: 9.5, color: palette.sidebarMuted),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Text(
            '欢迎回来',
            style: TextStyle(
              fontSize: 24,
              height: 1.2,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.3,
              color: palette.sidebarTitle,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            '请使用教师账号登录，数据全部保存在本机',
            style: TextStyle(
              fontSize: 11.5,
              height: 1.5,
              color: palette.sidebarMuted,
            ),
          ),
          const SizedBox(height: 20),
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
                    color: palette.heroShadow.withValues(alpha: 0.26),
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

/// 左侧：系统名 + 一句话定位。直接浮在渐变底上，不再套一层卡片。
class _BrandCopy extends StatelessWidget {
  const _BrandCopy({this.compact = false});

  final bool compact;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.78),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: Colors.white.withValues(alpha: 0.9)),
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
        SizedBox(height: compact ? 14 : 22),
        Text(
          '把每一次成绩，\n变成看得见的成长',
          style: TextStyle(
            fontSize: compact ? 25 : 34,
            height: 1.32,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.5,
            color: palette.sidebarTitle,
          ),
        ),
        SizedBox(height: compact ? 8 : 12),
        Text(
          '学生成绩管理系统 · 9 个教学班 · 432 名学生',
          style: TextStyle(
            fontSize: compact ? 11.5 : 12.5,
            height: 1.7,
            color: palette.navInactiveLabel,
          ),
        ),
        if (!compact) ...[
          const SizedBox(height: 26),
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
