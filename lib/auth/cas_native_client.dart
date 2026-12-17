import 'dart:convert';

import 'package:cookie_jar/cookie_jar.dart';
import 'package:dio/dio.dart';
import 'package:dio_cookie_manager/dio_cookie_manager.dart';

import 'cas_des.dart';

class CasNativeLoginResult {
  final Uri finalUri;
  final List<Uri> redirectUris;

  const CasNativeLoginResult({
    required this.finalUri,
    required this.redirectUris,
  });

  Iterable<Uri> get observedUris => [...redirectUris, finalUri];
}

class CasNativeClient {
  static const _casBase = 'https://one.ahu.edu.cn';

  final CookieJar cookieJar;
  late final Dio _dio;

  CasNativeClient({CookieJar? cookieJar, Dio? dio})
    : cookieJar = cookieJar ?? CookieJar() {
    _dio =
        dio ??
        Dio(
          BaseOptions(
            baseUrl: _casBase,
            connectTimeout: const Duration(seconds: 15),
            receiveTimeout: const Duration(seconds: 15),
            headers: {
              'Accept': 'text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8',
              'User-Agent':
                  'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 '
                  '(KHTML, like Gecko) Chrome/140.0.0.0 Safari/537.36',
            },
          ),
        );
    if (dio == null) {
      _dio.interceptors.add(CookieManager(this.cookieJar));
    }
  }

  static Uri loginUriForService(String serviceUrl) {
    return Uri.parse('$_casBase/cas/login')
        .replace(queryParameters: {'service': serviceUrl});
  }

  Future<CasNativeLoginResult> login({
    required Uri loginUri,
    required String username,
    required String password,
    required bool trustDevice,
    bool allowDeviceBinding = true,
  }) async {
    // 强制使用提供的凭据重新进行 CAS 认证，清除可能残留的旧 CAS 会话 Cookie，确保 CAS 显示登录页面并验证传入的账号密码
    await cookieJar.delete(Uri.parse(_casBase), true);

    final initialRedirects = <Uri>[];
    var currentLoginUri = loginUri;
    late Response<String> loginPage;
    while (true) {
      loginPage = await _dio.getUri<String>(
        currentLoginUri,
        options: Options(
          responseType: ResponseType.plain,
          followRedirects: false,
          validateStatus: (status) => status != null && status < 500,
        ),
      );
      if (!_isRedirect(loginPage.statusCode)) break;
      currentLoginUri = loginPage.realUri.resolve(
        loginPage.headers.value('location')!,
      );
      initialRedirects.add(currentLoginUri);
      if (initialRedirects.length > 10) {
        throw StateError('CAS 登录跳转次数过多');
      }
    }
    if (loginPage.statusCode != 200 || loginPage.data == null) {
      throw StateError('CAS 登录页加载失败：${loginPage.statusCode}');
    }

    if (!_isCasLoginUri(loginPage.realUri) ||
        loginPage.realUri.scheme != 'https' ||
        loginPage.realUri.port != 443 ||
        loginPage.realUri.userInfo.isNotEmpty) {
      throw StateError('统一认证页地址异常，已停止登录');
    }
    final html = loginPage.data!;
    final lt = _hiddenValue(html, 'lt');
    final execution = _hiddenValue(html, 'execution');
    final rsa = CasDes.encrypt('$username$password$lt');
    final device = await _postDevice({
      'ul': username.length,
      'pl': password.length,
      'rsa': rsa,
      'method': 'login',
    });
    final info = device['info']?.toString();
    if (info == 'unbind') {
      if (!allowDeviceBinding) throw StateError('请先在统一认证完成设备验证');
      final bind = await _postDevice({
        'saveDevice': trustDevice ? 1 : 0,
        'method': 'bind2',
      });
      if (bind['info'] != 'ok') {
        throw StateError('CAS 设备确认失败：${bind['info']}');
      }
    } else if (info != 'ok') {
      throw StateError(_deviceErrorMessage(info));
    }

    final loginResp = await _dio.postUri<String>(
      loginPage.realUri,
      data: {
        'rsa': rsa,
        'ul': username.length,
        'pl': password.length,
        'lt': lt,
        'execution': execution,
        '_eventId': 'submit',
      },
      options: Options(
        contentType: Headers.formUrlEncodedContentType,
        responseType: ResponseType.plain,
        followRedirects: false,
        validateStatus: (status) => status != null && status < 500,
      ),
    );
    if (_isRedirect(loginResp.statusCode)) {
      final firstRedirect = loginResp.realUri.resolve(
        loginResp.headers.value('location')!,
      );
      final result = await _followGetRedirects(firstRedirect);
      return CasNativeLoginResult(
        finalUri: result.finalUri,
        redirectUris: [...initialRedirects, ...result.redirectUris],
      );
    }
    throw StateError(_loginPageError(loginResp.data) ?? 'CAS 登录未产生服务跳转');
  }

