import 'package:dio/dio.dart';

/// Lỗi mạng thì thử lại tối đa 2 lần, chỉ với GET vì gửi lại POST có thể bị trùng
class RetryInterceptor extends Interceptor {
  Dio dio;

  RetryInterceptor(this.dio);

  bool canRetry(DioException error, int retried) {
    if (error.requestOptions.method != 'GET') return false;
    if (retried >= 2) return false;
    return error.type == DioExceptionType.connectionError ||
        error.type == DioExceptionType.receiveTimeout;
  }

  @override
  Future<void> onError(DioException err, ErrorInterceptorHandler handler) async {
    RequestOptions options = err.requestOptions;
    int retried = options.extra['retry'] ?? 0;
    if (!canRetry(err, retried)) {
      handler.next(err);
      return;
    }

    await Future.delayed(Duration(milliseconds: 400 * (retried + 1)));
    options.extra['retry'] = retried + 1;
    try {
      handler.resolve(await dio.fetch(options));
    } on DioException catch (e) {
      handler.next(e);
    }
  }
}
