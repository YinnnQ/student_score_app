import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/app_info.dart';
import '../../providers/auth_provider.dart';

/// 登录页：按参考稿 `views/login/index.vue` 的 CSS 数值逐条照搬。
///
/// 尺寸/间距/圆角/投影全部取原值（CSS px ≈ Flutter 逻辑像素）：
/// shell 1180×640、左栏 1.15fr、右栏 430、mission-panel padding 54、
/// login-box margin 32 / padding 38、输入框高 54、按钮高 54 …
class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  // —— 原稿色值 ——
  static const Color pageA = Color(0xFFF8FBFF);
  static const Color pageB = Color(0xFFEFF6FF);
  static const Color pageC = Color(0xFFF5FAFF);
  static const Color shellBg = Color(0xFFE3ECF8);
  static const Color blueA = Color(0xFF3D57B3);
  static const Color blueB = Color(0xFF3E78CB);
  static const Color blueC = Color(0xFF389CC3);
  static const Color inkH2 = Color(0xFF193E68);
  static const Color inkP = Color(0xFF71859C);
  static const Color cardBorder = Color(0xFFD5E3F1);
  static const Color tagBg = Color(0xFFE3EFFC);
  static const Color tagBorder = Color(0xFFC9DDF5);
  static const Color tagText = Color(0xFF286DBD);
  static const Color fieldBg = Color(0xFFF4F8FC);
  static const Color fieldBorder = Color(0xFFCFDEED);
  static const Color linkBlue = Color(0xFF397FD2);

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
    final width = MediaQuery.sizeOf(context).width;
    final wide = width >= 1000;

    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [pageA, pageB, pageC],
            stops: [0, 0.48, 1],
          ),
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            Positioned.fill(child: CustomPaint(painter: _PageDecorPainter())),
            SafeArea(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(42),
                  child: wide
                      ? SizedBox(
                          width: 1180,
                          child: ConstrainedBox(
                            constraints:
                                const BoxConstraints(minHeight: 640),
                            child: _shell(),
                          ),
                        )
                      : ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 430),
                          child: _mobileShell(),
                        ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _shell() {
    return Container(
      decoration: BoxDecoration(
        color: shellBg,
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: Colors.white.withValues(alpha: 0.96)),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF2D5087).withValues(alpha: 0.22),
            blurRadius: 85,
            offset: const Offset(0, 30),
          ),
          BoxShadow(
            color: const Color(0xFF4C75A7).withValues(alpha: 0.08),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Expanded(child: _MissionPanel()),
            SizedBox(width: 430, child: Center(child: _loginBox())),
          ],
        ),
      ),
    );
  }

  Widget _mobileShell() {
    return Container(
      decoration: BoxDecoration(
        color: shellBg,
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: Colors.white.withValues(alpha: 0.96)),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF2D5087).withValues(alpha: 0.22),
            blurRadius: 70,
            offset: const Offset(0, 24),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const _MissionPanel(compact: true),
          _loginBox(compact: true),
        ],
      ),
    );
  }

  // login-box：margin 32 / padding 38 / radius 24
  Widget _loginBox({bool compact = false}) {
    return Padding(
      padding: EdgeInsets.all(compact ? 12 : 32),
      child: Container(
        padding: EdgeInsets.fromLTRB(
          compact ? 20 : 38,
          compact ? 20 : 38,
          compact ? 20 : 38,
          compact ? 18 : 30,
        ),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: cardBorder),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF2D5586).withValues(alpha: 0.19),
              blurRadius: 58,
              offset: const Offset(0, 24),
            ),
            BoxShadow(
              color: const Color(0xFF406897).withValues(alpha: 0.06),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // .panel-tag
            Align(
              alignment: Alignment.centerLeft,
              child: Container(
                height: 28,
                padding: const EdgeInsets.symmetric(horizontal: 11),
                decoration: BoxDecoration(
                  color: tagBg,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: tagBorder),
                ),
                child: const Center(
                  widthFactor: 1,
                  child: Text(
                    'TEACHER ACCESS',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.1,
                      height: 1.0,
                      color: tagText,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 18),
            // .title h2
            const Text(
              '欢迎回来',
              style: TextStyle(
                fontSize: 32,
                height: 1.15,
                letterSpacing: -0.8,
                fontWeight: FontWeight.w800,
                color: inkH2,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              '登录教师工作台 · ${AppInfo.className}',
              style: const TextStyle(fontSize: 14, color: inkP),
            ),
            const SizedBox(height: 30),
            _field(
              controller: _accountCtrl,
              focusNode: _accountFocus,
              hint: '请输入账号（学号或姓名）',
              icon: Icons.person_outline_rounded,
              action: TextInputAction.next,
              onSubmitted: (_) => _passwordFocus.requestFocus(),
            ),
            const SizedBox(height: 18),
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
                  color: const Color(0xFF4E88CE),
                ),
                onPressed: () => setState(() => _obscure = !_obscure),
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 10),
              Row(
                children: [
                  const Icon(
                    Icons.error_outline_rounded,
                    size: 14,
                    color: Color(0xFFD14343),
                  ),
                  const SizedBox(width: 5),
                  Expanded(
                    child: Text(
                      _error!,
                      style: const TextStyle(
                        fontSize: 11,
                        color: Color(0xFFD14343),
                      ),
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 24),
            // .login-btn
            SizedBox(
              height: 54,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [blueA, blueB, blueC],
                    stops: [0, 0.46, 1],
                  ),
                  borderRadius: BorderRadius.circular(15),
                  boxShadow: [
                    BoxShadow(
                      color: blueA.withValues(alpha: 0.25),
                      blurRadius: 26,
                      offset: const Offset(0, 12),
                    ),
                  ],
                ),
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(15),
                    onTap: _submit,
                    child: const Center(
                      child: Text(
                        '登 录 系 统',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 24),
            // .options
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  '演示账号 ${AuthProvider.demoAccount}',
                  style: const TextStyle(fontSize: 12, color: Color(0xFF8A9CB2)),
                ),
                const SizedBox(width: 12),
                Container(width: 1, height: 14, color: cardBorder),
                const SizedBox(width: 12),
                InkWell(
                  onTap: _fillDemo,
                  child: const Text(
                    '一键填入',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: linkBlue,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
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
    return Container(
      constraints: const BoxConstraints(minHeight: 54),
      decoration: BoxDecoration(
        color: fieldBg,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: fieldBorder),
      ),
      child: TextField(
        controller: controller,
        focusNode: focusNode,
        obscureText: obscure,
        textInputAction: action,
        onSubmitted: onSubmitted,
        style: const TextStyle(fontSize: 14, color: Color(0xFF1B406B)),
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: const TextStyle(fontSize: 14, color: Color(0xFF9FB0C4)),
          prefixIcon: Icon(icon, size: 18, color: const Color(0xFF4E88CE)),
          suffixIcon: suffix,
          border: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 17,
          ),
        ),
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// mission-panel：padding 54 / 三段蓝渐变 + 两处径向光
// -----------------------------------------------------------------------------
class _MissionPanel extends StatelessWidget {
  const _MissionPanel({this.compact = false});

  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.all(compact ? 22 : 54),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment(-0.83, -1),
          end: Alignment(0.83, 1),
          colors: [Color(0xFF3D57B3), Color(0xFF3E78CB), Color(0xFF389CC3)],
          stops: [0, 0.46, 1],
        ),
      ),
      child: Stack(
        children: [
          // 参考稿 ::after 的斜置圆角框
          if (!compact)
            Positioned(
              right: -30,
              top: 40,
              child: Transform.rotate(
                angle: 0.175,
                child: Container(
                  width: 320,
                  height: 320,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(38),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.18),
                    ),
                  ),
                ),
              ),
            ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              // .brand-row
              Container(
                padding: const EdgeInsets.fromLTRB(10, 10, 15, 10),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.26),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF204885).withValues(alpha: 0.12),
                      blurRadius: 24,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 28,
                      height: 28,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(9),
                      ),
                      child: const Icon(
                        Icons.local_florist_rounded,
                        size: 17,
                        color: Color(0xFF3E78CB),
                      ),
                    ),
                    const SizedBox(width: 12),
                    const Text(
                      '学生成绩管理系统',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(height: compact ? 16 : 52),
              const Text(
                'FLUTTER · PROVIDER · SQLITE',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.8,
                  color: Color(0xFFD7F3FF),
                ),
              ),
              SizedBox(height: compact ? 10 : 12),
              Text(
                '学生成绩管理系统',
                style: TextStyle(
                  fontSize: compact ? 24 : 56,
                  height: 1.08,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -2,
                  color: Colors.white,
                ),
              ),
              SizedBox(height: compact ? 8 : 22),
              Text(
                '面向 9 个教学班与 432 名学生，快速录入学业成绩\n并沉淀分析、预警与成绩单记录。',
                style: TextStyle(
                  fontSize: compact ? 11 : 16,
                  height: 1.8,
                  color: Colors.white.withValues(alpha: 0.82),
                ),
              ),
              SizedBox(height: compact ? 14 : 34),
              // .radar-panel
              Container(
                padding: EdgeInsets.symmetric(
                  horizontal: compact ? 14 : 24,
                  vertical: compact ? 12 : 20,
                ),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.28),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF1A4080).withValues(alpha: 0.17),
                      blurRadius: 38,
                      offset: const Offset(0, 18),
                    ),
                  ],
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      width: compact ? 62 : 132,
                      height: compact ? 62 : 132,
                      child: CustomPaint(painter: _RadarPainter()),
                    ),
                    SizedBox(width: compact ? 14 : 24),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '成绩工作台',
                          style: TextStyle(
                            fontSize: compact ? 13 : 18,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          '成绩录入 / 统计分析 / 智能预警',
                          style: TextStyle(
                            fontSize: compact ? 9.5 : 12,
                            height: 1.6,
                            color: Colors.white.withValues(alpha: 0.74),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              SizedBox(height: compact ? 14 : 36),
              // .status-list
              Row(
                children: [
                  _tile('01', '成绩录入'),
                  const SizedBox(width: 14),
                  _tile('02', '统计分析'),
                  const SizedBox(width: 14),
                  _tile('03', '成绩单导出'),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _tile(String index, String label) => Expanded(
    child: Container(
      padding: EdgeInsets.all(compact ? 10 : 16),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.13),
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: Colors.white.withValues(alpha: 0.22)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            index,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.9,
              color: Color(0xFFC8F4FF),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            label,
            style: TextStyle(
              fontSize: compact ? 10 : 14,
              height: 1.2,
              fontWeight: FontWeight.w600,
              color: Colors.white.withValues(alpha: 0.9),
            ),
          ),
        ],
      ),
    ),
  );
}

