import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_quill/flutter_quill.dart'
    show FlutterQuillLocalizations;
import 'package:yaki_pro/views/write_article/article_editor_screen.dart';
import 'package:yaki_pro/views/widgets/app_video_player/video_download.dart'
    as app_video;
import 'package:yaki_pro/views/widgets/media_components/video_download.dart'
    as media_video;
import 'package:yaki_pro/views/write_article/widgets/ai_toolbar_section.dart';
import 'desktop_article_editor_integration_test.dart'
    show FixtureDraftRepository, FixtureSigner;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:yaki_pro/globals.dart';
import 'package:yaki_pro/logic/theme_cubit/theme_cubit.dart';
import 'package:yaki_pro/repositories/localdatabase_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yaki_pro/common/media_handler/media_handler.dart';
import 'package:yaki_pro/common/functions/functions_set.dart';
import 'package:open_filex/open_filex.dart';
import 'package:yaki_pro/i18n/translations/translations.g.dart';
import 'package:yaki_pro/routes/navigator.dart';
import 'package:yaki_pro/utils/enums.dart';

void main() {
  testWidgets('desktop picker and gallery saves report unavailable', (
    tester,
  ) async {
    expect(Platform.isMacOS || Platform.isWindows || Platform.isLinux, isTrue);
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    localDatabaseRepository = LocalDatabaseRepository();
    final theme = ThemeCubit();
    addTearDown(theme.close);
    await tester.pumpWidget(
      TranslationProvider(
        child: BlocProvider.value(
          value: theme,
          child: MaterialApp(
            navigatorKey: YNavigator.navigatorKey,
            home: const Scaffold(body: Text('Synthetic fixture')),
          ),
        ),
      ),
    );
    expect(await MediaHandler.selectMedia(MediaType.gallery), isNull);
    expect(await MediaHandler.selectMedia(MediaType.cameraImage), isNull);
    expect(await MediaHandler.selectMedia(MediaType.cameraVideo), isNull);
    await tester.pump();
    expect(find.text(t.desktop_media_files_unavailable), findsOneWidget);
    expect(await MediaHandler.selectMultiMedia(), isNull);
    expect(await selectGalleryImage(), isNull);
    await MediaHandler.saveNetworkImage('not-a-real-url');
    await MediaHandler.saveNetworkVideo('not-a-real-url');
    await tester.pump();
    expect(find.text(t.desktop_media_files_unavailable), findsOneWidget);
    expect(
      await exportKeysToUserDirectory(
        publicKey: 'synthetic',
        secretKey: 'synthetic',
      ),
      ResultType.error,
    );
    await tester.pump();
    expect(find.text(t.desktop_file_export_unavailable), findsOneWidget);
    await tester.pump(const Duration(seconds: 4));
    await tester.pump(const Duration(seconds: 1));
  });
  testWidgets('desktop article export shows unavailable without writing', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    localDatabaseRepository = LocalDatabaseRepository();
    final theme = ThemeCubit();
    addTearDown(theme.close);
    currentSigner = FixtureSigner();
    nostrRepository = FixtureDraftRepository();
    addTearDown(() => currentSigner = null);
    await tester.pumpWidget(
      TranslationProvider(
        child: BlocProvider.value(
          value: theme,
          child: MaterialApp(
            navigatorKey: YNavigator.navigatorKey,
            localizationsDelegates: const [FlutterQuillLocalizations.delegate],
            home: const Scaffold(body: ArticleEditorScreen()),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    tester
        .widget<AiToolbarSection>(find.byType(AiToolbarSection))
        .onExportPdf();
    await tester.pump();
    expect(find.text(t.desktop_file_export_unavailable), findsOneWidget);
    await tester.pump(const Duration(seconds: 4));
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpWidget(const SizedBox.shrink());
  });
  testWidgets(
    'desktop video save sheets show unavailable instead of progress',
    (tester) async {
      for (final sheet in [
        const app_video.VideoDownload(url: 'synthetic'),
        const media_video.VideoDownload(url: 'synthetic'),
      ]) {
        await tester.pumpWidget(
          TranslationProvider(
            child: MaterialApp(home: Scaffold(body: sheet)),
          ),
        );
        await tester.pump();
        expect(find.text(t.desktop_media_files_unavailable), findsOneWidget);
        expect(find.byType(CircularProgressIndicator), findsNothing);
      }
    },
  );
}
