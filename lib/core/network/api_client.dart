import 'dart:async';

import 'package:dio/dio.dart';

import '../config/app_config.dart';

/// NestJS / Node.js REST API client abstraction.
///
/// Enforces idempotency keys on payment/bid writes and keeps secrets strictly on
/// the backend. Never calls any pre-submission bid-frequency endpoint (none may
/// be exposed to customer clients).
class ApiClient {
  ApiClient({
    required AppConfig config,
    Dio? dio,
    FutureOr<String?> Function()? tokenProvider,
  }) : _config = config,
       _tokenProvider = tokenProvider,
       _dio =
           dio ??
           Dio(
             BaseOptions(
               baseUrl: config.apiBaseUrl,
               connectTimeout: const Duration(seconds: 15),
               receiveTimeout: const Duration(seconds: 20),
               headers: const {
                 'Accept': 'application/json',
                 'Content-Type': 'application/json',
               },
             ),
           ) {
    _dio.interceptors.add(
      InterceptorsWrapper(
        // Awaited so the first request after a cold start on a deep link
        // (e.g. #/my-bids from the payment return page) carries the saved
        // session even though the splash screen never ran.
        onRequest: (options, handler) async {
          final token = await _tokenProvider?.call();
          if (token != null && token.isNotEmpty) {
            options.headers['Authorization'] = 'Bearer $token';
          }
          handler.next(options);
        },
      ),
    );
  }

  final AppConfig _config;
  final Dio _dio;
  final FutureOr<String?> Function()? _tokenProvider;

  bool get isConfigured => _config.hasRemoteApi;

  /// Turns a server-relative media path (`/uploads/products/x.jpg`) into an
  /// absolute URL on the API's origin. Absolute URLs pass through.
  String resolveMedia(String path) {
    if (path.isEmpty ||
        path.startsWith('http://') ||
        path.startsWith('https://')) {
      return path;
    }
    final base = Uri.parse(_config.apiBaseUrl);
    return base.replace(path: path, query: null).toString();
  }

  Future<Response<T>> get<T>(
    String path, {
    Map<String, dynamic>? queryParameters,
  }) {
    return _dio.get<T>(path, queryParameters: queryParameters);
  }

  Future<Response<T>> post<T>(
    String path, {
    Object? data,
    String? idempotencyKey,
    Map<String, String>? headers,
  }) {
    return _dio.post<T>(
      path,
      data: data,
      options: Options(
        headers: {
          if (idempotencyKey != null) 'Idempotency-Key': idempotencyKey,
          ...?headers,
        },
      ),
    );
  }

  Future<Response<T>> patch<T>(String path, {Object? data}) {
    return _dio.patch<T>(path, data: data);
  }

  Future<Response<T>> delete<T>(String path, {Object? data}) {
    return _dio.delete<T>(path, data: data);
  }
}
