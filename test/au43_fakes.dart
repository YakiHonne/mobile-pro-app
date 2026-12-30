import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nostr_core_enhanced/nostr/event_signer/remote_event_signer.dart';
import 'package:nostr_core_enhanced/nostr/nostr.dart';
import 'package:nostr_core_enhanced/pomegranate/pomegranate.dart';
import 'package:yaki_pro/logic/settings_cubit/settings_cubit.dart';
import 'package:yaki_pro/repositories/http_functions_repository.dart';
import 'package:yaki_pro/utils/utils.dart';

final _checker = Keychain.generate().public;

/// Our server behind the real HTTP code. A null status means no connection.
class FakeApi implements HttpClientAdapter {
  int? online = 200;
  int? login = 200;
  int? status = 200;
  bool isBlocked = false;
  bool isPaid = false;
  bool isHtml = false;
  final calls = <String>[];
  Completer<void>? hold;
  String heldPath = '';

  Future<void> install() async {
    dotenv.testLoad(
      fileInput:
          'YAKIPRO_API_URL=https://api.example\nYAKIPRO_CHECKER_PUBKEY=$_checker',
    );
    final directory = await Directory.systemTemp.createTemp('au43');
    HttpFunctionsRepository.documentsPath = () async => directory.path;
    HttpFunctionsRepository.dispose();
    (await HttpFunctionsRepository.getYakiProDio()).httpClientAdapter = this;
    addTearDown(() {
      HttpFunctionsRepository.dispose();
      directory.deleteSync(recursive: true);
    });
  }

  Future<void> reached(String path) async {
    while (!calls.contains(path)) {
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
  }

  int count(String path) => calls.where((c) => c == path).length;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final path = options.path.split('/').last;
    calls.add(path);
    if (path == heldPath) await hold?.future;
    final code = switch (path) {
      'online' => online,
      'login' => login,
      'subscription-status' => status,
      _ => 200,
    };
    if (code == null) {
      throw DioException.connectionError(
        requestOptions: options,
        reason: 'offline',
      );
    }
    if (path == 'login' && code == 200) online = status = 200;
    final pubkey = currentSigner?.getPublicKey();
    return ResponseBody.fromString(
      jsonEncode({
        'pubkey': pubkey,
        'active': isPaid,
        'plan': isPaid ? 'premium' : 'free',
        'access_blocked': isBlocked,
      }),
      code,
      headers: {
        Headers.contentTypeHeader: [
          isHtml ? 'text/html' : Headers.jsonContentType,
        ],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

/// A made-up account whose key is on the device.
EventSigner newLocalSigner() {
  final keys = Keychain.generate();
  return Bip340EventSigner(keys.private, keys.public);
}

/// A signer outside the app that answers as it is told.
class FakeRemoteSigner implements EventSigner {
  FakeRemoteSigner(this.answer);
  final Future<String?> Function(String message) answer;
  @override
  String getPublicKey() => 'b' * 64;
  @override
  bool canSign() => true;
  @override
  Future<String?> encrypt44(String msg, String destPubKey, {String? id}) =>
      answer(msg);
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class FakeAmber extends AmberEventSigner {
  FakeAmber() : super('a' * 64);
  int asked = 0;
  @override
  Future<String?> encrypt44(String msg, String destPubKey, {String? id}) async {
    asked++;
    return 'encrypted';
  }
}

class FakeSettings extends Cubit<SettingsState> implements SettingsCubit {
  FakeSettings({this.key, this.type})
    : super(
        const SettingsState(
          key: null,
          isExternalKey: false,
          externalKeyType: null,
          refreshSettingData: false,
          appClients: {},
        ),
      );

  @override
  String? key;
  ExternalKeyType? type;
  int logouts = 0;

  /// Fails right after the key is stored, like an interrupted sign-up.
  bool isInterrupted = false;

  @override
  bool get isExternalSignerKey => type != null;
  @override
  bool get isExternalSignerAmber =>
      type == null || type == ExternalKeyType.Amber;
  @override
  bool get isExternalGoogle => type == ExternalKeyType.Google;

  @override
  Future<void> onLogoutTap({
    bool routerBack = true,
    required Function() onPop,
  }) async => logouts++;

  @override
  Future<void> addAndChangeKey(
    String key,
    bool isExternalSigner, {
    bool fetchData = false,
    ExternalKeyType externalKeyType = ExternalKeyType.Bunker,
    RemoteEventSigner? remoteSigner,
    PomSetup? pomegranateSetup,
    bool Function()? isCurrentAttempt,
  }) async {
    this.key = key;
    if (isInterrupted) throw StateError('interrupted');
  }

  @override
  Future<void> saveAndUpdate({bool updateUI = true}) async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
