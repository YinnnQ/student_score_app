import 'package:flutter/foundation.dart';

import '../core/app_info.dart';
import '../services/settings_store.dart';

/// 登录状态与账号校验。
///
/// 本系统是单机离线应用，只面向任课教师一人使用，因此账号体系刻意做得很轻：
/// - 内置一个演示账号（教师工号 / 学号），首次启动必须登录；
/// - 登录状态写入本机 `settings.json`，下次启动自动进入；
/// - 设置页与右上角头像提供「退出登录」。
class AuthProvider extends ChangeNotifier {
  /// 演示账号：可用学号或姓名登录。
  static const String demoAccount = AppInfo.studentNo;
  static const String demoPassword = '123456';

  static const String _loginKey = 'auth_logged_in';
  static const String _userKey = 'auth_user';

  bool _loggedIn = false;
  String _userName = AppInfo.developer;
  bool _restored = false;

  bool get isLoggedIn => _loggedIn;
  String get userName => _userName;
  bool get restored => _restored;

  /// 从本机配置恢复登录状态（启动时调用一次）。
  Future<void> restore() async {
    final saved = await SettingsStore.get<bool>(_loginKey) ?? false;
    final name = await SettingsStore.get<String>(_userKey);
    _loggedIn = saved;
    if (name != null && name.isNotEmpty) {
      _userName = name;
    }
    _restored = true;
    notifyListeners();
  }

  /// 校验账号密码；成功返回 `null`，失败返回错误提示。
  String? signIn(String account, String password) {
    final acc = account.trim();
    if (acc.isEmpty) return '请输入账号';
    if (password.isEmpty) return '请输入密码';
    final okAccount = acc == demoAccount || acc == AppInfo.developer;
    final okPassword = password == demoPassword || password == demoAccount;
    if (!okAccount || !okPassword) return '账号或密码不正确';
    _loggedIn = true;
    _userName = AppInfo.developer;
    SettingsStore.set(_loginKey, true);
    SettingsStore.set(_userKey, _userName);
    notifyListeners();
    return null;
  }

  Future<void> signOut() async {
    _loggedIn = false;
    await SettingsStore.set(_loginKey, false);
    notifyListeners();
  }

  /// 采集/演示模式下跳过登录页。
  Future<void> forceSignIn() async {
    if (_loggedIn) return;
    _loggedIn = true;
    await SettingsStore.set(_loginKey, true);
    notifyListeners();
  }
}
