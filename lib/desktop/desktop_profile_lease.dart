import 'dart:io';

class DesktopProfileLease {
  DesktopProfileLease._(this._file);

  final RandomAccessFile _file;
  static bool _heldInIsolate = false;
  bool _released = false;

  static Future<DesktopProfileLease> acquire(
    Directory supportDirectory, {
    Duration timeout = const Duration(seconds: 5),
    Duration retryDelay = const Duration(milliseconds: 100),
  }) async {
    if (_heldInIsolate) throw StateError('Profile is already in use');
    _heldInIsolate = true;
    RandomAccessFile? handle;
    try {
      final canonicalPath = await supportDirectory.resolveSymbolicLinks();
      final file = File('$canonicalPath/identity-profile.lock');
      final type = await FileSystemEntity.type(file.path, followLinks: false);
      if (type != FileSystemEntityType.notFound &&
          type != FileSystemEntityType.file) {
        throw StateError('Invalid profile lock');
      }
      handle = await file.open(mode: FileMode.append);
      final elapsed = Stopwatch()..start();
      while (true) {
        try {
          await handle.lock(FileLock.exclusive);
          break;
        } on FileSystemException {
          if (elapsed.elapsed >= timeout) {
            throw StateError('Profile lock could not be acquired');
          }
          final remaining = timeout - elapsed.elapsed;
          await Future<void>.delayed(
            remaining < retryDelay ? remaining : retryDelay,
          );
        }
      }
      if (await FileSystemEntity.type(file.path, followLinks: false) !=
          FileSystemEntityType.file) {
        throw StateError('Invalid profile lock');
      }
      return DesktopProfileLease._(handle);
    } catch (_) {
      await handle?.close();
      _heldInIsolate = false;
      rethrow;
    }
  }

  Future<void> release() async {
    if (_released) return;
    _released = true;
    try {
      await _file.unlock();
    } finally {
      await _file.close();
      _heldInIsolate = false;
    }
  }
}
