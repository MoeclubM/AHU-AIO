import 'dart:async';

import 'package:shared_preferences/shared_preferences.dart';

/// 一个业务只允许一轮静默认证。并发请求等待同一结果，迟到的旧 401
/// 使用新会话，不再尝试旧密码。任何主动登出都会使在途结果失效。
enum CampusService { jwapp, jw, finance }

typedef SavedLogin = ({String username, String password});

class SessionRecovery {
  SessionRecovery(this.service, {DateTime Function()? now})
    : _now = now ?? DateTime.now;

  static final micro = SessionRecovery(CampusService.jwapp);
  static final academic = SessionRecovery(CampusService.jw);
  static final card = SessionRecovery(CampusService.finance);
  static final all = [micro, academic, card];

  final CampusService service;
  final DateTime Function() _now;
  Future<bool>? _pending;
  DateTime? _failedAt;
  int _epoch = 0;
  int _version = 0;
  int get version => _version;
  int get epoch => _epoch;
  bool _paused = false;
  String get _flag => 'signed_out_${service.name}';

  // 两个 CAS 服务共用 CookieJar，密码登录会清理认证站点 cookie。
  // 不让两轮认证同时修改同一份 jar。
  static Future<void> _casQueue = Future<void>.value();

  static Future<T> queueCas<T>(Future<T> Function() action) {
    final future = _casQueue.then((_) => action());
    _casQueue = future.then<void>((_) {}, onError: (Object _) {});
    return future;
  }

  Future<void> pause() async {
    _paused = true;
    _epoch++;
    _failedAt = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_flag, true);
    // 先等旧请求释放 CAS，再由调用者清除本地 token 和 cookie。
    await _pending;
  }

  Future<void> resume() async {
    _paused = false;
    _epoch++;
    _failedAt = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_flag);
  }

  static Future<void> pauseAll() async {
    await Future.wait(all.map((s) => s.pause()));
  }

  static Future<void> resumeAll() async {
    await Future.wait(all.map((s) => s.resume()));
  }

  Future<SavedLogin?> credentials() async {
    final prefs = await SharedPreferences.getInstance();
    if (_paused || prefs.getBool(_flag) == true) return null;
    final user = prefs.getString('username')?.trim() ?? '';
    if (user.isEmpty) return null;
    String? password;
    if (prefs.getString('auth_behavior') == 'independent') {
      password = prefs.getString('${service.name}_password');
    }
    // 兼容早期没有保存标记的配置；显式取消保存后不使用任何遗留统一密码。
    if ((password == null || password.isEmpty) &&
        prefs.getBool('savePassword') != false) {
      password = prefs.getString('password');
    }
    if (password == null || password.isEmpty) return null;
    return (username: user, password: password);
  }

  /// 新会话刚换取就被拒绝时，避免同一轮刷新中其他请求再次触发认证。
  void rejected(int version) {
    if (!_paused && version == _version) _failedAt = _now();
  }

  Future<bool> run({
    required int requestedVersion,
    Future<bool> Function(bool Function() active)? tryCached,
    required Future<bool> Function(SavedLogin login, bool Function() active)
    login,
  }) {
    if (_paused) return Future.value(false);
    if (_version != requestedVersion) return Future.value(true);
    final pending = _pending;
    if (pending != null) return pending;
    final failure = _failedAt;
    if (failure != null &&
        _now().difference(failure) < const Duration(seconds: 30)) {
      return Future.value(false);
    }
    final start = _epoch;
    bool active() => !_paused && _epoch == start;
    Future<bool> perform() async {
      final saved = await credentials();
      if (!active()) return false;
      var ok = false;
      if (saved == null) {
        if (tryCached == null) return false;
        final prefs = await SharedPreferences.getInstance();
        if (!active() || prefs.getBool(_flag) == true) return false;
        ok = await tryCached(active);
      } else {
        ok = await login(saved, active);
      }
      if (!ok || !active()) return false;
      _version++;
      _failedAt = null;
      return true;
    }

    Future<bool> guarded() async {
      bool success = false;
      try {
        success = service == CampusService.jwapp
            ? await perform()
            : await queueCas(perform);
        return success && active();
      } catch (_) {
        // 不能把带票据、查询参数或响应体的异常返回给界面/日志。
        return false;
      } finally {
        if (active() && !success) _failedAt = _now();
        _pending = null;
      }
    }

    return _pending = guarded();
  }
}

/// 只认认证失效，不把权限不足、断网、业务错误或普通网页当成失效。
bool isSessionExpired({int? status, Object? body, String? location}) {
  if (status == 401) return true;
  if (status != null && status >= 300 && status < 400) {
    final uri = Uri.tryParse(location ?? '');
    final path = uri?.path.toLowerCase() ?? '';
    return path.contains('/login') ||
        path.contains('/cas/') ||
        uri?.queryParameters['name'] == 'login';
  }
  if (status != 200 && status != 403) return false;
  if (body is Map) {
    final code = (body['code'] ?? body['status'] ?? '').toString();
    if (code == '401' || body['error'] == 'invalid_token') return true;
    final message = (body['msg'] ?? body['message'] ?? '').toString();
    return RegExp(
      r'未登录|未登陆|登录(状态)?已?(过期|失效)|请(先|重新)登录|token.{0,6}(过期|失效|expired|invalid)|invalid token',
      caseSensitive: false,
    ).hasMatch(message);
  }
  if (body is String) {
    final html = body.toLowerCase();
    return (html.contains('<html') || html.contains('<!doctype html')) &&
        (html.contains('/cas/login') ||
            html.contains('id="loginform"') ||
            html.contains('统一身份认证') ||
            html.contains('type="password"'));
  }
  return false;
}

class SessionExpired implements Exception {
  const SessionExpired(this.platform);
  final String platform;

  @override
  String toString() => '$platform登录已失效，请在高级设置检查保存的账号密码或完成认证';
}
