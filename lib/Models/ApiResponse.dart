class ApiResponse<T> {
  bool status = false;
  String message = '';
  String code = '';
  T? data;

  ApiResponse({required this.status, this.message = '', this.code = '', this.data});

  factory ApiResponse.fromJson(Map<String, dynamic> json) {
    ApiResponse<T> response = ApiResponse(status: json['status'] == true, data: json['data']);
    if (json['message'] != null) {
      response.message = json['message'];
    }
    if (json['code'] != null) {
      response.code = json['code'];
    }
    return response;
  }

  /// Giữ status, message, code, chỉ thay phần data
  ApiResponse<R> withData<R>(R data) {
    return ApiResponse<R>(status: status, message: message, code: code, data: data);
  }

  /// Dùng khi API lỗi, hoặc báo thành công mà thiếu data
  ApiResponse<R> failed<R>() {
    ApiResponse<R> response = ApiResponse(status: false, message: message, code: code);
    if (response.message == '') {
      response.message = 'Có lỗi xảy ra';
    }
    return response;
  }
}
