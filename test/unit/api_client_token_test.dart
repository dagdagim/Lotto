import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nati_lotto/core/config/app_config.dart';
import 'package:nati_lotto/core/network/api_client.dart';

class _HeaderCapture implements HttpClientAdapter {
  String? authorization;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    authorization = options.headers['Authorization'] as String?;
    return ResponseBody.fromString(
      '[]',
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

const _config = AppConfig(
  apiBaseUrl: 'https://api.test/v1',
  supabaseUrl: '',
  supabaseAnonKey: '',
  useDemoData: false,
  environmentName: 'test',
);

void main() {
  test('waits for the saved session before the first request', () async {
    // A cold start on a deep link (#/my-bids) sends a request before anything
    // has read the token from storage; the header must still be attached.
    final adapter = _HeaderCapture();
    final dio = Dio(BaseOptions(baseUrl: _config.apiBaseUrl))
      ..httpClientAdapter = adapter;
    final api = ApiClient(
      config: _config,
      dio: dio,
      tokenProvider: () async {
        await Future<void>.delayed(const Duration(milliseconds: 20));
        return 'saved-token';
      },
    );

    await api.get<List<dynamic>>('/bids/me');

    expect(adapter.authorization, 'Bearer saved-token');
  });

  test('sends no header when signed out', () async {
    final adapter = _HeaderCapture();
    final dio = Dio(BaseOptions(baseUrl: _config.apiBaseUrl))
      ..httpClientAdapter = adapter;
    final api = ApiClient(config: _config, dio: dio, tokenProvider: () => null);

    await api.get<List<dynamic>>('/auctions');

    expect(adapter.authorization, isNull);
  });
}
