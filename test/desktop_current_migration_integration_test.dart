import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:yaki_pro/desktop/identity_current_migration.dart';
import 'package:yaki_pro/globals.dart';
import 'package:yaki_pro/logic/settings_cubit/settings_cubit.dart';
import 'package:yaki_pro/models/settings_data.dart';
import 'package:yaki_pro/repositories/localdatabase_repository.dart';
import 'secure_storage_errors_test.dart' show FakeSecureStorage;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'migrated synthetic current identity reopens in desktop settings',
    () async {
      SharedPreferences.setMockInitialValues({
        'settings': jsonEncode(SettingData().toJson()),
      });
      prefs = await SharedPreferences.getInstance();
      final storage = FakeSecureStorage()
        ..values['nostr_key'] = 'a' * 64
        ..values['nostr_key_is_external'] = 'true'
        ..values['nostr_key_external_type'] = 'Bunker'
        ..values['remote_signers_map'] = '[]';
      final migration = IdentityCurrentMigration(
        read: (key) => storage.read(key: key),
        write: (key, value) => storage.write(key: key, value: value),
        delete: (key) => storage.delete(key: key),
        validate: (snapshot) {
          if (snapshot.key != 'a' * 64 ||
              !snapshot.isExternal ||
              snapshot.externalType != 'Bunker' ||
              snapshot.remoteSigners != '[]') {
            throw StateError('invalid synthetic identity');
          }
        },
      );
      await migration.migrate();
      localDatabaseRepository = LocalDatabaseRepository(storage: storage);
      final settings = SettingsCubit(blockLegacyMigration: true);
      await settings.init();
      expect(settings.key, 'a' * 64);
      expect(settings.isExternalSignerKey, isTrue);
      expect(await localDatabaseRepository.getRemoteSigners(), '[]');
      await settings.close();
    },
  );
}
