import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yaki_pro/repositories/http_functions_repository.dart';

ResponseBody _json(int status, Object body, {String? cookie}) =>
    ResponseBody.fromString(
      jsonEncode(body),
      status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
        if (cookie != null) 'set-cookie': [cookie],
      },
    );

class _RecordingAdapter implements HttpClientAdapter {
  final requests = <RequestOptions>[];
  ResponseBody Function(RequestOptions request) respond = (_) =>
      _json(200, {'ok': true});

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    return respond(options);
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  late Directory tempDir;
  late int pathCalls;

  setUp(() async {
    dotenv.testLoad(fileInput: 'YAKIPRO_API_URL=https://api.example');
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
      expect(dio.options.headers.containsKey('yakihonne-api-key'), isFalse);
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

  group('no API key', () {
    late _RecordingAdapter adapter;

    Future<void> start(String extraEnv) async {
      dotenv.testLoad(
        fileInput: 'YAKIPRO_API_URL=https://api.example\n$extraEnv',
      );
      adapter = _RecordingAdapter();
      (await HttpFunctionsRepository.getDio()).httpClientAdapter = adapter;
      (await HttpFunctionsRepository.getYakiProDio()).httpClientAdapter =
          adapter;
    }

    void expectNoKey(RequestOptions request) {
      expect(
        request.headers.keys.map((k) => k.toLowerCase()),
        isNot(contains('yakihonne-api-key')),
      );
      expect(request.uri.queryParameters, isNot(contains('api_key')));
      expect(request.headers.values.join(), isNot(contains('old-key')));
      expect(request.uri.toString(), isNot(contains('old-key')));
    }

    for (final (name, env) in [
      ('missing', ''),
      ('still in the env', 'YAKIPRO_API_KEY=old-key'),
    ]) {
      test('login and payment stream work when the key is $name', () async {
        await start(env);
        adapter.respond = (request) => request.path == '/api/v1/login'
            ? _json(200, {'ok': true}, cookie: 'session=test; Path=/')
            : request.path.startsWith('/api/lightning/')
            ? ResponseBody.fromString('data: {"status":"paid"}\n\n', 200)
            : _json(200, {'ok': true});

        await HttpFunctionsRepository.get('https://x.example/a');
        await HttpFunctionsRepository.yakiProLogin(
          pubkey: 'pubkey',
          password: 'password',
        );
        final events =
            await HttpFunctionsRepository.yakiProLightningPaymentStream(
              'pubkey',
            ).toList();

        expect(events, [
          {'status': 'paid'},
        ]);
        expect(adapter.requests, hasLength(3));
        adapter.requests.forEach(expectNoKey);
        expect(
          adapter.requests.last.uri.toString(),
          'https://api.example/api/lightning/payment-stream/pubkey',
        );
        expect(adapter.requests.last.headers['cookie'], 'session=test');
        expect(adapter.requests.last.receiveTimeout, Duration.zero);
      });
    }

    for (final status in [401, 403, 429, 503]) {
      test('a $status answer reaches the payment sheet as an error', () async {
        await start('');
        adapter.respond = (_) => _json(status, {'message': 'refused'});

        await expectLater(
          HttpFunctionsRepository.yakiProLightningPaymentStream('pubkey'),
          emitsInOrder([
            emitsError(
              isA<DioException>().having(
                (e) => e.response?.statusCode,
                'status',
                status,
              ),
            ),
            emitsDone,
          ]),
        );
        expect(adapter.requests, hasLength(1));
      });
    }

    test('closing the payment sheet closes the connection', () async {
      await start('');
      final cancelled = Completer<void>();
      final body = StreamController<Uint8List>(onCancel: cancelled.complete);
      adapter.respond = (_) => ResponseBody(body.stream, 200);
      final waiting = Completer<void>();

      final sub = HttpFunctionsRepository.yakiProLightningPaymentStream(
        'pubkey',
      ).listen((_) => waiting.complete());
      body.add(utf8.encode('data: {"status":"waiting"}\n\n'));
      await waiting.future;
      unawaited(sub.cancel());

      await cancelled.future.timeout(const Duration(seconds: 2));
    });

    test('no network and a refused login fail without a session', () async {
      await start('');
      adapter.respond = (_) => throw const SocketException('offline');
      await expectLater(
        HttpFunctionsRepository.yakiProLightningPaymentStream('pubkey'),
        emitsInOrder([emitsError(isA<DioException>()), emitsDone]),
      );

      adapter.respond = (_) => _json(401, {'message': 'refused'});
      expect(
        await HttpFunctionsRepository.yakiProLogin(
          pubkey: 'pubkey',
          password: 'password',
        ),
        (user: null, isRefused: true),
      );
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
