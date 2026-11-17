import 'dart:io';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:yaki_pro/desktop/desktop_profile_lease.dart';

void main() {
  late Directory directory;

  setUp(() async {
    directory = await Directory.systemTemp.createTemp('yaki-profile-test-');
  });

  tearDown(() async {
    await directory.delete(recursive: true);
  });

  test('a second local lease is rejected until release', () async {
    final lease = await DesktopProfileLease.acquire(directory);
    await expectLater(DesktopProfileLease.acquire(directory), throwsStateError);
    await lease.release();
    final next = await DesktopProfileLease.acquire(directory);
    await next.release();
  });

  test('a symbolic-link lock file is rejected', () async {
    final target = File('${directory.path}/target');
    await target.writeAsString('fixture');
    await Link('${directory.path}/identity-profile.lock').create(target.path);
    await expectLater(DesktopProfileLease.acquire(directory), throwsStateError);
    expect(await target.readAsString(), 'fixture');
  }, skip: Platform.isWindows);

  test(
    'a separate process cannot acquire the locked profile',
    () async {
      final lease = await DesktopProfileLease.acquire(directory);
      try {
        final result = await Process.run('/usr/bin/python3', [
          '-c',
          'import fcntl,sys\nf=open(sys.argv[1],"a")\ntry:\n fcntl.lockf(f, fcntl.LOCK_EX | fcntl.LOCK_NB)\nexcept BlockingIOError:\n sys.exit(7)\nsys.exit(0)',
          '${directory.path}/identity-profile.lock',
        ]);
        expect(result.exitCode, 7);
      } finally {
        await lease.release();
      }
    },
    skip: !Platform.isMacOS || !File('/usr/bin/python3').existsSync(),
  );

  test(
    'another process holding the lock causes a bounded acquisition failure',
    () async {
      final process = await Process.start('/usr/bin/python3', [
        '-u',
        '-c',
        'import fcntl,sys,time\nf=open(sys.argv[1],"a")\nfcntl.lockf(f,fcntl.LOCK_EX)\nprint("ready",flush=True)\ntime.sleep(10)',
        '${directory.path}/identity-profile.lock',
      ]);
      try {
        expect(
          await process.stdout
              .transform(utf8.decoder)
              .transform(const LineSplitter())
              .first,
          'ready',
        );
        final clock = Stopwatch()..start();
        await expectLater(
          DesktopProfileLease.acquire(
            directory,
            timeout: const Duration(milliseconds: 150),
            retryDelay: const Duration(milliseconds: 20),
          ),
          throwsStateError,
        );
        expect(clock.elapsed, lessThan(const Duration(seconds: 3)));
      } finally {
        process.kill();
        await process.exitCode;
      }
    },
    skip: !Platform.isMacOS || !File('/usr/bin/python3').existsSync(),
  );
  test(
    'a process termination releases its advisory lock',
    () async {
      final process = await Process.start('/usr/bin/python3', [
        '-u',
        '-c',
        'import fcntl,sys,time\nf=open(sys.argv[1],"a")\nfcntl.lockf(f,fcntl.LOCK_EX)\nprint("ready",flush=True)\ntime.sleep(30)',
        '${directory.path}/identity-profile.lock',
      ]);
      try {
        expect(
          await process.stdout
              .transform(utf8.decoder)
              .transform(const LineSplitter())
              .first,
          'ready',
        );
        process.kill();
        await process.exitCode;
        final lease = await DesktopProfileLease.acquire(
          directory,
          timeout: const Duration(seconds: 1),
        );
        await lease.release();
      } finally {
        process.kill();
        await process.exitCode;
      }
    },
    skip: !Platform.isMacOS || !File('/usr/bin/python3').existsSync(),
  );
}
