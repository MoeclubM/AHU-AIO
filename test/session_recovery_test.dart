import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:ahu_aio/auth/session_recovery.dart';
import 'package:ahu_aio/finance/api/synjones_client.dart';
import 'package:dio/dio.dart';
import 'package:ahu_aio/jw/api/jw_recovery.dart';
import 'package:ahu_aio/jw/utils/jw_webview_auth.dart';
import 'package:ahu_aio/jwapp/api/sendrequest.dart';
import 'package:ahu_aio/globals.dart' as globals;
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _OfflineAdapter implements HttpClientAdapter {
  _OfflineAdapter(this.fixture);
  final FutureOr<ResponseBody> Function(RequestOptions) fixture;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    return fixture(options);
  }

  @override
  void close({bool force = false}) {}
}

ResponseBody _response(
  int status, [
  Map<String, dynamic>? payload,
  String? redirect,
]) {
  return ResponseBody.fromString(
    jsonEncode(payload ?? {'code': status}),
    status,
    headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
      if (redirect != null) 'location': [redirect],
    },
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late SessionRecovery gate;
  late DateTime now;
  late int attempts;
  late List<RequestOptions> calls;
  late SharedPreferences prefs;

  setUp(() async {
    SharedPreferences.setMockInitialValues({
      'username': 'fixture-account',
      'password': 'fixture-default',
      'savePassword': true,
      'finance_password': 'fixture-card',
      'synjones_access_token': 'expired',
    });
    prefs = await SharedPreferences.getInstance();
    now = DateTime.utc(2026, 1, 1);
    gate = SessionRecovery(CampusService.finance, now: () => now);
    attempts = 0;
    calls = [];
  });

  SynjonesClient client({
    required FutureOr<ResponseBody> Function(RequestOptions request) response,
    Future<String?> Function(SavedLogin)? signIn,
  }) {
    final dio = Dio(BaseOptions(baseUrl: 'https://offline.invalid'))
      ..httpClientAdapter = _OfflineAdapter((request) {
        calls.add(request);
        return response(request);
      });
    return SynjonesClient.forTesting(
      dio: dio,
      recovery: gate,
      login: (credentials) async {
        attempts++;
        return signIn == null ? 'new' : await signIn(credentials);
      },
    );
  }

  test('微教务并发过期：读取只换一次令牌，写操作不重放', () async {
    globals.idToken = 'old';
    addTearDown(() => globals.idToken = null);
    await SessionRecovery.micro.resume();
    final urls = <String>[];
    final seen = <String?>[];
    await http.runWithClient(
      () async {
        final read = await Future.wait([
          sendRequest('https://jwapp.ahu.edu.cn/mock/one', 'old'),
          sendRequest('https://jwapp.ahu.edu.cn/mock/two', 'old'),
        ]);
        expect(read.map((r) => r?.statusCode), [200, 200]);
        expect(attempts, 1);
        expect(seen.where((v) => v == 'fresh'), hasLength(2));
        expect(prefs.getString('idToken'), 'fresh');
        await sendRequest(
          'https://jwapp.ahu.edu.cn/mock/write',
          'fresh',
          method: 'POST',
          body: {'item': 'offline'},
        );
        expect(urls.where((p) => p == '/mock/write'), hasLength(1));
        expect(attempts, 2);
      },
      () => MockClient((request) async {
        urls.add(request.url.path);
        if (request.url.path.endsWith('/passwordLogin')) {
          attempts++;
          return http.Response(
            jsonEncode({
              'code': 0,
              'data': {'idToken': 'fresh'},
            }),
            200,
          );
        }
        final token = request.headers['x-id-token'];
        seen.add(token);
        return http.Response(
          '{}',
          token == 'fresh' && request.method == 'GET' ? 200 : 401,
        );
      }),
    );
  });

  test('教务重放保留参数和类型，旧 Cookie 不重用，登录探测不递归', () async {
    final academic = SessionRecovery(CampusService.jw);
    var renew = 0;
    final client = Dio(BaseOptions(baseUrl: 'https://offline.invalid'))
      ..httpClientAdapter = _OfflineAdapter((request) {
        calls.add(request);
        return _response(request.extra['retried'] == true ? 200 : 401);
      });
    client.interceptors.add(
      JwRecovery(
        client,
        academic,
        ({int? requestedVersion}) => academic.run(
          requestedVersion: requestedVersion!,
          login: (credentials, active) async {
            renew++;
            return true;
          },
        ),
      ).interceptor(),
    );
    final result = await client.get(
      '/calendar',
      queryParameters: {'week': 3},
      options: Options(
        headers: {'cookie': 'old'},
        responseType: ResponseType.json,
      ),
    );
    expect(result.statusCode, 200);
    expect(renew, 1);
    expect(calls.length, 2);
    expect(calls.last.queryParameters['week'], 3);
    expect(calls.last.responseType, ResponseType.json);
    expect(
      calls.last.headers.keys.any((key) => key.toLowerCase() == 'cookie'),
      isFalse,
    );
    await expectLater(
      client.get('/check', options: Options(extra: {'skipRecovery': true})),
      throwsA(isA<DioException>()),
    );
    expect(renew, 1);
    expect(calls.length, 3);
  });

  test('WebView 的更新链接和不受信任的地址不能触发教务认证', () {
    const page = 'https://jw.ahu.edu.cn/student/for-std/exam-arrange';
    const login = 'https://one.ahu.edu.cn/cas/login';
    expect(JwWebViewAuth.isLoginRedirect(login, page), isTrue);
    expect(
      JwWebViewAuth.isLoginRedirect(login, 'https://github.com/app/release'),
      isFalse,
    );
    expect(
      JwWebViewAuth.isLoginRedirect('https://unknown.invalid/login', page),
      isFalse,
    );
    expect(
      JwWebViewAuth.isLoginRedirect('http://one.ahu.edu.cn/cas/login', page),
      isFalse,
    );
  });

  test('统一与独立密码按业务选择，明确不保存时不再读取历史统一密码', () async {
    expect((await gate.credentials())?.password, 'fixture-default');
    await prefs.setString('auth_behavior', 'independent');
    expect((await gate.credentials())?.password, 'fixture-card');
    final micro = SessionRecovery(CampusService.jwapp);
    expect((await micro.credentials())?.password, 'fixture-default');
    await prefs.setBool('savePassword', false);
    expect(await micro.credentials(), isNull);
    expect((await gate.credentials())?.password, 'fixture-card');
    await prefs.remove('finance_password');
    expect(await gate.credentials(), isNull);
  });

  test('一卡通三个并发查询同时失效时只登录一次，全部读请求换新凭据', () async {
    final waiting = Completer<void>();
    final c = client(
      response: (request) async {
        if (request.headers['synjones-auth'] == 'bearer expired') {
          if (calls.length == 3 && !waiting.isCompleted) waiting.complete();
          await waiting.future;
          return _response(401);
        }
        return _response(200, {'data': <String, Object>{}});
      },
    );
    await Future.wait([
      c.fetchUserInfo(),
      c.getCampusCards(),
      c.getPaymentInfo(),
    ]);
    expect(attempts, 1);
    expect(calls.length, 6);
    expect(
      calls.skip(3).every((r) => r.headers['synjones-auth'] == 'bearer new'),
      isTrue,
    );
    expect(prefs.getString('synjones_access_token'), 'new');
  });

  test('迟到的 401 复用已完成的续登，缴费读取同步刷新显式请求头', () async {
    final lateRead = Completer<void>();
    final c = client(
      response: (request) async {
        if (request.headers['synjones-auth'] == 'bearer expired') {
          if (request.path.contains('/charge/')) await lateRead.future;
          return _response(401);
        }
        return _response(200);
      },
    );
    await c.init();
    final old = c.getFeeItem(1);
    await c.getCampusCards();
    lateRead.complete();
    await old;
    expect(attempts, 1);
    expect(calls.last.headers['synjones-auth'], 'bearer new');
  });

  test('令牌缺失使用一卡通独立密码，认证成功再请求', () async {
    await prefs.setString('auth_behavior', 'independent');
    await prefs.remove('synjones_access_token');
    SavedLogin? saved;
    final c = client(
      response: (_) => _response(200),
      signIn: (input) async {
        saved = input;
        return 'new';
      },
    );
    await c.getPaymentInfo();
    expect(saved?.password, 'fixture-card');
    expect(calls.single.headers['synjones-auth'], 'bearer new');
  });

  test('仅登录重定向和明确失效的返回体会触发恢复', () {
    expect(isSessionExpired(status: 302, location: '/cas/login'), isTrue);
    expect(isSessionExpired(status: 200, body: {'msg': '登录已过期'}), isTrue);
    expect(isSessionExpired(status: 200, body: {'code': '401'}), isTrue);
    expect(
      isSessionExpired(status: 200, body: '<html><form action="/cas/login">'),
      isTrue,
    );
    expect(isSessionExpired(status: 403, body: {'msg': '无权访问'}), isFalse);
    expect(isSessionExpired(status: 200, body: '<html>服务公告</html>'), isFalse);
    expect(
      isSessionExpired(status: 302, location: '/payment/?orderid=fixture'),
      isFalse,
    );
    expect(isSessionExpired(status: 500, body: {'code': '401'}), isFalse);
  });

  test('HTTP 302 登录页与 200 业务失效均最多重试一次', () async {
    final c = client(
      response: (_) => calls.length == 1
          ? _response(302, null, '/cas/login')
          : _response(200, {'code': '401'}),
    );
    await expectLater(c.getCampusCards(), throwsA(isA<SessionExpired>()));
    expect(attempts, 1);
    expect(calls.length, 2);
    expect(c.loggedIn, isFalse);
    expect(prefs.containsKey('synjones_access_token'), isFalse);
    await expectLater(c.getCampusCards(), throwsA(isA<SessionExpired>()));
    expect(attempts, 1, reason: '新令牌也被拒绝时不能进入刷新循环');
    expect(calls.length, 2);
  });

  test('请求超时及 403 不丢失有效令牌也不自动登录', () async {
    final c = client(response: (_) => _response(403));
    await expectLater(c.getCampusCards(), throwsA(isA<DioException>()));
    expect(attempts, 0);
    expect(c.loggedIn, isTrue);
    final network = client(
      response: (opts) => throw DioException(
        type: DioExceptionType.receiveTimeout,
        requestOptions: opts,
      ),
    );
    await expectLater(network.getCampusCards(), throwsA(isA<DioException>()));
    expect(attempts, 0);
    expect(network.loggedIn, isTrue);
  });

  test('认证失败保留密码和别的服务，会冷却且不无限重试', () async {
    await prefs.setString('idToken', 'other-session');
    final c = client(
      response: (_) => _response(401),
      signIn: (_) async => null,
    );
    for (var i = 0; i < 4; i++) {
      await expectLater(c.getCampusCards(), throwsA(isA<SessionExpired>()));
    }
    expect(attempts, 1);
    expect(prefs.getString('idToken'), 'other-session');
    expect(prefs.getString('password'), 'fixture-default');
    now = now.add(const Duration(seconds: 31));
    await expectLater(c.getCampusCards(), throwsA(isA<SessionExpired>()));
    expect(attempts, 2);
  });

  test('写请求遇到失效会恢复登录，但绝不自动二次提交', () async {
    final c = client(response: (_) => _response(401));
    await expectLater(
      c.bindFeeItemScene(feeitemId: 0),
      throwsA(isA<StateError>()),
    );
    expect(calls.single.method, 'POST');
    expect(attempts, 1);
    expect(c.loggedIn, isTrue);
  });

  test('主动登出可取消进行中的恢复，重建客户端后也不会自行复活', () async {
    final entered = Completer<void>();
    final release = Completer<void>();
    final c = client(
      response: (request) => _response(401),
      signIn: (_) async {
        entered.complete();
        await release.future;
        return 'should-not-be-saved';
      },
    );
    final read = expectLater(
      c.getCampusCards(),
      throwsA(isA<SessionExpired>()),
    );
    await entered.future;
    final leaving = c.logout();
    release.complete();
    await Future.wait([leaving, read]);
    expect(c.loggedIn, isFalse);
    expect(prefs.containsKey('synjones_access_token'), isFalse);
    final next = SessionRecovery(CampusService.finance);
    expect(await next.credentials(), isNull);
    await next.resume();
    expect(await next.credentials(), isNotNull);
  });

  test('两个共用 CAS 的服务不会交叉改写认证状态', () async {
    final academic = SessionRecovery(CampusService.jw);
    var inProgress = 0;
    var overlap = false;
    Future<bool> signIn(SavedLogin saved, bool Function() current) async {
      if (++inProgress > 1) overlap = true;
      await Future<void>.delayed(Duration.zero);
      inProgress--;
      return current();
    }

    final values = await Future.wait([
      gate.run(requestedVersion: 0, login: signIn),
      academic.run(requestedVersion: 0, login: signIn),
    ]);
    expect(values, [true, true]);
    expect(overlap, isFalse);
  });
}
