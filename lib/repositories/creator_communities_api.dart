import 'package:dio/dio.dart';
import 'package:nostr_core_enhanced/models/models.dart';
import 'package:nostr_core_enhanced/nostr/nostr.dart';

import '../models/creator_community_data.dart';
import '../utils/utils.dart';
import 'http_functions_repository.dart';

typedef CommunityApiAnswer = ({int status, Object? body});

typedef CommunityApiRequest =
    Future<CommunityApiAnswer> Function(
      String method,
      String path,
      Map<String, dynamic>? data,
    );

class CommunityApiResult {
  const CommunityApiResult.done(this.body) : error = null;
  const CommunityApiResult.failed([this.error = '']) : body = null;

  final Object? body;

  /// The API's own error code, empty when there was no usable answer.
  final String? error;

  bool get isDone => error == null;
}

/// The creator's side of subscriber communities on our API.
class CreatorCommunitiesApi {
  CreatorCommunitiesApi({
    CommunityApiRequest? request,
    Future<bool> Function()? renewSession,
  }) : _request = request ?? _send,
       _renewSession = renewSession ?? (() => yakiProAuthCubit.renewSession());

  static const _path = '/api/v1/creator';
  static const _premiumRelayPath = '/api/v1/premium-relay';

  final CommunityApiRequest _request;
  final Future<bool> Function() _renewSession;

  /// Null when the numbers are not known.
  Future<CreatorCommunitiesData?> load() async {
    final result = await _call('GET', 'communities');
    return result.isDone ? CreatorCommunitiesData.fromJson(result.body) : null;
  }

  /// [admins] is the relay-signed 39001. The API needs it for a community it
  /// does not know yet, because a private one hides that list from it.
  Future<CommunityApiResult> sendCodes(
    GroupId groupId, {
    required Event codes,
    Event? admins,
  }) => _call('POST', 'community-codes', {
    ..._community(groupId),
    'event': codes.toJson(),
    if (admins != null) 'admins_event': admins.toJson(),
  });

  Future<CommunityApiResult> sendSync(GroupId groupId, List<Event> events) =>
      _call('POST', 'community-sync', {
        ..._community(groupId),
        'events': [for (final event in events) event.toJson()],
      });

  Future<CommunityApiResult> saveSettings(
    GroupId groupId, {
    bool? isAutoSync,
    int? graceDays,
  }) => _call('POST', 'community-settings', {
    ..._community(groupId),
    'auto_sync': ?isAutoSync,
    'grace_days': ?graceDays,
  });

  /// Lets a paying creator join the premium relay. Never shown or logged.
  Future<String?> premiumRelayCode() async {
    final result = await _call('GET', 'invite-code', null, _premiumRelayPath);
    final body = result.body;
    final code = body is Map ? body['code'] : body;
    return code is String && code.isNotEmpty ? code : null;
  }

  static Map<String, dynamic> _community(GroupId groupId) => {
    'relay': groupId.relay,
    'group_id': groupId.id,
  };

  Future<CommunityApiResult> _call(
    String method,
    String endpoint, [
    Map<String, dynamic>? data,
    String path = _path,
  ]) async {
    final account = currentSigner?.getPublicKey();
    bool isSameAccount() => currentSigner?.getPublicKey() == account;
    try {
      var answer = await _request(method, '$path/$endpoint', data);
      // The session is tied to the network address, so it ends on a change of
      // network while the user is still signed in.
      if (answer.status == 401 && isSameAccount() && await _renewSession()) {
        if (!isSameAccount()) return const CommunityApiResult.failed();
        answer = await _request(method, '$path/$endpoint', data);
      }
      if (!isSameAccount()) return const CommunityApiResult.failed();
      if (answer.status >= 200 && answer.status < 300) {
        return CommunityApiResult.done(answer.body);
      }
      final body = answer.body;
      final error = body is Map ? body['error'] : null;
      return CommunityApiResult.failed(error is String ? error : '');
    } catch (e) {
      lg.i('CreatorCommunitiesApi.$endpoint: ${e.runtimeType}');
      return const CommunityApiResult.failed();
    }
  }

  static Future<CommunityApiAnswer> _send(
    String method,
    String path,
    Map<String, dynamic>? data,
  ) async {
    final dio = await HttpFunctionsRepository.getYakiProDio();
    final response = await dio.request<Object?>(
      path,
      data: data,
      options: Options(method: method, validateStatus: (_) => true),
    );
    return (status: response.statusCode ?? 0, body: response.data);
  }
}
