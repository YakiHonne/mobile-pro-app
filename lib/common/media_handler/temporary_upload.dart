import 'dart:io';
import 'dart:typed_data';

/// Owns only its private temporary copy, never the user's selected source.
Future<T> withTemporaryUpload<T>({
  required Directory root,
  required Uint8List bytes,
  required Future<T> Function(File file) upload,
  Future<void> Function(File file, Uint8List bytes)? write,
  String extension = '',
}) async {
  final operation = await root.createTemp('yaki-upload-');
  try {
    if (extension.isNotEmpty &&
        !RegExp(r'^[a-zA-Z0-9]+$').hasMatch(extension)) {
      throw ArgumentError.value(extension, 'extension');
    }
    final file = File(
      '${operation.path}/media${extension.isEmpty ? '' : '.$extension'}',
    );
    if (write == null) {
      await file.writeAsBytes(bytes);
    } else {
      await write(file, bytes);
    }
    return await upload(file);
  } finally {
    try {
      await operation.delete(recursive: true);
    } catch (_) {
      // Best effort; a process crash or OS error can leave temporary data.
    }
  }
}
