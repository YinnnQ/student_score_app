import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/app_info.dart';
import '../../providers/auth_provider.dart';

/// 登录页。
///
/// 视觉语言参考「控制台 / 数据工作台」风格：
/// 浅蓝渐变底 + 细网格 + 旋转扫描环，左侧深蓝渐变品牌面板，
/// 右侧白色登录卡（54dp 输入框、渐变大按钮）。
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

  // 参考稿配色（登录页固定使用，不随应用明暗模式变化）
  static const _bgTop = Color(0xFFF8FBFF);
  static const _bgMid = Color(0xFFEFF6FF);
  static const _bgBottom = Color(0xFFF5FAFF);
  static const _shellBg = Color(0xFFE3ECF8);
  static const _ink = Color(0xFF173B65);
  static const _inkStrong = Color(0xFF193E68);
  static const _inkSoft = Color(0xFF71859C);
  static const _brandA = Color(0xFF3D57B3);
  static const _brandB = Color(0xFF3E78CB);
  static const _brandC = Color(0xFF389CC3);
  static const _fieldBg = Color(0xFFF4F8FC);
  static const _fieldBorder = Color(0xFFCFDEED);
  static const _fieldIcon = Color(0xFF4E88CE);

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
            colors: [_bgTop, _bgMid, _bgBottom],
          ),
        ),
        child: Stack(
          children: [
            // 背景网格 + 光斑 + 扫描环
            Positioned.fill(child: CustomPaint(painter: _BackdropPainter())),
            SafeArea(
              child: Center(
                child: SingleChildScrollView(
                  padding: EdgeInsets.symmetric(
                    horizontal: wide ? 42 : 18,
                    vertical: 32,
                  ),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: wide ? 1180 : 430),
                    child: Container(
                      height: wide ? 690 : null,
                      clipBehavior: Clip.antiAlias,
                      decoration: BoxDecoration(
                        color: _shellBg,
                        borderRadius: BorderRadius.circular(wide ? 30 : 24),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.96),
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFF2D5087).withValues(alpha: 0.22),
                            blurRadius: 60,
                            offset: const Offset(0, 26),
                          ),
                        ],
                      ),
                      child: wide
                          ? Row(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                const Expanded(flex: 115, child: _MissionPanel()),
                                SizedBox(width: 430, child: _buildLoginBox()),
                              ],
                            )
                          : _buildLoginBox(compact: true),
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

  // ---------------------------------------------------------------------------
  // 右侧登录卡
  // ---------------------------------------------------------------------------
  Widget _buildLoginBox({bool compact = false}) {
    return Container(
      color: const Color(0xFFF9FBFF),
      padding: EdgeInsets.fromLTRB(
        compact ? 22 : 42,
        compact ? 26 : 54,
        compact ? 22 : 42,
        compact ? 22 : 40,
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (compact) ...[
            Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [_brandA, _brandB, _brandC],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.school_rounded,
                    color: Colors.white,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Text(
                    AppInfo.appName,
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      color: _inkStrong,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),
          ],
          Align(
            alignment: Alignment.centerLeft,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: const Color(0xFFC9DDF5)),
                color: const Color(0xFFEFF6FF),
              ),
              child: const Text(
                'TEACHER ACCESS',
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.6,
                  color: Color(0xFF286DBD),
                ),
              ),
            ),
          ),
          const SizedBox(height: 18),
          const Text(
            '欢迎回来',
            style: TextStyle(
              fontSize: 30,
              height: 1.15,
              letterSpacing: -0.6,
              fontWeight: FontWeight.w800,
              color: _inkStrong,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            '登录教师工作台，数据全部保存在本机',
            style: TextStyle(fontSize: 13.5, color: _inkSoft),
          ),
          const SizedBox(height: 26),
          _field(
            controller: _accountCtrl,
            focusNode: _accountFocus,
            hint: '请输入账号（学号或姓名）',
            icon: Icons.person_outline_rounded,
            action: TextInputAction.next,
            onSubmitted: (_) => _passwordFocus.requestFocus(),
          ),
          const SizedBox(height: 14),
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
                color: _fieldIcon,
              ),
              onPressed: () => setState(() => _obscure = !_obscure),
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                const Icon(
                  Icons.error_outline_rounded,
                  size: 15,
                  color: Color(0xFFD14343),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    _error!,
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: Color(0xFFD14343),
                    ),
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 22),
          _loginButton(),
          const SizedBox(height: 18),
          Container(
            padding: const EdgeInsets.fromLTRB(12, 9, 8, 9),
            decoration: BoxDecoration(
              color: const Color(0xFFEFF6FF),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFD6E6F8)),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.info_outline_rounded,
                  size: 15,
                  color: Color(0xFF397FD2),
                ),
                const SizedBox(width: 7),
                Expanded(
                  child: Text(
                    '演示账号 ${AuthProvider.demoAccount} / '
                    '${AuthProvider.demoPassword}',
                    style: const TextStyle(
                      fontSize: 11,
                      height: 1.4,
                      color: Color(0xFF5A7595),
                    ),
                  ),
                ),
                TextButton(
                  onPressed: _fillDemo,
                  style: TextButton.styleFrom(
                    foregroundColor: const Color(0xFF397FD2),
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    minimumSize: const Size(0, 30),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  child: const Text(
                    '一键填入',
                    style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          Text(
            'v${AppInfo.version} · ${AppInfo.college} · 指导教师 ${AppInfo.teacher}',
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 10, color: Color(0xFF93A6BC)),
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
      height: 54,
      child: TextField(
        controller: controller,
        focusNode: focusNode,
        obscureText: obscure,
        textInputAction: action,
        onSubmitted: onSubmitted,
        style: const TextStyle(fontSize: 13.5, color: _ink),
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: const TextStyle(fontSize: 13, color: Color(0xFF9AAABD)),
          prefixIcon: Icon(icon, size: 19, color: _fieldIcon),
          suffixIcon: suffix,
          filled: true,
          fillColor: _fieldBg,
          isDense: true,
          contentPadding: const EdgeInsets.symmetric(vertical: 16),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(15),
            borderSide: const BorderSide(color: _fieldBorder),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(15),
            borderSide: const BorderSide(color: Color(0xFF6EA8E9), width: 1.4),
          ),
        ),
      ),
    );
  }

  Widget _loginButton() {
    return SizedBox(
      height: 54,
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [_brandA, _brandB, _brandC],
            stops: [0, 0.46, 1],
          ),
          borderRadius: BorderRadius.circular(15),
          boxShadow: [
            BoxShadow(
              color: _brandA.withValues(alpha: 0.28),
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
                  fontSize: 15.5,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 2,
                  color: Colors.white,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// 左侧品牌面板
// -----------------------------------------------------------------------------
class _MissionPanel extends StatelessWidget {
  const _MissionPanel();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(46, 40, 46, 34),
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
          // 右上柔光 / 左下柔光
          Positioned(
            top: -90,
            right: -70,
            child: _glow(const Color(0x7D7DEEFF), 320),
          ),
          Positioned(
            bottom: -110,
            left: -80,
            child: _glow(const Color(0x40979EFF), 300),
          ),
          // 右下装饰圆环
          Positioned(
            right: -150,
            bottom: -190,
            child: Container(
              width: 440,
              height: 440,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withValues(alpha: 0.03),
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.13),
                ),
              ),
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 品牌胶囊
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 9,
                ),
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
                        color: Colors.white.withValues(alpha: 0.9),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Icon(
                        Icons.school_rounded,
                        size: 16,
                        color: Color(0xFF3E78CB),
                      ),
                    ),
                    const SizedBox(width: 10),
                    const Text(
                      '学生成绩管理系统',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                        letterSpacing: 0.2,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 46),
              const Text(
                'FLUTTER · PROVIDER · SQLITE',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 2.2,
                  color: Color(0xFFD7F3FF),
                ),
              ),
              const SizedBox(height: 14),
              const Text(
                '学生成绩\n管理系统',
                style: TextStyle(
                  fontSize: 50,
                  height: 1.08,
                  letterSpacing: -1.4,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 20),
              Text(
                '面向 9 个教学班、432 名学生，把每一次考试\n'
                '变成看得见的成长轨迹。',
                style: TextStyle(
                  fontSize: 14.5,
                  height: 1.8,
                  color: Colors.white.withValues(alpha: 0.84),
                ),
              ),
              const SizedBox(height: 30),
              _dataPanel(),
              const SizedBox(height: 26),
              _stepList(),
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

  /// 雷达式数据卡：同心圆环 + 中心平均分。
  Widget _dataPanel() {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 18, 22, 18),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: Colors.white.withValues(alpha: 0.28)),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 104,
            height: 104,
            child: Stack(
              alignment: Alignment.center,
              children: [
                CustomPaint(
                  size: const Size(104, 104),
                  painter: _RadarPainter(),
                ),
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text(
                      '84.12',
                      style: TextStyle(
                        fontSize: 21,
                        height: 1.1,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                    Text(
                      '班级均分',
                      style: TextStyle(
                        fontSize: 9,
                        height: 1.4,
                        color: Colors.white.withValues(alpha: 0.8),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 20),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  '班级实时概览',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '及格率 97.9% · 优秀率 29.2%',
                  style: TextStyle(
                    fontSize: 10.5,
                    height: 1.5,
                    color: Colors.white.withValues(alpha: 0.82),
                  ),
                ),
                Text(
                  '48 人 · 8 门课程 · 3 场考试',
                  style: TextStyle(
                    fontSize: 10.5,
                    height: 1.5,
                    color: Colors.white.withValues(alpha: 0.7),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _stepList() {
    const items = [
      ('01', '数据概览', '人数、均分、及格率与分数段'),
      ('02', '智能分析', '趋势预测 · 学业预警 · 短板诊断'),
      ('03', '成绩单导出', 'A4 预览，支持 PDF / PNG'),
    ];
    return Column(
      children: [
        for (final item in items)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.$1,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1,
                    color: Colors.white.withValues(alpha: 0.55),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.$2,
                        style: const TextStyle(
                          fontSize: 12.5,
                          height: 1.3,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                      Text(
                        item.$3,
                        style: TextStyle(
                          fontSize: 10,
                          height: 1.5,
                          color: Colors.white.withValues(alpha: 0.68),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// 背景：细网格 + 光斑 + 左下角旋转扫描环 + 斜向信号线。
class _BackdropPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    // 网格
    final grid = Paint()
      ..color = const Color(0xFF476EA0).withValues(alpha: 0.055)
      ..strokeWidth = 1;
    const step = 52.0;
    for (var x = 0.0; x < size.width; x += step) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), grid);
    }
    for (var y = 0.0; y < size.height; y += step) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
    }

    // 左上 / 右上 / 右下 光斑
    void glow(Offset center, double radius, Color color) {
      final paint = Paint()
        ..shader = RadialGradient(
          colors: [color, color.withValues(alpha: 0)],
        ).createShader(Rect.fromCircle(center: center, radius: radius));
      canvas.drawCircle(center, radius, paint);
    }

    glow(
      Offset(size.width * 0.12, size.height * 0.12),
      size.width * 0.30,
      const Color(0xFF93C5FD).withValues(alpha: 0.34),
    );
    glow(
      Offset(size.width * 0.88, size.height * 0.18),
      size.width * 0.26,
      const Color(0xFFA5F3FC).withValues(alpha: 0.30),
    );
    glow(
      Offset(size.width * 0.78, size.height * 0.94),
      size.width * 0.28,
      const Color(0xFFC7D2FE).withValues(alpha: 0.28),
    );

    // 左下扫描环（同心圆）
    final center = Offset(-size.width * 0.06, size.height * 0.94);
    for (var r = 40.0; r < 520; r += 30) {
      final ring = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = const Color(0xFF60A5FA).withValues(alpha: 0.10);
      canvas.drawCircle(center, r, ring);
    }
    final sweep = Paint()
      ..shader = SweepGradient(
        startAngle: 0,
        endAngle: math.pi * 2,
        colors: [
          const Color(0xFF38BDF8).withValues(alpha: 0.0),
          const Color(0xFF38BDF8).withValues(alpha: 0.13),
          const Color(0xFF38BDF8).withValues(alpha: 0.0),
        ],
      ).createShader(Rect.fromCircle(center: center, radius: 520));
    canvas.drawCircle(center, 520, sweep);

    // 斜向信号线
    final line = Paint()
      ..strokeWidth = 1
      ..shader = LinearGradient(
        colors: [
          const Color(0xFF60A5FA).withValues(alpha: 0),
          const Color(0xFF60A5FA).withValues(alpha: 0.28),
          const Color(0xFF60A5FA).withValues(alpha: 0),
        ],
      ).createShader(Rect.fromLTWH(0, size.height * 0.2, size.width, 1));
    canvas.drawLine(
      Offset(size.width * 0.45, size.height * 0.26),
      Offset(size.width * 1.02, size.height * 0.02),
      line,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// 雷达环：两层虚线圆 + 中心发光点。
class _RadarPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final dashed = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = Colors.white.withValues(alpha: 0.30);

    for (final r in [size.width / 2 - 4, size.width / 2 - 20]) {
      _dashedCircle(canvas, center, r, dashed, 14, 9);
    }

    final core = Paint()..color = const Color(0xFF8CF4FF);
    canvas.drawCircle(center, 4, core);
  }

  void _dashedCircle(
    Canvas canvas,
    Offset center,
    double radius,
    Paint paint,
    int dashCount,
    double dashLength,
  ) {
    final circumference = 2 * math.pi * radius;
    final dashAngle = (dashLength / circumference) * 2 * math.pi;
    final gapAngle = (math.pi * 2 / dashCount) - dashAngle;
    var angle = 0.0;
    for (var i = 0; i < dashCount; i++) {
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        angle,
        dashAngle,
        false,
        paint,
      );
      angle += dashAngle + gapAngle;
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
