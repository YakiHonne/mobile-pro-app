import 'dart:io';
import 'dart:typed_data';

import 'package:share_plus/share_plus.dart';

/// Creates a private operation directory so concurrent handoffs never overwrite
/// another file. The callback must finish consuming the file before returning.
Future<bool> handoffTemporaryFile({
  required Directory temporaryRoot,
  required String fileName,
  required Uint8List bytes,
  required Future<bool> Function(File file) handoff,
  Future<void> Function(File file, Uint8List bytes)? write,
}) async {
  if (fileName.isEmpty ||
      fileName == '.' ||
      fileName == '..' ||
      fileName.contains('/') ||
      fileName.contains('\\')) {
    return false;
  }
  Directory? operation;
  try {
    operation = await temporaryRoot.createTemp('yaki-handoff-');
    final file = File('${operation.path}/$fileName');
    if (write == null) {
      await file.writeAsBytes(bytes, flush: true);
    } else {
      await write(file, bytes);
    }
    return await handoff(file);
  } catch (_) {
    return false;
  } finally {
    if (operation != null) {
      try {
        await operation.delete(recursive: true);
      } catch (_) {
        // Best effort: the OS can remove temporary files later.
      }
    }
  }
}

/// "selected" means a share action was chosen, not that a backup is recoverable.
enum TextFileShareOutcome { selected, cancelled, failed }

Future<TextFileShareOutcome> handoffTextFile({
  required Directory temporaryRoot,
  required String fileName,
  required Uint8List bytes,
  required Future<ShareResultStatus> Function(File file) share,
}) async {
  ShareResultStatus? status;
  final selected = await handoffTemporaryFile(
    temporaryRoot: temporaryRoot,
    fileName: fileName,
    bytes: bytes,
    handoff: (file) async {
      status = await share(file);
      return status == ShareResultStatus.success;
    },
  );
  if (selected) return TextFileShareOutcome.selected;
  if (status == ShareResultStatus.dismissed) {
    return TextFileShareOutcome.cancelled;
  }
  return TextFileShareOutcome.failed;
}
