import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/app_info.dart';
import '../../providers/auth_provider.dart';

/// 登录页。
///
/// 配色与卡片层级取自参考稿（Fallen-Detection / views/login/index.vue）：
/// - 页面：浅蓝白渐变 + 细网格 + 左下扫描环 + 斜向信号线
/// - 外壳：30 圆角、白 96% 描边、`#E3ECF8` 底、大投影，左栏深蓝渐变
/// - 左栏：`#3D57B3 → #3E78CB → #389CC3`，白色标题与说明
/// - 右卡：24 圆角纯白、`#D5E3F1` 描边、双层投影
/// - 标签 `#E3EFFC / #C9DDF5 / #286DBD`，输入框 `#F4F8FC / #CFDEED`
class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  // —— 参考稿取色 ——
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
            Positioned.fill(child: CustomPaint(painter: _BackdropPainter())),
            SafeArea(
              child: Center(
                child: SingleChildScrollView(
                  padding: EdgeInsets.symmetric(
                    horizontal: wide ? 40 : 16,
                    vertical: 26,
                  ),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: wide ? 1040 : 400),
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

  BoxDecoration _shellDecoration() => BoxDecoration(
    color: cShell,
    borderRadius: BorderRadius.circular(30),
    border: Border.all(color: Colors.white.withValues(alpha: 0.96)),
    boxShadow: [
      BoxShadow(
        color: const Color(0xFF2D5087).withValues(alpha: 0.22),
        blurRadius: 70,
        offset: const Offset(0, 30),
      ),
      BoxShadow(
        color: const Color(0xFF4C75A7).withValues(alpha: 0.08),
        blurRadius: 16,
        offset: const Offset(0, 4),
      ),
    ],
  );

  Widget _wideShell() {
    return Container(
      height: 604,
      decoration: _shellDecoration(),
      clipBehavior: Clip.antiAlias,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Expanded(child: _BluePanel()),
          Expanded(child: Center(child: _loginCard())),
        ],
      ),
    );
  }

  Widget _narrowShell() {
    return Container(
      decoration: _shellDecoration(),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const _BluePanel(compact: true),
          _loginCard(compact: true),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // 右侧白色登录卡
  // ---------------------------------------------------------------------------
  Widget _loginCard({bool compact = false}) {
    return Container(
      margin: EdgeInsets.all(compact ? 14 : 30),
      padding: EdgeInsets.fromLTRB(
        compact ? 22 : 34,
        compact ? 22 : 32,
        compact ? 22 : 34,
        compact ? 20 : 30,
      ),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: cCardBorder),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF2D5586).withValues(alpha: 0.19),
            blurRadius: 48,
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
        mainAxisAlignment: MainAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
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
              child: const Text(
                'TEACHER  ACCESS',
                style: TextStyle(
                  fontSize: 9.5,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.1,
                  color: cTagText,
                ),
              ),
            ),
          ),
          const SizedBox(height: 18),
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
            style: const TextStyle(
              fontSize: 12,
              height: 1.5,
              color: cInkSoft,
            ),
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
          SizedBox(
            height: 52,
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
                    color: cBlueA.withValues(alpha: 0.28),
                    blurRadius: 22,
                    offset: const Offset(0, 10),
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
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.2,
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
              color: cFieldBg,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: cFieldBorder),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.info_outline_rounded,
                  size: 14,
                  color: cTagText,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    '演示账号 ${AuthProvider.demoAccount} / '
                    '${AuthProvider.demoPassword}',
                    style: const TextStyle(
                      fontSize: 10.5,
                      height: 1.4,
                      color: Color(0xFF4A678B),
                    ),
                  ),
                ),
                TextButton(
                  onPressed: _fillDemo,
                  style: TextButton.styleFrom(
                    foregroundColor: cTagText,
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
            'v${AppInfo.version} · ${AppInfo.college} · 指导教师 ${AppInfo.teacher}',
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 9.5, color: Color(0xFF9AACC4)),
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
      height: 48,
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
          prefixIcon: Icon(
            icon,
            size: 18,
            color: const Color(0xFF4E88CE),
          ),
          suffixIcon: suffix,
          filled: true,
          fillColor: cFieldBg,
          isDense: true,
          contentPadding: const EdgeInsets.symmetric(vertical: 13),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(13),
            borderSide: const BorderSide(color: cFieldBorder),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(13),
            borderSide: const BorderSide(color: Color(0xFF6EA8E9), width: 1.4),
          ),
        ),
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// 左栏：深蓝渐变面板（参考稿 .mission-panel）
// -----------------------------------------------------------------------------
class _BluePanel extends StatelessWidget {
  const _BluePanel({this.compact = false});

  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.fromLTRB(
        compact ? 22 : 48,
        compact ? 22 : 46,
        compact ? 22 : 48,
        compact ? 20 : 40,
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
          Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.fromLTRB(8, 6, 16, 6),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.26),
                  ),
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
              SizedBox(height: compact ? 18 : 44),
              const Text(
                'FLUTTER · PROVIDER · SQLITE',
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 2.4,
                  color: Color(0xFFD7F3FF),
                ),
              ),
              SizedBox(height: compact ? 10 : 16),
              Text(
                '把每一次成绩，\n变成看得见的成长',
                style: TextStyle(
                  fontSize: compact ? 24 : 40,
                  height: 1.24,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.8,
                  color: Colors.white,
                ),
              ),
              SizedBox(height: compact ? 8 : 16),
              Text(
                '面向 9 个教学班、432 名学生，覆盖成绩录入、\n'
                '统计分析、智能预警与成绩单导出。',
                style: TextStyle(
                  fontSize: compact ? 11 : 13,
                  height: 1.8,
                  color: Colors.white.withValues(alpha: 0.84),
                ),
              ),
              SizedBox(height: compact ? 16 : 30),
              Container(
                height: 1,
                color: Colors.white.withValues(alpha: 0.18),
              ),
              const SizedBox(height: 12),
              Text(
                '${AppInfo.className} · 指导教师 ${AppInfo.teacher}\n'
                '${AppInfo.developer}（${AppInfo.studentNo}）',
                style: TextStyle(
                  fontSize: 10,
                  height: 1.7,
                  color: Colors.white.withValues(alpha: 0.8),
                ),
              ),
            ],
          ),
        ],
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
}

/// 页面背景装饰：52px 细网格（左浓右淡）+ 左下扫描环 + 斜向信号线。
class _BackdropPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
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
    final center = Offset(-size.width * 0.05, size.height * 0.96);
    for (var r = 60.0; r < 520; r += 32) {
      final ring = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = const Color(0xFF60A5FA).withValues(alpha: 0.09);
      canvas.drawCircle(center, r, ring);
    }

    // 斜向信号线
    final line = Paint()
      ..strokeWidth = 1
      ..shader = LinearGradient(
        colors: [
          const Color(0xFF60A5FA).withValues(alpha: 0),
          const Color(0xFF60A5FA).withValues(alpha: 0.22),
          const Color(0xFF60A5FA).withValues(alpha: 0),
        ],
      ).createShader(Rect.fromLTWH(0, size.height * 0.2, size.width, 1));
    canvas.drawLine(
      Offset(size.width * 0.48, size.height * 0.24),
      Offset(size.width * 1.02, size.height * 0.03),
      line,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
