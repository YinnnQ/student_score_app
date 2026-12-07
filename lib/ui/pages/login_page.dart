import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/app_info.dart';
import '../../providers/auth_provider.dart';

/// 登录页。
///
/// 结构按参考稿 `Detection_vue/src/views/login/index.vue` 逐块转换：
/// auth-page（渐变 + 网格 + 扫描环 + 信号线）
///   └ auth-shell（30 圆角外壳，左 1.15fr / 右 430px）
///       ├ mission-panel（蓝色渐变、品牌胶囊、眉标、大标题、说明、雷达玻璃卡、三条编号磁贴）
///       └ login-box（白卡 24 圆角，标签、标题、两个输入框、渐变按钮、底部链接）
class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  // 参考稿取色
  static const Color cPageA = Color(0xFFF8FBFF);
  static const Color cPageB = Color(0xFFEFF6FF);
  static const Color cPageC = Color(0xFFF5FAFF);
  static const Color cShell = Color(0xFFE3ECF8);
  static const Color cBlueA = Color(0xFF3D57B3);
  static const Color cBlueB = Color(0xFF3E78CB);
  static const Color cBlueC = Color(0xFF389CC3);
  static const Color cInk = Color(0xFF193E68);
  static const Color cInkSoft = Color(0xFF71859C);
  static const Color cCardBorder = Color(0xFFD5E3F1);
  static const Color cTagBg = Color(0xFFE3EFFC);
  static const Color cTagBorder = Color(0xFFC9DDF5);
  static const Color cTagText = Color(0xFF286DBD);
  static const Color cFieldBg = Color(0xFFF4F8FC);
  static const Color cFieldBorder = Color(0xFFCFDEED);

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
            colors: [cPageA, cPageB, cPageC],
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
                  padding: EdgeInsets.symmetric(
                    horizontal: wide ? 42 : 16,
                    vertical: 28,
                  ),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: wide ? 1060 : 420),
                    child: wide ? _shell() : _mobileShell(),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // auth-shell
  BoxDecoration _shellDecoration() => BoxDecoration(
    color: cShell,
    borderRadius: BorderRadius.circular(30),
    border: Border.all(color: Colors.white.withValues(alpha: 0.96)),
    boxShadow: [
      BoxShadow(
        color: const Color(0xFF2D5087).withValues(alpha: 0.22),
        blurRadius: 80,
        offset: const Offset(0, 30),
      ),
      BoxShadow(
        color: const Color(0xFF4C75A7).withValues(alpha: 0.08),
        blurRadius: 16,
        offset: const Offset(0, 4),
      ),
    ],
  );

  Widget _shell() {
    return Container(
      height: 620,
      decoration: _shellDecoration(),
      clipBehavior: Clip.antiAlias,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Expanded(flex: 115, child: _MissionPanel()),
          SizedBox(width: 430, child: Center(child: _loginBox())),
        ],
      ),
    );
  }

  Widget _mobileShell() {
    return Container(
      decoration: _shellDecoration(),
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

  // login-box
  Widget _loginBox({bool compact = false}) {
    return Container(
      margin: EdgeInsets.all(compact ? 12 : 30),
      padding: EdgeInsets.fromLTRB(
        compact ? 22 : 34,
        compact ? 22 : 34,
        compact ? 22 : 34,
        compact ? 20 : 28,
      ),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: cCardBorder),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF2D5586).withValues(alpha: 0.19),
            blurRadius: 50,
            offset: const Offset(0, 22),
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
              height: 26,
              padding: const EdgeInsets.symmetric(horizontal: 11),
              decoration: BoxDecoration(
                color: cTagBg,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: cTagBorder),
              ),
              child: Center(
                widthFactor: 1,
                child: Text(
                  'TEACHER  ACCESS',
                  style: const TextStyle(
                    fontSize: 9.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.1,
                    color: cTagText,
                    height: 1.1,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 18),
          // .title h2 / p
          const Text(
            '欢迎回来',
            style: TextStyle(
              fontSize: 28,
              height: 1.15,
              letterSpacing: -0.5,
              fontWeight: FontWeight.w800,
              color: cInk,
            ),
          ),
          const SizedBox(height: 7),
          Text(
            '登录教师工作台 · ${AppInfo.className}',
            style: const TextStyle(fontSize: 12, height: 1.5, color: cInkSoft),
          ),
          const SizedBox(height: 22),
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
                color: const Color(0xFF4E88CE),
              ),
              onPressed: () => setState(() => _obscure = !_obscure),
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 9),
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
          const SizedBox(height: 20),
          // .login-btn
          SizedBox(
            height: 54,
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [cBlueA, cBlueB, cBlueC],
                  stops: [0, 0.46, 1],
                ),
                borderRadius: BorderRadius.circular(15),
                boxShadow: [
                  BoxShadow(
                    color: cBlueA.withValues(alpha: 0.25),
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
          const SizedBox(height: 18),
          // .options（替换为演示账号提示）
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                '演示账号 ${AuthProvider.demoAccount} / ${AuthProvider.demoPassword}',
                style: const TextStyle(fontSize: 10.5, color: Color(0xFF6C86A6)),
              ),
              const SizedBox(width: 10),
              Container(width: 1, height: 12, color: cCardBorder),
              const SizedBox(width: 10),
              InkWell(
                onTap: _fillDemo,
                child: const Text(
                  '一键填入',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF397FD2),
                  ),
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
    return SizedBox(
      height: 50,
      child: TextField(
        controller: controller,
        focusNode: focusNode,
        obscureText: obscure,
        textInputAction: action,
        onSubmitted: onSubmitted,
        style: const TextStyle(fontSize: 13, color: cInk),
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: const TextStyle(fontSize: 12.5, color: cInkSoft),
          prefixIcon: Icon(icon, size: 18, color: const Color(0xFF4E88CE)),
          suffixIcon: suffix,
          filled: true,
          fillColor: cFieldBg,
          isDense: true,
          contentPadding: const EdgeInsets.symmetric(vertical: 14),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(15),
            borderSide: const BorderSide(color: cFieldBorder),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(15),
            borderSide: const BorderSide(color: Color(0xFF6EA8E9), width: 1.4),
          ),
        ),
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// mission-panel
// -----------------------------------------------------------------------------
class _MissionPanel extends StatelessWidget {
  const _MissionPanel({this.compact = false});

  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.fromLTRB(
        compact ? 22 : 46,
        compact ? 22 : 42,
        compact ? 22 : 46,
        compact ? 20 : 36,
      ),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF3D57B3), Color(0xFF3E78CB), Color(0xFF389CC3)],
          stops: [0, 0.46, 1],
        ),
      ),
      child: Stack(
        children: [
          // 参考稿 ::after —— 斜置的圆角方框描边
          Positioned(
            right: compact ? -60 : 10,
            top: compact ? 10 : 30,
            child: Transform.rotate(
              angle: 0.17,
              child: Container(
                width: compact ? 150 : 230,
                height: compact ? 150 : 230,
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
            padding: const EdgeInsets.fromLTRB(7, 6, 15, 6),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: Colors.white.withValues(alpha: 0.26)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 26,
                  height: 26,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(
                    Icons.school_rounded,
                    size: 16,
                    color: Color(0xFF3E78CB),
                  ),
                ),
                const SizedBox(width: 9),
                const Text(
                  '学生成绩管理系统',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                    letterSpacing: 0.2,
                  ),
                ),
              ],
            ),
          ),
          SizedBox(height: compact ? 16 : 40),
          // .eyebrow
          const Text(
            'FLUTTER · PROVIDER · SQLITE',
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w800,
              letterSpacing: 2.4,
              color: Color(0xFFD7F3FF),
            ),
          ),
          SizedBox(height: compact ? 10 : 14),
          // h1
          Text(
            '学生成绩管理系统',
            style: TextStyle(
              fontSize: compact ? 24 : 42,
              height: 1.15,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.8,
              color: Colors.white,
            ),
          ),
          SizedBox(height: compact ? 8 : 16),
          // .mission-text
          Text(
            '面向 9 个教学班与 432 名学生，快速录入学业成绩\n并沉淀分析、预警与成绩单记录。',
            style: TextStyle(
              fontSize: compact ? 11 : 13,
              height: 1.8,
              color: Colors.white.withValues(alpha: 0.84),
            ),
          ),
          SizedBox(height: compact ? 14 : 26),
          // .radar-panel
          Container(
            padding: EdgeInsets.all(compact ? 14 : 18),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: Colors.white.withValues(alpha: 0.28)),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF1A4080).withValues(alpha: 0.17),
                  blurRadius: 30,
                  offset: const Offset(0, 14),
                ),
              ],
            ),
            child: Row(
              children: [
                SizedBox(
                  width: compact ? 64 : 84,
                  height: compact ? 64 : 84,
                  child: CustomPaint(painter: _RadarPainter()),
                ),
                SizedBox(width: compact ? 14 : 20),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '成绩工作台',
                        style: TextStyle(
                          fontSize: compact ? 13 : 16,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '成绩录入 / 统计分析 / 智能预警',
                        style: TextStyle(
                          fontSize: compact ? 9.5 : 11,
                          height: 1.6,
                          color: Colors.white.withValues(alpha: 0.76),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          SizedBox(height: compact ? 14 : 26),
          // .status-list
          Row(
            children: [
              _tile('01', '成绩录入'),
              const SizedBox(width: 12),
              _tile('02', '统计分析'),
              const SizedBox(width: 12),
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
      padding: EdgeInsets.all(compact ? 10 : 14),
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
              fontSize: 11,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.8,
              color: Color(0xFFC8F4FF),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            label,
            style: TextStyle(
              fontSize: compact ? 10 : 12,
              height: 1.3,
              fontWeight: FontWeight.w600,
              color: Colors.white.withValues(alpha: 0.92),
            ),
          ),
        ],
      ),
    ),
  );
}

