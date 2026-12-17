import 'dart:io' as io;

import 'package:flutter_inappwebview/flutter_inappwebview.dart';

import '../api/jw_api.dart';

/// 将 Dio 会话 Cookie 同步到 InAppWebView，供教务网页版功能使用。
class JwWebViewAuth {
  JwWebViewAuth._();

  /// 把 [targetUrl] 所需 Cookie 写入 WebView。
  static Future<void> syncCookies(String targetUrl) async {
    if (!isAcademicUrl(targetUrl)) return;
    final api = JwApi();
    await api.init();

    final targetUri = Uri.parse(targetUrl);
    final requestUris = <Uri>{
      Uri.parse(JwApi.baseUrl),
      Uri.parse('${JwApi.baseUrl}/'),
      Uri.parse('${JwApi.baseUrl}/student'),
      Uri.parse('${JwApi.baseUrl}/student/'),
      targetUri,
    };

    final merged = <String, io.Cookie>{};
    for (final uri in requestUris) {
      final cookies = await api.cookieJar.loadForRequest(uri);
      for (final cookie in cookies) {
        merged['${cookie.name}@${cookie.path ?? '/'}'] = cookie;
      }
    }

    if (merged.isEmpty) return;

    final cookieManager = CookieManager.instance();

    for (final cookie in merged.values) {
      final paths = <String>{cookie.path ?? '/', '/'};
      if ((cookie.path ?? '/').startsWith('/student')) {
        paths.add('/student');
        paths.add('/student/');
      }

      for (final path in paths) {
        await cookieManager.setCookie(
          url: WebUri('${JwApi.baseUrl}$path'),
          name: cookie.name,
          value: cookie.value,
          domain: 'jw.ahu.edu.cn',
          path: path,
          isSecure: true,
          isHttpOnly: cookie.httpOnly,
        );
      }
    }
  }

  static bool isAcademicUrl(String? value) {
    final url = Uri.tryParse(value ?? '');
    return url != null &&
        url.scheme == 'https' &&
        url.port == 443 &&
        url.userInfo.isEmpty &&
        url.host == 'jw.ahu.edu.cn';
  }

  /// 是否跳转到登录页（会话失效）。
  static bool isLoginRedirect(String? currentUrl, String originalUrl) {
    if (!isAcademicUrl(originalUrl)) return false;
    final url = Uri.tryParse(currentUrl ?? '');
    if (url == null ||
        url.scheme != 'https' ||
        url.port != 443 ||
        url.userInfo.isNotEmpty) {
      return false;
    }
    return (isAcademicUrl(currentUrl) && url.path.endsWith('/login') ||
            url.host == 'one.ahu.edu.cn' && url.path == '/cas/login') &&
        !Uri.parse(originalUrl).path.endsWith('/login');
  }
}
