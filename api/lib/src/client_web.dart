import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:msgpack_dart/msgpack_dart.dart';

import 'client.dart';

final _baseUrl = Uri();

final Dio _client =
    Dio(
        BaseOptions(
          connectTimeout: const Duration(seconds: 10),
          baseUrl: _baseUrl.toString(),
          responseType: ResponseType.bytes,
          validateStatus: (status) => status != null && status >= 200 && status < 300 || status == 304,
        ),
      )
      ..interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) {
            final data = (options.method != 'GET' && options.data != null)
                ? serialize((options.data as Map<String, dynamic>).values)
                : null;
            final apiPath = ApiPath.values.elementAtOrNull(int.parse(options.path));
            handler.next(
              options
                ..contentType = 'application/msgpack'
                ..responseType = switch (apiPath) {
                  .dlnaDiscover || .networkDiagnostics || .storageInsert || .scheduleTaskEvent => ResponseType.stream,
                  _ => ResponseType.bytes,
                }
                ..path = apiPath?.toString() ?? options.path
                ..data = data
                ..queryParameters.removeWhere((_, v) => v == null),
            );
          },
          onResponse: (response, handler) {
            if (response.requestOptions.responseType == ResponseType.bytes) {
              final data = (response.data as Uint8List).isNotEmpty ? deserialize(response.data!) : null;
              handler.next(response..data = data);
            } else {
              handler.next(response);
            }
          },
          onError: (error, handler) {
            handler.reject(switch (error.type) {
              DioExceptionType.connectionTimeout ||
              DioExceptionType.sendTimeout ||
              DioExceptionType.receiveTimeout ||
              DioExceptionType.transformTimeout => DioException(
                requestOptions: error.requestOptions,
                response: Response(
                  requestOptions: error.requestOptions,
                  statusCode: 40800,
                  data: '',
                  statusMessage: error.response?.statusMessage,
                ),
              ),
              DioExceptionType.badCertificate ||
              DioExceptionType.badResponse ||
              DioExceptionType.cancel ||
              DioExceptionType.connectionError ||
              DioExceptionType.unknown =>
                error
                  ..response?.data = utf8.decode(error.response?.data)
                  ..response?.statusCode =
                      (int.tryParse(error.response?.headers.value('Error-Code') ?? '') ??
                      (error.response?.statusCode ?? 0) * 100),
            });
          },
        ),
      );

class Client implements ApiClient {
  const Client._();

  static Future<ApiClient?> initialize() => Future.value(const Client._());

  @override
  Uri get baseUrl => _baseUrl;

  @override
  Future<T?> get<T>(ApiPath path, {Map<String, dynamic>? queryParameters}) {
    return _client.get<T>(path.index.toString(), queryParameters: queryParameters).then((resp) => resp.data);
  }

  @override
  Future<T?> post<T>(ApiPath path, {Object? data}) {
    return _client.post<T>(path.index.toString(), data: data).then((resp) => resp.data);
  }

  @override
  Future<T?> put<T>(ApiPath path, {Object? data}) {
    return _client.put<T>(path.index.toString(), data: data).then((resp) => resp.data);
  }

  @override
  Future<T?> delete<T>(ApiPath path, {Object? data}) {
    return _client.delete<T>(path.index.toString(), data: data).then((resp) => resp.data);
  }

  @override
  Stream<T> streamWithCallback<T, D>(Future<dynamic> future, T Function(D) callback) async* {
    final resp = await future as ResponseBody;
    yield* resp.stream.map((event) => callback(deserialize(event) as D));
  }
}
