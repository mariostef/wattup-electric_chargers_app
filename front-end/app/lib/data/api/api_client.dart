import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

class ApiClient {
  final Dio dio;

  ApiClient({required String baseUrl})
      : dio = Dio(
          BaseOptions(
            baseUrl: baseUrl,
            connectTimeout: const Duration(seconds: 10),
            receiveTimeout: const Duration(seconds: 10),
            headers: {'Content-Type': 'application/json'},
          ),
        ) {
    dio.interceptors.add(
      InterceptorsWrapper(
        onError: (e, handler) {
          final res = e.response;
          debugPrint(
            '[API ERROR] ${e.requestOptions.method} ${e.requestOptions.uri}',
          );
          debugPrint('Status: ${res?.statusCode}');
          debugPrint('Response: ${res?.data}');
          handler.next(e);
        },
      ),
    );
  }
}
