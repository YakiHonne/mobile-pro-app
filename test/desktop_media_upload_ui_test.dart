import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yaki_pro/i18n/translations/translations.g.dart';
import 'package:yaki_pro/logic/blossom_cubit/blossom_cubit.dart';
import 'package:yaki_pro/repositories/blossom_repository.dart';
import 'package:yaki_pro/views/media/widgets/media_uploader.dart';
import 'package:yaki_pro/views/media/widgets/media_summary_header.dart';

class _Picker extends FilePicker {
  _Picker(this.path);
  final String path;
  @override
  Future<FilePickerResult?> pickFiles({
    String? dialogTitle,
    String? initialDirectory,
    FileType type = FileType.any,
    List<String>? allowedExtensions,
    Function(FilePickerStatus)? onFileLoading,
    bool allowCompression = false,
    int compressionQuality = 0,
    bool allowMultiple = false,
    bool withData = false,
    bool withReadStream = false,
    bool lockParentWindow = false,
    bool readSequential = false,
  }) async {
    expect(type, FileType.media);
    return FilePickerResult([
      PlatformFile(path: path, name: 'sample.mp4', size: 3),
    ]);
  }
}

class _Cubit extends BlossomCubit {
  _Cubit()
    : super(
        repository: BlossomRepository(),
        blossomServers: ['https://example.invalid'],
        pubkey: 'synthetic',
      );
  List<int>? uploaded;
  @override
  Future<void> loadMedia({String? targetServer}) async {}
  @override
  Future<void> uploadMedia({
    required List<int> fileBytes,
    required String filePath,
    required String mimeType,
    required List<String> targetServers,
  }) async {
    uploaded = fileBytes;
    expect(mimeType, 'video/mp4');
    expect(targetServers, ['https://example.invalid']);
  }
}

void main() {
  testWidgets('upload aligns with media search', (tester) async {
    final cubit = _Cubit();
    addTearDown(cubit.close);
    var opened = false;
    await tester.pumpWidget(
      TranslationProvider(
        child: BlocProvider<BlossomCubit>.value(
          value: cubit,
          child: MaterialApp(
            home: Scaffold(
              body: Center(
                child: SizedBox(
                  width: 500,
                  child: MediaSummaryHeader(
                    state: cubit.state,
                    onUpload: () => opened = true,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    final search = tester.getRect(find.byType(TextField));
    final upload = tester.getRect(
      find.widgetWithText(TextButton, t.media_upload),
    );
    expect(upload.left, greaterThan(search.right));
    expect(upload.height, search.height);
    await tester.tap(find.widgetWithText(TextButton, t.media_upload));
    expect(opened, isTrue);
  });
  testWidgets('desktop selects a synthetic file and passes it to upload', (
    tester,
  ) async {
    final dir = Directory.systemTemp.createTempSync('yaki-media-test-');
    addTearDown(() => dir.deleteSync(recursive: true));
    final file = File('${dir.path}/sample.mp4');
    file.writeAsBytesSync([1, 2, 3]);
    FilePicker.platform = _Picker(file.path);
    final cubit = _Cubit();
    addTearDown(cubit.close);
    await tester.pumpWidget(
      TranslationProvider(
        child: BlocProvider<BlossomCubit>.value(
          value: cubit,
          child: MaterialApp(
            home: Scaffold(
              body: Builder(
                builder: (context) => TextButton(
                  onPressed: () => showDialog<void>(
                    context: context,
                    builder: (_) => BlocProvider<BlossomCubit>.value(
                      value: cubit,
                      child: const Dialog(child: MediaUploader()),
                    ),
                  ),
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(t.media_pick_file));
    await tester.pumpAndSettle();
    expect(find.text('sample.mp4'), findsOneWidget);
    await tester.runAsync(() async {
      await tester.tap(find.text(t.media_upload.toUpperCase()));
      for (var i = 0; i < 100 && cubit.uploaded == null; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
    });
    await tester.pumpAndSettle();
    expect(cubit.uploaded, [1, 2, 3]);
  });
}
