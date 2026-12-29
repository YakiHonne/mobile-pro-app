import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yaki_pro/repositories/http_functions_repository.dart';

class _Adapter implements HttpClientAdapter {
  int status = 200;
  Object body = const <String, dynamic>{};
  bool isOffline = false;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    if (isOffline) {
      throw DioException.connectionError(
        requestOptions: options,
        reason: 'offline',
      );
    }
    return ResponseBody.fromString(
      jsonEncode(body),
      status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  late Directory directory;
  late _Adapter adapter;

  setUp(() async {
    dotenv.testLoad(fileInput: 'YAKIPRO_API_URL=https://api.example');
    directory = await Directory.systemTemp.createTemp('yp19');
    HttpFunctionsRepository.documentsPath = () async => directory.path;
    HttpFunctionsRepository.dispose();
    adapter = _Adapter();
    (await HttpFunctionsRepository.getYakiProDio()).httpClientAdapter = adapter;
  });

  tearDown(() async {
    HttpFunctionsRepository.dispose();
    await directory.delete(recursive: true);
  });

  test('only a clear no from the server counts as refused', () async {
    for (final (status, isRefused) in [
      (400, true),
      (401, true),
      (409, true),
      (408, false),
      (500, false),
      (503, false),
    ]) {
      adapter
        ..status = status
        ..body = {'reason': 'no'};
      final wallet = await HttpFunctionsRepository.createLightningWallet('a');
      expect(wallet.refused, isRefused, reason: '$status');
      expect(wallet.rejected, isTrue, reason: '$status');
      expect(wallet.nwc, isNull);
    }
  });

  test('no connection or an unreadable answer is not refused', () async {
    final unreadable = await HttpFunctionsRepository.createLightningWallet('a');
    expect((unreadable.refused, unreadable.rejected), (false, false));

    adapter.isOffline = true;
    final offline = await HttpFunctionsRepository.createLightningWallet('a');
    expect((offline.refused, offline.rejected), (false, true));
  });

  test('a created wallet is returned', () async {
    adapter.body = {'connectionSecret': 'secret'};
    final wallet = await HttpFunctionsRepository.createLightningWallet('a');
    expect(wallet.nwc, 'secret');
    expect(wallet.lightningAddress, 'a@wallet.yakihonne.com');
    expect(wallet.refused, isFalse);
  });
}