/// .radar-ring：两层虚线圆 + 中心发光点 + 一条扫描扇形。
class _RadarPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final r1 = size.width / 2 - 2;
    final r2 = size.width / 2 - 14;
    final r3 = size.width / 2 - 26;

    final sweep = Paint()
      ..shader = SweepGradient(
        startAngle: 0,
        endAngle: math.pi * 2,
        colors: [
          Colors.white.withValues(alpha: 0.0),
          const Color(0xFF8CF4FF).withValues(alpha: 0.55),
          Colors.white.withValues(alpha: 0.0),
        ],
      ).createShader(Rect.fromCircle(center: center, radius: r1));
    canvas.drawCircle(center, r1, sweep);

    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = Colors.white.withValues(alpha: 0.32);
    canvas.drawCircle(center, r2, ring);
    canvas.drawCircle(center, r3, ring);

    final core = Paint()..color = const Color(0xFF8CF4FF);
    canvas.drawCircle(center, 3.2, core);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// 页面装饰：52px 网格（右上渐隐）+ 左下同心扫描环 + 斜向信号线。
class _PageDecorPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    // 网格
    final grid = Paint()
      ..color = const Color(0xFF476EA0).withValues(alpha: 0.05)
      ..strokeWidth = 1;
    const step = 52.0;
    for (var x = 0.0; x < size.width; x += step) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), grid);
    }
    for (var y = 0.0; y < size.height; y += step) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
    }

    // 左下扫描环
    final center = Offset(size.width * 0.02, size.height * 1.02);
    for (var r = 60.0; r < 560; r += 34) {
      final ring = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = const Color(0xFF60A5FA).withValues(alpha: 0.085);
      canvas.drawCircle(center, r, ring);
    }

    // 斜向信号线
    final line = Paint()
      ..strokeWidth = 1
      ..shader = LinearGradient(
        colors: [
          const Color(0xFF60A5FA).withValues(alpha: 0),
          const Color(0xFF60A5FA).withValues(alpha: 0.20),
          const Color(0xFF60A5FA).withValues(alpha: 0),
        ],
      ).createShader(Rect.fromLTWH(0, size.height * 0.2, size.width, 1));
    canvas.drawLine(
      Offset(size.width * 0.5, size.height * 0.24),
      Offset(size.width * 1.02, size.height * 0.02),
      line,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
