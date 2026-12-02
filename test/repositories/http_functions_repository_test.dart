import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yaki_pro/repositories/http_functions_repository.dart';

class _RecordingAdapter implements HttpClientAdapter {
  final requests = <RequestOptions>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    return ResponseBody.fromString(
      '{"ok":true}',
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  late Directory tempDir;
  late int pathCalls;

  setUp(() async {
    dotenv.testLoad(
      fileInput: 'YAKIPRO_API_KEY=key\nYAKIPRO_API_URL=https://api.example',
    );
    tempDir = await Directory.systemTemp.createTemp('http_repo_test');
    pathCalls = 0;
    HttpFunctionsRepository.documentsPath = () async {
      pathCalls++;
      await Future<void>.delayed(const Duration(milliseconds: 10));
      return tempDir.path;
    };
    HttpFunctionsRepository.dispose();
  });

  tearDown(() async {
    HttpFunctionsRepository.dispose();
    await tempDir.delete(recursive: true);
  });

  group('per-request headers', () {
    late Dio dio;
    late _RecordingAdapter adapter;

    setUp(() async {
      dio = await HttpFunctionsRepository.getDio();
      adapter = _RecordingAdapter();
      dio.httpClientAdapter = adapter;
    });

    void expectHeaderIsolated() {
      expect(adapter.requests, hasLength(1));
      expect(adapter.requests.single.headers['x-test'], 'one');
      expect(dio.options.headers.containsKey('x-test'), isFalse);
      expect(dio.options.headers['yakihonne-api-key'], 'key');
    }

    test('get', () async {
      await HttpFunctionsRepository.get('https://x.example/a', null, {
        'x-test': 'one',
      });
      expectHeaderIsolated();
    });

    test('getStr', () async {
      await HttpFunctionsRepository.getStr('https://x.example/a', null, {
        'x-test': 'one',
      });
      expectHeaderIsolated();
    });

    test('getSpecified', () async {
      await HttpFunctionsRepository.getSpecified('https://x.example/a', null, {
        'x-test': 'one',
      });
      expectHeaderIsolated();
    });

    test('post', () async {
      await HttpFunctionsRepository.post(
        'https://x.example/a',
        {'a': 1},
        {'x-test': 'one'},
      );
      expectHeaderIsolated();
    });

    test('a later request without headers does not inherit them', () async {
      await HttpFunctionsRepository.get('https://x.example/a', null, {
        'x-test': 'one',
      });
      await HttpFunctionsRepository.get('https://x.example/b');

      expect(adapter.requests, hasLength(2));
      expect(adapter.requests.last.headers.containsKey('x-test'), isFalse);
    });
  });

  group('Dio memoization', () {
    test('concurrent first callers share one instance and one init', () async {
      final dios = await Future.wait([
        HttpFunctionsRepository.getDio(),
        HttpFunctionsRepository.getDio(),
        HttpFunctionsRepository.getDio(),
      ]);

      expect(dios[1], same(dios[0]));
      expect(dios[2], same(dios[0]));
      expect(pathCalls, 1);
      expect(await HttpFunctionsRepository.getDio(), same(dios[0]));
    });

    test(
      'getSmDio memoizes separately with its own cookie directory',
      () async {
        final results = await Future.wait([
          HttpFunctionsRepository.getSmDio(),
          HttpFunctionsRepository.getSmDio(),
          HttpFunctionsRepository.getDio(),
        ]);

        expect(results[1], same(results[0]));
        expect(results[2], isNot(same(results[0])));
        expect(pathCalls, 2);
      },
    );

    test('getYakiProDio memoizes and yakiProResetDio resets it', () async {
      final first = await Future.wait([
        HttpFunctionsRepository.getYakiProDio(),
        HttpFunctionsRepository.getYakiProDio(),
      ]);
      expect(first[1], same(first[0]));
      expect(pathCalls, 1);

      await HttpFunctionsRepository.yakiProResetDio();

      final second = await HttpFunctionsRepository.getYakiProDio();
      expect(second, isNot(same(first[0])));
      expect(pathCalls, 2);
    });

    test('a failed init is not cached', () async {
      var fail = true;
      HttpFunctionsRepository.documentsPath = () async {
        pathCalls++;
        if (fail) throw const FileSystemException('unavailable');
        return tempDir.path;
      };

      await expectLater(
        HttpFunctionsRepository.getDio(),
        throwsA(isA<FileSystemException>()),
      );

      fail = false;
      final dio = await HttpFunctionsRepository.getDio();
      expect(await HttpFunctionsRepository.getDio(), same(dio));
      expect(pathCalls, 2);
    });
  });
}