/// .radar-ring：132×132，conic 扫描 + 三层圆环 + 中心点。
class _RadarPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 2;

    final base = Paint()
      ..shader = RadialGradient(
        colors: [
          Colors.white.withValues(alpha: 0.22),
          Colors.white.withValues(alpha: 0.06),
        ],
      ).createShader(Rect.fromCircle(center: c, radius: r));
    canvas.drawCircle(c, r, base);

    final sweep = Paint()
      ..shader = SweepGradient(
        startAngle: 0,
        endAngle: math.pi * 2,
        colors: [
          Colors.white.withValues(alpha: 0.06),
          const Color(0xFF8CF4FF).withValues(alpha: 0.72),
          Colors.white.withValues(alpha: 0.18),
          Colors.white.withValues(alpha: 0.06),
        ],
        stops: const [0, 0.25, 0.5, 1],
      ).createShader(Rect.fromCircle(center: c, radius: r));
    canvas.drawCircle(c, r, sweep);

    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = Colors.white.withValues(alpha: 0.30);
    canvas.drawCircle(c, r * 0.74, ring);
    canvas.drawCircle(c, r * 0.46, ring);

    final core = Paint()..color = const Color(0xFF8CF4FF);
    canvas.drawCircle(c, r * 0.13, core);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// 页面装饰：52px 网格 + 左下同心扫描环 + 斜向信号线。
class _PageDecorPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final grid = Paint()
      ..color = const Color(0xFF476EA0).withValues(alpha: 0.035)
      ..strokeWidth = 1;
    const step = 52.0;
    for (var x = 0.0; x < size.width; x += step) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), grid);
    }
    for (var y = 0.0; y < size.height; y += step) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
    }

    final center = Offset(-size.width * 0.11, size.height * 1.15);
    for (var rr = 80.0; rr < 520; rr += 30) {
      final ring = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = const Color(0xFF60A5FA).withValues(alpha: 0.11);
      canvas.drawCircle(center, rr, ring);
    }

    final line = Paint()
      ..strokeWidth = 1
      ..shader = LinearGradient(
        colors: [
          const Color(0xFF60A5FA).withValues(alpha: 0),
          const Color(0xFF60A5FA).withValues(alpha: 0.34),
          const Color(0xFF60A5FA).withValues(alpha: 0),
        ],
      ).createShader(Rect.fromLTWH(0, 0, size.width, 1));
    canvas.drawLine(
      Offset(size.width * 0.55, size.height * 0.26),
      Offset(size.width * 1.02, size.height * 0.04),
      line,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
