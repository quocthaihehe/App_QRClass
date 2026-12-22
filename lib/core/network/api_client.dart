import 'dart:async';
import 'dart:typed_data';

import 'package:dio/dio.dart';

import '../errors/app_error.dart';
import 'network_status.dart';
import 'token_store.dart';

/// Lỗi từ server hoặc từ mạng, luôn có [code] theo bảng mã lỗi chung.
class ApiException implements Exception {
  const ApiException(this.code, this.message, {this.statusCode});

  final String code;
  final String message;
  final int? statusCode;

  @override
  String toString() => 'ApiException($code, $message)';
}

/// Bọc Dio: gắn token và mã thiết bị, thử lại khi mạng chập chờn, đổi mọi lỗi về [ApiException].
class ApiClient {
  ApiClient({
    required String baseUrl,
    required this.tokens,
    required this.network,
    this.onSessionExpired,
    Dio? dio,
  }) : dio = dio ??
            Dio(BaseOptions(
              baseUrl: baseUrl,
              connectTimeout: const Duration(seconds: 5),
              sendTimeout: const Duration(seconds: 10),
              receiveTimeout: const Duration(seconds: 10),
              contentType: Headers.jsonContentType,
              responseType: ResponseType.json,
            )) {
    this.dio.interceptors.add(InterceptorsWrapper(onRequest: _attachHeaders));
    this.dio.interceptors.add(_RetryInterceptor(this.dio));
  }

  final Dio dio;
  final TokenStore tokens;
  final NetworkStatus network;

  /// Gọi khi server trả AUTH_REQUIRED cho một request đã có token (token hết hạn).
  final void Function()? onSessionExpired;

  void _attachHeaders(RequestOptions options, RequestInterceptorHandler handler) {
    final token = tokens.token;
    if (token != null) options.headers['Authorization'] = 'Bearer $token';
    options.headers['X-Device-Id'] = tokens.deviceId;
    handler.next(options);
  }

  Future<dynamic> get(String path, {Map<String, dynamic>? query}) =>
      _send(() => dio.get<dynamic>(path, queryParameters: query));

  /// [timeout] dài hơn mặc định khi gửi ảnh.
  Future<dynamic> post(String path, [Object? body, Duration? timeout]) =>
      _send(() => dio.post<dynamic>(
            path,
            data: body ?? const <String, dynamic>{},
            options: timeout == null ? null : Options(sendTimeout: timeout, receiveTimeout: timeout),
          ));

  Future<dynamic> delete(String path) => _send(() => dio.delete<dynamic>(path));

  Future<Uint8List> bytes(String path) async => Uint8List.fromList(
        (await _send(() => dio.get<List<int>>(path, options: Options(responseType: ResponseType.bytes))))
            as List<int>,
      );

  Future<dynamic> put(String path, [Object? body]) =>
      _send(() => dio.put<dynamic>(path, data: body ?? const <String, dynamic>{}));

  Future<dynamic> _send(Future<Response<dynamic>> Function() call) async {
    // Connectivity Plus báo không có mạng thì dừng ngay, không chờ hết thời gian chờ.
    if (!network.isOnline) {
      throw const ApiException(
        ErrorCodes.networkOffline,
        'Không có kết nối mạng.',
      );
    }
    try {
      final res = await call();
      return res.data;
    } on DioException catch (e) {
      final err = mapDioError(e);
      if (err.code == ErrorCodes.authRequired && tokens.token != null) {
        onSessionExpired?.call();
      }
      throw err;
    }
  }
}

/// Đổi lỗi của Dio thành [ApiException]. Tách riêng để test được.
ApiException mapDioError(DioException e) {
  switch (e.type) {
    case DioExceptionType.connectionTimeout:
    case DioExceptionType.sendTimeout:
    case DioExceptionType.receiveTimeout:
    case DioExceptionType.transformTimeout:
      return const ApiException(ErrorCodes.networkTimeout, 'Máy chủ phản hồi quá chậm.');
    case DioExceptionType.connectionError:
      return const ApiException(
        ErrorCodes.networkOffline,
        'Không kết nối được máy chủ. Kiểm tra mạng và địa chỉ server.',
      );
    case DioExceptionType.badResponse:
      final status = e.response?.statusCode;
      final data = e.response?.data;
      if (data is Map && data['error'] is Map) {
        final err = data['error'] as Map;
        return ApiException(
          (err['code'] as String?) ?? ErrorCodes.unknown,
          (err['message'] as String?) ?? 'Có lỗi xảy ra.',
          statusCode: status,
        );
      }
      return ApiException(
        status != null && status >= 500 ? ErrorCodes.serverError : ErrorCodes.unknown,
        'Máy chủ trả lỗi ${status ?? ''}.',
        statusCode: status,
      );
    case DioExceptionType.badCertificate:
    case DioExceptionType.cancel:
    case DioExceptionType.unknown:
      return ApiException(ErrorCodes.unknown, e.message ?? 'Có lỗi xảy ra.');
  }
}

/// Thử lại tối đa 2 lần cho request GET khi lỗi mạng tạm thời. Hết thời gian chờ kết nối thì thôi,
/// vì thường là sai địa chỉ, thử tiếp chỉ bắt người dùng chờ thêm.
/// Không thử lại POST/PUT để không gửi trùng một lượt điểm danh.
class _RetryInterceptor extends Interceptor {
  _RetryInterceptor(this._dio);

  final Dio _dio;
  static const _maxRetries = 2;

  bool _retryable(DioException e) =>
      e.requestOptions.method == 'GET' &&
      (e.type == DioExceptionType.connectionError ||
          e.type == DioExceptionType.receiveTimeout);

  @override
  Future<void> onError(DioException err, ErrorInterceptorHandler handler) async {
    final attempt = (err.requestOptions.extra['retry'] as int?) ?? 0;
    if (!_retryable(err) || attempt >= _maxRetries) {
      handler.next(err);
      return;
    }
    await Future<void>.delayed(Duration(milliseconds: 400 * (attempt + 1)));
    final options = err.requestOptions..extra['retry'] = attempt + 1;
    try {
      handler.resolve(await _dio.fetch<dynamic>(options));
    } on DioException catch (e) {
      handler.next(e);
    }
  }
}
