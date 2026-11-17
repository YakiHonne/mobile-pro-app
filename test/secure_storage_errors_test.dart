import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:yaki_pro/repositories/localdatabase_repository.dart';

class FakeSecureStorage implements FlutterSecureStorage {
  final values = <String, String>{};
  bool failRead = false;
  bool failWrite = false;
  bool changeBeforeFailure = false;
  bool discardWrite = false;
  bool failDelete = false;
  bool discardDeleteAll = false;

  @override
  Future<void> deleteAll({
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    if (!discardDeleteAll) values.clear();
    if (failDelete) throw StateError('delete failed');
  }

  @override
  Future<Map<String, String>> readAll({
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    if (failRead) throw StateError('read failed');
    return Map.of(values);
  }

  @override
  Future<String?> read({
    required String key,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    if (failRead) throw StateError('read failed');
    return values[key];
  }

  @override
  Future<void> write({
    required String key,
    required String? value,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    if ((!failWrite || changeBeforeFailure) && !discardWrite) {
      values[key] = value!;
    }
    if (failWrite) throw StateError('write failed');
  }

  @override
  Future<void> delete({
    required String key,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    if (!failDelete || changeBeforeFailure) values.remove(key);
    if (failDelete) throw StateError('delete failed');
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  test('missing secure key is distinct from a failed read', () async {
    final storage = FakeSecureStorage();
    final repository = LocalDatabaseRepository(storage: storage);
    expect(await repository.getNostrKey(), isNull);
    storage.failRead = true;
    await expectLater(repository.getNostrKey(), throwsStateError);
    storage.failRead = false;
    await expectLater(repository.setNostrKey('synthetic'), throwsStateError);
  });

  for (final changed in [false, true]) {
    test('write failure propagates when backend changed: $changed', () async {
      final storage = FakeSecureStorage()
        ..failWrite = true
        ..changeBeforeFailure = changed;
      final repository = LocalDatabaseRepository(storage: storage);
      await expectLater(repository.setNostrKey('synthetic'), throwsStateError);
      expect(await repository.getNostrKey(), changed ? 'synthetic' : null);
      storage.failWrite = false;
      await expectLater(repository.setNostrKey('second'), throwsStateError);
      expect(await repository.getNostrKey(), changed ? 'synthetic' : null);
    });
  }

  test('verification failure blocks later mutations', () async {
    final storage = FakeSecureStorage()..discardWrite = true;
    final repository = LocalDatabaseRepository(storage: storage);
    await expectLater(repository.setNostrKey('synthetic'), throwsStateError);
    storage.discardWrite = false;
    await expectLater(repository.setNostrKey('second'), throwsStateError);
    expect(await repository.getNostrKey(), isNull);
  });

  test('successful writes are read back', () async {
    final repository = LocalDatabaseRepository(storage: FakeSecureStorage());
    await repository.setNostrKey('synthetic');
    expect(await repository.getNostrKey(), 'synthetic');
  });

  test('a failed delete blocks queued mutations', () async {
    final storage = FakeSecureStorage();
    final repository = LocalDatabaseRepository(storage: storage);
    await repository.setNostrKey('synthetic');
    storage.failDelete = true;
    storage.changeBeforeFailure = true;
    final deletion = repository.deleteNostrKey();
    final nextWrite = repository.setNostrKey('second');
    await Future.wait([
      expectLater(deletion, throwsStateError),
      expectLater(nextWrite, throwsStateError),
    ]);
    expect(await repository.getNostrKey(), isNull);
  });

  test('reset verifies secure deletion before clearing preferences', () async {
    SharedPreferences.setMockInitialValues({'fixture': 'kept'});
    prefs = await SharedPreferences.getInstance();
    final storage = FakeSecureStorage()..discardDeleteAll = true;
    final repository = LocalDatabaseRepository(storage: storage);
    await repository.setNostrKey('synthetic');
    await expectLater(repository.clearAllData(), throwsStateError);
    expect(prefs.getString('fixture'), 'kept');
    await expectLater(repository.setNostrKey('second'), throwsStateError);
  });

  test('reset cannot bypass an uncertain secure store', () async {
    SharedPreferences.setMockInitialValues({'fixture': 'kept'});
    prefs = await SharedPreferences.getInstance();
    final storage = FakeSecureStorage()..failWrite = true;
    final repository = LocalDatabaseRepository(storage: storage);
    await expectLater(repository.setNostrKey('synthetic'), throwsStateError);
    storage.failWrite = false;
    await expectLater(repository.clearAllData(), throwsStateError);
    expect(prefs.getString('fixture'), 'kept');
  });
}
