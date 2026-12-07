import 'package:flutter/foundation.dart';

import '../core/app_info.dart';
import '../services/settings_store.dart';

/// 登录状态。
///
/// 本系统是单机离线工具，不设独立登录页：启动直接进入工作台，
/// 需要身份时通过右上角头像或设置页资料卡弹出登录对话框。
class AuthProvider extends ChangeNotifier {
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

  Future<void> restore() async {
    final saved = await SettingsStore.get<bool>(_loginKey) ?? false;
    final name = await SettingsStore.get<String>(_userKey);
    _loggedIn = saved;
    if (name != null && name.isNotEmpty) _userName = name;
    _restored = true;
    notifyListeners();
  }

  /// 校验账号密码；成功返回 null，失败返回错误提示。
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

  /// 采集/演示模式：直接置为已登录，避免截图里出现未登录状态。
  void forceSignIn() {
    if (_loggedIn) return;
    _loggedIn = true;
    _restored = true;
    notifyListeners();
  }
}