  Future<CasNativeLoginResult?> loginWithCachedSession({
    required Uri loginUri,
  }) async {
    final resp = await _dio.getUri<String>(
      loginUri,
      options: Options(
        responseType: ResponseType.plain,
        followRedirects: false,
        validateStatus: (status) => status != null && status < 500,
      ),
    );
    if (!_isRedirect(resp.statusCode)) {
      if (resp.statusCode == 200) return null;
      throw StateError('CAS 会话检查失败：${resp.statusCode}');
    }

    final firstRedirect = resp.realUri.resolve(resp.headers.value('location')!);
    final result = await _followGetRedirects(firstRedirect);
    if (_isCasLoginUri(result.finalUri)) return null;
    return result;
  }

  Future<CasNativeLoginResult> _followGetRedirects(Uri firstUri) async {
    final redirects = <Uri>[];
    var current = firstUri;
    while (true) {
      redirects.add(current);
      if (redirects.length > 12) throw StateError('CAS 服务跳转次数过多');
      final resp = await _dio.getUri<String>(
        current,
        options: Options(
          responseType: ResponseType.plain,
          followRedirects: false,
          validateStatus: (status) => status != null && status < 500,
        ),
      );
      if (!_isRedirect(resp.statusCode)) {
        return CasNativeLoginResult(
          finalUri: resp.realUri,
          redirectUris: redirects,
        );
      }
      current = resp.realUri.resolve(resp.headers.value('location')!);
    }
  }

  Future<Map<String, dynamic>> _postDevice(Map<String, dynamic> data) async {
    final resp = await _dio.post<dynamic>(
      '/cas/device',
      data: data,
      options: Options(
        contentType: Headers.formUrlEncodedContentType,
        followRedirects: false,
        validateStatus: (status) => status != null && status < 500,
      ),
    );
    final body = resp.data;
    if (body is Map) return Map<String, dynamic>.from(body);
    if (body is String) return Map<String, dynamic>.from(jsonDecode(body));
    throw StateError('CAS 设备接口返回异常');
  }

  static bool _isRedirect(int? statusCode) {
    return statusCode != null && statusCode >= 300 && statusCode < 400;
  }

  static bool _isCasLoginUri(Uri uri) {
    return uri.host == 'one.ahu.edu.cn' && uri.path == '/cas/login';
  }

  static String _hiddenValue(String html, String name) {
    final pattern = RegExp(
      '<input[^>]*(?:name|id)="$name"[^>]*value="([^"]*)"',
      caseSensitive: false,
    );
    final match = pattern.firstMatch(html);
    if (match == null) {
      throw StateError('CAS 登录页缺少 $name');
    }
    return match.group(1)!;
  }

  static String _deviceErrorMessage(String? info) {
    return switch (info) {
      'nf' || 'err' => 'CAS 用户名或密码错误',
      null || '' => 'CAS 设备接口未返回状态',
      _ => 'CAS 设备接口异常：$info',
    };
  }

  static String? _loginPageError(String? html) {
    if (html == null) return null;
    final hidden = RegExp(
      r'id="errormsghide"[^>]*>([^<]+)',
      caseSensitive: false,
    ).firstMatch(html);
    if (hidden != null && hidden.group(1)!.trim().isNotEmpty) {
      return hidden.group(1)!.trim();
    }
    final notice = RegExp(
      r'id="errormsg"[^>]*>([^<]+)',
      caseSensitive: false,
    ).firstMatch(html);
    if (notice != null && notice.group(1)!.trim().isNotEmpty) {
      return notice.group(1)!.trim();
    }
    return null;
  }
}
