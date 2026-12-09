import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/app_info.dart';
import '../../providers/auth_provider.dart';

/// 登录对话框：不设独立登录页，需要身份时用弹窗完成登录/退出。
Future<void> showLoginDialog(BuildContext context) {
  return showDialog<void>(
    context: context,
    builder: (_) => const _LoginDialog(),
  );
}

class _LoginDialog extends StatefulWidget {
  const _LoginDialog();

  @override
  State<_LoginDialog> createState() => _LoginDialogState();
}

class _LoginDialogState extends State<_LoginDialog> {
  final _accountCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  bool _obscure = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    // 单机离线应用：退出登录后再次打开时直接带入演示账号，
    // 用户不必回忆或手输账号，点「登录」即可回到系统。
    _accountCtrl.text = AuthProvider.demoAccount;
    _passwordCtrl.text = AuthProvider.demoPassword;
  }

  /// 重新填入演示账号（用户改过输入框时使用）。
  void _fillDemoAccount() {
    setState(() {
      _accountCtrl.text = AuthProvider.demoAccount;
      _passwordCtrl.text = AuthProvider.demoPassword;
      _error = null;
    });
  }

  @override
  void dispose() {
    _accountCtrl.dispose();
    _passwordCtrl.dispose();
    super.dispose();
  }

  void _submit() {
    final message = context.read<AuthProvider>().signIn(
      _accountCtrl.text,
      _passwordCtrl.text,
    );
    if (message != null) {
      setState(() => _error = message);
      return;
    }
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final scheme = Theme.of(context).colorScheme;

    return Dialog(
      backgroundColor: scheme.surface,
      insetPadding: const EdgeInsets.all(26),
      elevation: 24,
      shadowColor: scheme.shadow.withValues(alpha: 0.20),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(
          color: scheme.outlineVariant.withValues(alpha: 0.85),
        ),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 380),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // —— 头部：图标 + 标题 + 关闭 ——
            Padding(
              padding: const EdgeInsets.fromLTRB(26, 22, 14, 18),
              child: Row(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: scheme.primary.withValues(alpha: 0.10),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      auth.isLoggedIn
                          ? Icons.verified_user_outlined
                          : Icons.login_rounded,
                      size: 20,
                      color: scheme.primary,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      auth.isLoggedIn ? '当前账号' : '登录',
                      style: const TextStyle(
                        fontSize: 16.5,
                        letterSpacing: -0.3,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: '关闭',
                    icon: const Icon(Icons.close_rounded, size: 20),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),
            Divider(
              height: 1,
              color: scheme.outlineVariant.withValues(alpha: 0.7),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(26, 22, 26, 24),
              child: auth.isLoggedIn ? _account(context, auth) : _form(context),
            ),
          ],
        ),
      ),
    );
  }

  // —— 已登录：账号信息 + 退出 ——
  Widget _account(BuildContext context, AuthProvider auth) {
    final scheme = Theme.of(context).colorScheme;

    Widget line(String label, String value) => Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: [
          SizedBox(
            width: 40,
            child: Text(
              label,
              style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Text(
              AppInfo.developer,
              style: const TextStyle(
                fontSize: 17,
                height: 1.2,
                letterSpacing: -0.2,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(width: 8),
            Container(
              // 保持上一版的总尺寸（21 × 69.5dp），仅把文字调到垂直居中：
              // 上下合计 10.5 = 4.0 + 6.5，左右仍为 8
              padding: const EdgeInsets.fromLTRB(8, 4, 8, 6.5),
              decoration: BoxDecoration(
                color: scheme.primary.withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                '成绩管理员',
                style: TextStyle(
                  fontSize: 10.5,
                  height: 1.0,
                  fontWeight: FontWeight.w700,
                  color: scheme.primary,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        line('账号', AppInfo.studentNo),
        line('班级', AppInfo.className),
        const SizedBox(height: 12),
        SizedBox(
          height: 34,
          width: double.infinity,
          child: FilledButton.icon(
            onPressed: () async {
              await context.read<AuthProvider>().signOut();
              if (context.mounted) Navigator.of(context).pop();
            },
            icon: const Icon(Icons.logout_rounded, size: 15),
            label: const Text(
              '退出登录',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
            ),
            style: FilledButton.styleFrom(
              padding: EdgeInsets.zero,
              minimumSize: const Size(0, 36),
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              backgroundColor: scheme.primary.withValues(alpha: 0.10),
              foregroundColor: scheme.primary,
            ),
          ),
        ),
      ],
    );
  }

  // —— 未登录：账号密码 ——
  Widget _form(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          '输入教师账号后登录，数据仍全部保存在本机',
          style: TextStyle(
            fontSize: 11,
            height: 1.4,
            color: scheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 16),
        TextField(
          controller: _accountCtrl,
          textInputAction: TextInputAction.next,
          decoration: const InputDecoration(
            labelText: '账号',
            hintText: '学号或姓名',
            prefixIcon: Icon(Icons.person_outline_rounded, size: 18),
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _passwordCtrl,
          obscureText: _obscure,
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => _submit(),
          decoration: InputDecoration(
            labelText: '密码',
            prefixIcon: const Icon(Icons.lock_outline_rounded, size: 18),
            suffixIcon: IconButton(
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
        ),
        if (_error != null) ...[
          const SizedBox(height: 8),
          Text(
            _error!,
            style: TextStyle(fontSize: 11, color: scheme.error),
          ),
        ],
        const SizedBox(height: 16),
        SizedBox(
          height: 38,
          width: double.infinity,
          child: FilledButton.tonalIcon(
            onPressed: _fillDemoAccount,
            icon: const Icon(Icons.auto_fix_high_rounded, size: 15),
            label: const Text(
              '一键填入演示账号',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
            ),
            style: FilledButton.styleFrom(
              padding: EdgeInsets.zero,
              minimumSize: const Size(0, 38),
              elevation: 0,
              backgroundColor: scheme.primary.withValues(alpha: 0.10),
              foregroundColor: scheme.primary,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 44,
          child: FilledButton(
            onPressed: _submit,
            child: const Text(
              '登 录',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
            ),
          ),
        ),
        const SizedBox(height: 10),
        Center(
          child: Text(
            '演示账号 ${AuthProvider.demoAccount} / ${AuthProvider.demoPassword}',
            style: TextStyle(fontSize: 10, color: scheme.onSurfaceVariant),
          ),
        ),
      ],
    );
  }
}
