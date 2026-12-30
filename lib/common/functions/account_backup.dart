import 'dart:convert';
import 'dart:typed_data';

import 'package:bip340/bip340.dart' show getPublicKey;
import 'package:file_picker/file_picker.dart';
import 'package:nostr_core_enhanced/nostr/nostr.dart';

import '../../models/wallet_model.dart';
import '../../utils/bot_toast_util.dart';
import '../../utils/desktop_platform.dart';
import '../../utils/utils.dart';

String accountBackupText({
  required String privateKey,
  List<NwcWalletModel> wallets = const [],
}) => [
  t.backup_file_note,
  '-----\n${Nip19.encodePubkey(getPublicKey(privateKey))}'
      '\n${Nip19.encodePrivkey(privateKey)}',
  for (final w in wallets) '-----\n${w.lud16}\n${w.connectionString}',
].join('\n');

typedef BackupSaver =
    Future<TextFileShareOutcome> Function(String fileName, String content);

/// Replaced in tests, which have no share sheet or save dialog.
BackupSaver backupSaver = _save;

/// Saves the account's secrets as one text file, where the user chooses.
/// Reports false when the user cancelled or it failed.
Future<bool> saveAccountBackup({
  required String privateKey,
  List<NwcWalletModel> wallets = const [],
}) async {
  final outcome = await backupSaver(
    'yakipro-backup.txt',
    accountBackupText(privateKey: privateKey, wallets: wallets),
  );
  if (outcome == TextFileShareOutcome.failed) {
    BotToastUtils.showError(t.backup_failed);
  }
  return outcome == TextFileShareOutcome.selected;
}

/// A computer gets a save dialog: its share menu has no plain "save", and Linux
/// has none at all.
Future<TextFileShareOutcome> _save(String fileName, String content) async {
  if (!isDesktopPlatform) {
    return shareTextFile(fileName: fileName, content: content);
  }
  try {
    final path = await FilePicker.platform.saveFile(
      fileName: fileName,
      bytes: Uint8List.fromList(utf8.encode(content)),
    );
    return path == null
        ? TextFileShareOutcome.cancelled
        : TextFileShareOutcome.selected;
  } catch (e) {
    lg.i('saveAccountBackup: ${e.runtimeType}');
    return TextFileShareOutcome.failed;
  }
}
