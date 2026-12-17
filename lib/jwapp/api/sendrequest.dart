import 'package:http/http.dart' as http;

import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../login/login_service.dart';
import '../../globals.dart' as globals;
import '../../auth/session_recovery.dart';

Future<http.Response?> sendRequest(
  String url,
  String token, {
  String method = 'GET',
  Map<String, dynamic>? body,
  bool allowRetry = true,
}) async {
  try {
    final uri = Uri.parse(url);
    final canRecover =
        allowRetry &&
        uri.scheme == 'https' &&
        uri.port == 443 &&
        uri.userInfo.isEmpty &&
        const {'jwapp.ahu.edu.cn', 'jw.ahu.edu.cn'}.contains(uri.host) &&
        !uri.path.contains('/passwordLogin');
    final recovery = SessionRecovery.micro;
    final epoch = recovery.epoch;
    final version = recovery.version;
    final noToken = token.isEmpty && (globals.idToken?.isEmpty ?? true);
    if (canRecover && noToken && !await restoreMicroLogin()) return null;
    final effectiveToken = canRecover && globals.idToken?.isNotEmpty == true
        ? globals.idToken!
        : token;

    final headers = {
      'accept': 'application/json',
      'authorization': effectiveToken,
      'content-type': 'application/json;charset=UTF-8',
      'referer': 'https://jwapp.ahu.edu.cn/uniapp/',
      'user-agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/140.0.0.0 Safari/537.36',
      'sec-ch-ua':
          '"Chromium";v="140", "Not=A?Brand";v="24", "Google Chrome";v="140"',
      'sec-ch-ua-mobile': '?0',
      'sec-ch-ua-platform': '"Windows"',
      'usertoken': effectiveToken,
      'x-id-token': effectiveToken,
    };

    late Future<http.Response> responseFuture;

    switch (method.toUpperCase()) {
      case 'POST':
        responseFuture = http.post(
          Uri.parse(url),
          headers: headers,
          body: body != null ? jsonEncode(body) : null,
        );
        break;
      case 'PUT':
        responseFuture = http.put(
          Uri.parse(url),
          headers: headers,
          body: body != null ? jsonEncode(body) : null,
        );
        break;
      case 'DELETE':
        responseFuture = http.delete(Uri.parse(url), headers: headers);
        break;
      case 'GET':
      default:
        responseFuture = http.get(Uri.parse(url), headers: headers);
        break;
    }

    final response = await responseFuture.timeout(const Duration(seconds: 15));

    if (epoch != recovery.epoch) return null;
    if (!canRecover || !_expired(response)) return response;
    if (noToken) {
      recovery.rejected(recovery.version);
      return response;
    }
    if (await restoreMicroLogin(requestedVersion: version) &&
        globals.idToken != null &&
        epoch == recovery.epoch) {
      // 仅查询可以重放；选课、退课等请求即使续登成功也不能自动二次提交。
      final readOnly =
          method.toUpperCase() == 'GET' ||
          (method.toUpperCase() == 'POST' &&
              const [
                '/room/place/rooms',
                '/course-select/search',
                '/course-select/conflict-check',
              ].any(uri.path.endsWith));
      if (readOnly) {
        final refreshed = recovery.version;
        final result = await sendRequest(
          url,
          globals.idToken!,
          method: method,
          body: body,
          allowRetry: false,
        );
        if (result != null && _expired(result)) recovery.rejected(refreshed);
        return result;
      }
    }
    return response;
  } catch (e) {
    return null;
  }
}

bool _expired(http.Response response) {
  Object? body;
  if (response.statusCode == 200 || response.statusCode == 403) {
    final text = response.body.trimLeft();
    if (text.startsWith('{')) {
      try {
        body = jsonDecode(text);
      } on FormatException {
        return false;
      }
    } else if (text.startsWith('<')) {
      body = text;
    }
  }
  return isSessionExpired(
    status: response.statusCode,
    body: body,
    location: response.headers['location'],
  );
}

Future<bool> restoreMicroLogin({int? requestedVersion}) {
  final recovery = SessionRecovery.micro;
  return recovery.run(
    requestedVersion: requestedVersion ?? recovery.version,
    login: (saved, active) async {
      final token = await LoginService.login(
        username: saved.username,
        password: saved.password,
      );
      final prefs = await SharedPreferences.getInstance();
      if (token == null || token.isEmpty || !active()) return false;
      globals.idToken = token;
      await prefs.setString('idToken', token);
      return true;
    },
  );
}
