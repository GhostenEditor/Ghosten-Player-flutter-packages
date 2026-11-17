import 'dart:async';

import 'package:flutter/services.dart';
import 'package:msgpack_dart/msgpack_dart.dart';

import 'client.dart';

const _pluginNamespace = 'com.ghosten.player/api';

class Client implements ApiClient {
  const Client._(this.baseUrl);

  static const _methodChannel = MethodChannel(_pluginNamespace);

  static Future<Client?> initialize() async {
    final port = await _methodChannel.invokeMethod<int>('initialized');
    if (port != null) {
      return Client._(Uri(scheme: 'http', host: '127.0.0.1', port: port));
    }
    return null;
  }

  @override
  final Uri baseUrl;

  @override
  Future<T?> get<T>(ApiPath path, {Map<String, dynamic>? queryParameters}) {
    return _send<T>(path, queryParameters);
  }

  @override
  Future<T?> post<T>(ApiPath path, {Object? data}) {
    return _send<T>(path, data as Map<String, dynamic>?);
  }

  @override
  Future<T?> put<T>(ApiPath path, {Object? data}) {
    return _send<T>(path, data as Map<String, dynamic>?);
  }

  @override
  Future<T?> delete<T>(ApiPath path, {Object? data}) {
    return _send<T>(path, data as Map<String, dynamic>?);
  }

  @override
  Stream<T> streamWithCallback<T, D>(Future<dynamic> future, T Function(D) callback) async* {
    final data = await future;
    final eventChannel = EventChannel('$_pluginNamespace/update/$data');
    yield* eventChannel.receiveBroadcastStream().map((event) => callback(deserialize(event as Uint8List) as D));
  }

  Future<T?> _send<T>(ApiPath path, [Map<String, dynamic>? data]) {
    return _methodChannel
        .invokeMethod<Uint8List>(path.toString(), {'data': serialize(data?.values)})
        .timeout(const Duration(seconds: 30))
        .then((value) {
          if (value?.isNotEmpty ?? false) {
            return deserialize(value!) as T;
          } else {
            return null;
          }
        })
        .catchError(
          (error) {
            throw PlatformException(code: '40800', message: (error as TimeoutException).message);
          },
          test: (error) {
            return error is TimeoutException;
          },
        );
  }
}
