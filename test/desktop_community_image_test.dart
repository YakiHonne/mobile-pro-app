import 'dart:convert';
import 'dart:io';

import 'package:bot_toast/bot_toast.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
// ignore: depend_on_referenced_packages
import 'package:image_picker_platform_interface/image_picker_platform_interface.dart';
import 'package:nostr_core_enhanced/nostr/nostr.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:yaki_pro/logic/media_servers_cubit/media_servers_cubit.dart';
import 'package:yaki_pro/logic/theme_cubit/theme_cubit.dart';
import 'package:yaki_pro/repositories/localdatabase_repository.dart';
import 'package:yaki_pro/routes/navigator.dart';
import 'package:yaki_pro/utils/theme/theme.dart';
import 'package:yaki_pro/utils/utils.dart';
import 'package:yaki_pro/views/communities/widgets/manage/community_basics_fields.dart';

class _Picker extends ImagePickerPlatform {
  _Picker(this.answer);

  final Future<XFile?> Function() answer;

  @override
  Future<XFile?> getImageFromSource({
    required ImageSource source,
    ImagePickerOptions options = const ImagePickerOptions(),
  }) => answer();
}

class _Servers extends Cubit<MediaServersState> implements MediaServersCubit {
  _Servers()
    : super(
        const MediaServersState(
          isBlossomActive: true,
          blossomServers: [],
          regularServers: [],
          activeRegularServer: '',
          activeBlossomServer: '',
          enableMirroring: false,
        ),
      );

  final List<String> uploaded = [];
  Map<String, String> answer = {'url': 'https://media.test/picture.png'};

  @override
  Future<Map<String, String>> uploadMedia({
    required File file,
    Function(int, int)? onSendProgress,
    bool isAllowedOnDesktop = false,
  }) async {
    if (!isAllowedOnDesktop) return {};
    uploaded.add(file.path);
    return answer;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

EventSigner _signer() {
  final keys = Keychain.generate();
  return Bip340EventSigner(keys.private, keys.public);
}

void main() {
  setUp(() async {
    LocaleSettings.setLocaleSync(AppLocale.en);
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    localDatabaseRepository = LocalDatabaseRepository();
    currentSigner = _signer();
  });
  tearDown(() => currentSigner = null);

  group('picking', () {
    late _Servers servers;
    late int started;

    setUp(() {
      servers = _Servers();
      mediaServersCubit = servers;
      started = 0;
    });
    tearDown(() => servers.close());

    Future<String?> pick(
      WidgetTester tester,
      Future<XFile?> Function() answer,
    ) async {
      ImagePickerPlatform.instance = _Picker(answer);
      final theme = ThemeCubit();
      addTearDown(theme.close);
      await tester.pumpWidget(
        TranslationProvider(
          child: BlocProvider.value(
            value: theme,
            child: MaterialApp(
              theme: AppPreferredThemes.toFluid(AppPreferredThemes.dark()),
              navigatorKey: YNavigator.navigatorKey,
              builder: BotToastInit(),
              home: const Scaffold(),
            ),
          ),
        ),
      );
      final url = await pickCommunityImage(() => started++);
      await tester.pump();
      return url;
    }

    Future<void> clearToasts(WidgetTester tester) async {
      await tester.pump(const Duration(seconds: 10));
      await tester.pump(const Duration(seconds: 1));
    }

    testWidgets('uploads the chosen image', (tester) async {
      final url = await pick(tester, () async => XFile('/images/Me.PNG'));
      expect(url, 'https://media.test/picture.png');
      expect(servers.uploaded, ['/images/Me.PNG']);
      expect(started, 1);
    });

    testWidgets('nothing happens when none was chosen', (tester) async {
      expect(await pick(tester, () async => null), isNull);
      expect(servers.uploaded, isEmpty);
      expect(started, 0);
    });

    testWidgets('a type other apps can not show is refused', (tester) async {
      expect(await pick(tester, () async => XFile('/a/me.heic')), isNull);
      expect(find.text(t.cm_image_types), findsOne);
      expect(servers.uploaded, isEmpty);
      await clearToasts(tester);
    });

    testWidgets('says so when the file window fails', (tester) async {
      expect(await pick(tester, () async => throw StateError('x')), isNull);
      expect(find.text(t.errorSelectingMedia), findsOne);
      await clearToasts(tester);
    });

    testWidgets('tells a failed upload apart from none chosen', (tester) async {
      servers.answer = {};
      expect(await pick(tester, () async => XFile('/a/me.jpg')), '');
    });

    testWidgets('never uploads with an account switched to meanwhile', (
      tester,
    ) async {
      final url = await pick(tester, () async {
        currentSigner = _signer();
        return XFile('/a/me.jpg');
      });
      expect(url, isNull);
      expect(servers.uploaded, isEmpty);
    });
  });

  test('a real upload sends the image, signed by the account', () async {
    // The test binding answers every request itself.
    final overrides = HttpOverrides.current;
    HttpOverrides.global = null;
    addTearDown(() => HttpOverrides.global = overrides);
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));
    late HttpHeaders headers;
    late List<int> body;
    server.listen((request) async {
      headers = request.headers;
      body = await request.expand((chunk) => chunk).toList();
      request.response
        ..headers.set('content-type', 'application/json')
        ..write(jsonEncode({'url': 'https://media.test/done.png'}));
      await request.response.close();
    });
    final folder = await Directory.systemTemp.createTemp('community_image');
    addTearDown(() => folder.delete(recursive: true));
    final file = File('${folder.path}/me.png')..writeAsBytesSync([1, 2, 3]);
    final cubit = MediaServersCubit();
    addTearDown(cubit.close);
    final url = 'http://${server.address.host}:${server.port}';
    cubit.emit(
      cubit.state.copyWith(
        isBlossomActive: true,
        activeBlossomServer: url,
        blossomServers: [url],
        enableMirroring: false,
      ),
    );

    expect(await cubit.uploadMedia(file: file, isAllowedOnDesktop: true), {
      'url': 'https://media.test/done.png',
    });
    expect(body, [1, 2, 3]);
    expect(headers.value('content-type'), 'image/png');
    final auth = jsonDecode(
      utf8.decode(
        base64.decode(headers.value('authorization')!.split(' ').last),
      ),
    );
    expect(auth['pubkey'], currentSigner!.getPublicKey());
  });
}
