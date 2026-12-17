import 'package:dio/dio.dart';

import '../../auth/session_recovery.dart';

/// 独立于真实 CAS 和 Cookie 存储，便于在内存传输层覆盖重定向、并发和失败。
class JwRecovery {
  JwRecovery(this._dio, this._recovery, this.restoreLogin);

  final Dio _dio;
  final SessionRecovery _recovery;
  final Future<bool> Function({int? requestedVersion}) restoreLogin;

  Interceptor interceptor() {
    return InterceptorsWrapper(
      onRequest: (options, handler) {
        options.extra['requestVersion'] = _recovery.version;
        options.extra['requestEpoch'] = _recovery.epoch;
        handler.next(options);
      },
      onResponse: (response, handler) async {
        if (!_expired(response)) return handler.next(response);
        final retried = await _restoreAndRead(response.requestOptions);
        if (retried != null) return handler.resolve(retried);
        handler.reject(
          DioException(
            requestOptions: response.requestOptions,
            response: response,
            error: const SessionExpired('安大教务'),
          ),
        );
      },
      onError: (error, handler) async {
        if (_expired(error.response)) {
          final retried = await _restoreAndRead(error.requestOptions);
          if (retried != null) return handler.resolve(retried);
        }
        handler.next(error);
      },
    );
  }

  bool _expired(Response<dynamic>? response) {
    if (response == null ||
        response.requestOptions.extra['skipRecovery'] == true) {
      return false;
    }
    return isSessionExpired(
      status: response.statusCode,
      body: response.data,
      location: response.headers.value('location'),
    );
  }

  Future<Response<dynamic>?> _restoreAndRead(RequestOptions request) async {
    if (request.extra['retried'] == true) {
      if (request.extra['requestEpoch'] == _recovery.epoch) {
        _recovery.rejected(request.extra['requestVersion'] as int);
      }
      return null;
    }
    if (request.extra['requestEpoch'] != _recovery.epoch ||
        request.method != 'GET') {
      return null;
    }
    final success = await restoreLogin(
      requestedVersion: request.extra['requestVersion'] as int?,
    );
    if (!success || request.extra['requestEpoch'] != _recovery.epoch) {
      return null;
    }
    final headers = Map<String, dynamic>.from(request.headers)
      ..removeWhere((name, _) => name.toLowerCase() == 'cookie');
    try {
      // 用原请求的响应类型、超时和查询参数，只让 CookieManager 补入新会话。
      return await _dio.fetch<dynamic>(
        request.copyWith(
          headers: headers,
          extra: {...request.extra, 'retried': true},
        ),
      );
    } on DioException {
      return null;
    }
  }
}
