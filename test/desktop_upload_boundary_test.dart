import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:yaki_pro/common/media_handler/media_handler.dart';
import 'package:yaki_pro/globals.dart';
import 'package:yaki_pro/i18n/translations/translations.g.dart';
import 'package:yaki_pro/logic/media_servers_cubit/media_servers_cubit.dart';
import 'package:yaki_pro/logic/theme_cubit/theme_cubit.dart';
import 'package:yaki_pro/repositories/localdatabase_repository.dart';
import 'package:yaki_pro/routes/navigator.dart';
import 'package:yaki_pro/views/media/widgets/media_uploader.dart';

void main() {
  testWidgets('desktop upload boundaries reject synthetic data before IO', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    localDatabaseRepository = LocalDatabaseRepository();
    final theme = ThemeCubit();
    final servers = MediaServersCubit();
    addTearDown(theme.close);
    addTearDown(servers.close);
    await tester.pumpWidget(
      TranslationProvider(
        child: BlocProvider.value(
          value: theme,
          child: MaterialApp(
            navigatorKey: YNavigator.navigatorKey,
            home: const Scaffold(body: MediaUploader()),
          ),
        ),
      ),
    );
    expect(find.text(t.desktop_media_files_unavailable), findsOneWidget);
    final absent = File('/nonexistent/synthetic-file');
    expect(await servers.uploadMedia(file: absent), isEmpty);
    expect(
      await servers.uploadMediaFromUint8List(
        imageData: Uint8List.fromList([0, 255]),
      ),
      isNull,
    );
    expect(await MediaHandler.uploadMediaFileFromData('invalid'), isNull);
    expect(await MediaHandler.uploadMedia(absent), isNull);
    var pasted = false;
    await servers.pasteImage(() {
      pasted = true;
    }, null);
    expect(pasted, isTrue);
    await tester.pump();
    await tester.pump(const Duration(seconds: 5));
    await tester.pump(const Duration(seconds: 1));
  });
}
