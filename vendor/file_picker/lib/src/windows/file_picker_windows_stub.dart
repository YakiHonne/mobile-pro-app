import 'package:file_picker/file_picker.dart';

class FilePickerWindows extends FilePicker {
  FilePickerWindows() : assert(false);

  static void registerWith() {
    // No-op on non-Windows platforms.
  }
}
