import 'dart:typed_data';

import 'package:dio/dio.dart';

import '../../Models/ApiResponse.dart';
import '../ErrorCodes.dart';
import '../Parameter.dart';
import 'NetworkStatus.dart';
import 'RetryInterceptor.dart';
import 'TokenStore.dart';

/// Nơi duy nhất gọi API và bắt lỗi mạng, dùng thư viện Dio. Luôn trả ApiResponse
class ApiClient {
  TokenStore tokens;
  NetworkStatus network;

  /// Chạy khi hết phiên đăng nhập, gán trong AppRepositories
  void Function()? onSessionExpired;

  /// Chạy khi không tới được server, gán trong main.dart để tự dò lại địa chỉ
  void Function()? onServerLost;

  // 1. Cài đặt chung: địa chỉ server và thời gian chờ
  Dio dio = Dio(BaseOptions(
    baseUrl: Parameter.baseUrl,
    connectTimeout: Duration(seconds: 5),
    sendTimeout: Duration(seconds: 10),
    receiveTimeout: Duration(seconds: 10),
  ));

  ApiClient({required this.tokens, required this.network}) {
    dio.interceptors.add(RetryInterceptor(dio));
  }

  // 2. Các hàm gọi API

  /// GET: lấy dữ liệu
  Future<ApiResponse> get(String path, {Map<String, dynamic>? query}) {
    return callApi('GET', path, query: query);
  }

  /// POST: gửi dữ liệu mới
  Future<ApiResponse> post(String path, {Map<String, dynamic> body = const {}, Duration? timeout}) {
    return callApi('POST', path, body: body, timeout: timeout);
  }

  /// PUT: cập nhật dữ liệu
  Future<ApiResponse> put(String path, {Map<String, dynamic> body = const {}}) {
    return callApi('PUT', path, body: body);
  }

  /// DELETE: xóa dữ liệu
  Future<ApiResponse> delete(String path) {
    return callApi('DELETE', path);
  }

  Future<ApiResponse> getImage(String path) {
    return callApi('GET', path, responseType: ResponseType.bytes);
  }

  // 3. Mọi API đều đi qua hàm này
  Future<ApiResponse> callApi(
    String method,
    String path, {
    Map<String, dynamic>? query,
    Map<String, dynamic>? body,
    Duration? timeout,
    ResponseType responseType = ResponseType.json,
  }) async {
    // Connectivity Plus báo mất mạng thì dừng, không gọi server
    if (!network.isOnline) {
      return ApiResponse(
        status: false,
        code: ErrorCodes.networkOffline,
        message: 'Không có kết nối mạng. Kiểm tra WiFi hoặc 4G rồi thử lại.',
      );
    }

    Options options = Options(
      method: method,
      headers: createHeaders(),
      responseType: responseType,
      sendTimeout: timeout,
      receiveTimeout: timeout,
    );
    try {
      Response response = await dio.request(path, queryParameters: query, data: body, options: options);
      return readResponse(response);
    } on DioException catch (e) {
      if (e.response != null) {
        return readResponse(e.response!);
      }
      return readNetworkError(e);
    }
  }

  // 4. Gửi kèm token và mã máy
  Map<String, dynamic> createHeaders() {
    Map<String, dynamic> headers = {'X-Device-Id': tokens.deviceId};
    if (tokens.token != null) {
      headers['Authorization'] = 'Bearer ${tokens.token}';
    }
    return headers;
  }

  // 5. Server có trả lời: đọc khung status, message, code, data
  ApiResponse readResponse(Response response) {
    if (response.data is Uint8List && response.statusCode == 200) {
      return ApiResponse(status: true, data: response.data);
    }

    ApiResponse result = ApiResponse(status: false);
    if (response.data is Map<String, dynamic>) {
      result = ApiResponse.fromJson(response.data);
    }
    if (!result.status && result.message == '') {
      result.message = defaultMessage(response.statusCode);
    }
    if (!result.status && result.code == '') {
      result.code = ErrorCodes.unknown;
    }
    if (result.code == ErrorCodes.authRequired && tokens.token != null && onSessionExpired != null) {
      onSessionExpired!();
    }
    return result;
  }

  // 6. Server không trả lời: hết giờ chờ hoặc không kết nối được
  ApiResponse readNetworkError(DioException e) {
    // Chỉ dò lại khi không nối được, server trả lời chậm thì địa chỉ vẫn đúng
    bool cannotConnect = e.type == DioExceptionType.connectionError ||
        e.type == DioExceptionType.connectionTimeout;
    if (cannotConnect && onServerLost != null) {
      onServerLost!();
    }

    if (e.type == DioExceptionType.connectionError) {
      return ApiResponse(
        status: false,
        code: ErrorCodes.networkOffline,
        message: 'Không kết nối được máy chủ. Kiểm tra mạng rồi thử lại.',
      );
    }
    if (e.type == DioExceptionType.unknown) {
      return ApiResponse(status: false, code: ErrorCodes.unknown, message: 'Có lỗi xảy ra');
    }
    return ApiResponse(
      status: false,
      code: ErrorCodes.networkTimeout,
      message: 'Máy chủ phản hồi chậm, hãy thử lại.',
    );
  }

  // 7. Câu báo khi server không gửi message
  String defaultMessage(int? statusCode) {
    if (statusCode == 401) return 'Bạn cần đăng nhập lại';
    if (statusCode == 403) return 'Bạn không có quyền làm việc này';
    if (statusCode == 404) return 'Không tìm thấy dữ liệu';
    return 'Có lỗi xảy ra';
  }
}
