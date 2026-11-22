import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:share_plus/share_plus.dart';
import 'package:yaki_pro/common/functions/temporary_file_handoff.dart';

void main() {
  late Directory root;
  setUp(() async => root = await Directory.systemTemp.createTemp('yaki-test-'));
  tearDown(() async => root.delete(recursive: true));

  test('preserves exact bytes and a same-named existing file', () async {
    final existing = File('${root.path}/备份.txt');
    await existing.writeAsString('keep');
    final bytes = Uint8List.fromList(utf8.encode('synthetic 雪\u0000content'));
    final result = await handoffTemporaryFile(
      temporaryRoot: root,
      fileName: '备份.txt',
      bytes: bytes,
      handoff: (file) async {
        expect(await file.readAsBytes(), bytes);
        expect(file.path, isNot(existing.path));
        return true;
      },
    );
    expect(result, isTrue);
    expect(await existing.readAsString(), 'keep');
    expect(await root.list().length, 1);
  });

  test('cleans up after cancellation and exceptions', () async {
    for (final throws in [false, true]) {
      final result = await handoffTemporaryFile(
        temporaryRoot: root,
        fileName: 'fixture.txt',
        bytes: Uint8List.fromList([0, 255, 42]),
        handoff: (_) async {
          if (throws) throw const FileSystemException('synthetic denial');
          return false;
        },
      );
      expect(result, isFalse);
      expect(await root.list().isEmpty, isTrue);
    }
  });

  test('rejects path traversal and missing or unwritable roots', () async {
    var called = false;
    Future<bool> handoff(File _) async => called = true;
    for (final name in ['../fixture', r'..\fixture', '.', '']) {
      expect(
        await handoffTemporaryFile(
          temporaryRoot: root,
          fileName: name,
          bytes: Uint8List(0),
          handoff: handoff,
        ),
        isFalse,
      );
    }
    final missing = Directory('${root.path}/missing');
    expect(
      await handoffTemporaryFile(
        temporaryRoot: missing,
        fileName: 'x',
        bytes: Uint8List(0),
        handoff: handoff,
      ),
      isFalse,
    );
    expect(called, isFalse);
  });
  test(
    'reports permission failure and cleans the operation directory',
    () async {
      var handoffCalled = false;
      final result = await handoffTemporaryFile(
        temporaryRoot: root,
        fileName: 'synthetic.txt',
        bytes: Uint8List.fromList([1, 2]),
        write: (_, _) async =>
            throw const FileSystemException('permission denied'),
        handoff: (_) async {
          handoffCalled = true;
          return true;
        },
      );
      expect(result, isFalse);
      expect(handoffCalled, isFalse);
      expect(await root.list().isEmpty, isTrue);
    },
  );

  test(
    'distinguishes share cancellation, failure and a selected action',
    () async {
      for (final pair in {
        ShareResultStatus.success: TextFileShareOutcome.selected,
        ShareResultStatus.dismissed: TextFileShareOutcome.cancelled,
        ShareResultStatus.unavailable: TextFileShareOutcome.failed,
      }.entries) {
        final result = await handoffTextFile(
          temporaryRoot: root,
          fileName: '备份.txt',
          bytes: Uint8List.fromList([0, 255]),
          share: (file) async {
            expect(await file.readAsBytes(), [0, 255]);
            return pair.key;
          },
        );
        expect(result, pair.value);
        expect(await root.list().isEmpty, isTrue);
      }
      final failed = await handoffTextFile(
        temporaryRoot: root,
        fileName: 'fixture.txt',
        bytes: Uint8List(0),
        share: (_) async => throw const FileSystemException('share failed'),
      );
      expect(failed, TextFileShareOutcome.failed);
      expect(await root.list().isEmpty, isTrue);
    },
  );

  test('concurrent handoffs do not overwrite or delete one another', () async {
    final firstEntered = Completer<File>();
    final release = Completer<void>();
    Future<bool> run(int value) => handoffTemporaryFile(
      temporaryRoot: root,
      fileName: 'same.txt',
      bytes: Uint8List.fromList([value]),
      handoff: (file) async {
        if (value == 1) {
          firstEntered.complete(file);
          await release.future;
        }
        expect(await file.readAsBytes(), [value]);
        return true;
      },
    );
    final first = run(1);
    final firstFile = await firstEntered.future;
    expect(await run(2), isTrue);
    expect(await firstFile.readAsBytes(), [1]);
    release.complete();
    expect(await first, isTrue);
    expect(await root.list().isEmpty, isTrue);
  });
}
