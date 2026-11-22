import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:yaki_pro/common/media_handler/temporary_upload.dart';

void main() {
  test(
    'temporary upload copies are isolated and cleaned on every outcome',
    () async {
      final root = await Directory.systemTemp.createTemp('yaki-upload-test-');
      addTearDown(() => root.delete(recursive: true));
      final source = File('${root.path}/source');
      await source.writeAsBytes([1, 2, 3]);
      final bytes = Uint8List.fromList([0, 255, 42]);
      final pending = Completer<void>();
      final seen = <String>[];
      Future<String> run() => withTemporaryUpload(
        root: root,
        bytes: bytes,
        extension: 'png',
        upload: (file) async {
          seen.add(file.path);
          expect(await file.readAsBytes(), bytes);
          await pending.future;
          return 'synthetic';
        },
      );
      final a = run();
      final b = run();
      while (seen.length < 2) {
        await Future<void>.delayed(Duration.zero);
      }
      expect(seen[0], isNot(seen[1]));
      pending.complete();
      expect(await Future.wait([a, b]), ['synthetic', 'synthetic']);
      expect(
        await withTemporaryUpload<String?>(
          root: root,
          bytes: bytes,
          upload: (_) async => null,
        ),
        isNull,
      );
      await expectLater(
        withTemporaryUpload<void>(
          root: root,
          bytes: bytes,
          upload: (_) async => throw StateError('upload'),
        ),
        throwsStateError,
      );
      await expectLater(
        withTemporaryUpload<void>(
          root: root,
          bytes: bytes,
          write: (file, _) async {
            await file.writeAsString('partial');
            throw StateError('write');
          },
          upload: (_) async {},
        ),
        throwsStateError,
      );
      expect(await root.list().map((e) => e.path).toList(), [source.path]);
      expect(await source.readAsBytes(), [1, 2, 3]);
    },
  );
}
