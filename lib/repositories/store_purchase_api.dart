import 'package:dio/dio.dart';
import 'package:nostr_core_enhanced/nostr/nostr.dart';

import '../utils/utils.dart';
import 'http_functions_repository.dart';

/// Our server's verdict on a store receipt. Not collapsed into pass/fail: only
/// a verdict may close a purchase, and each one is told differently.
enum IapValidation {
  valid,
  otherAccount,
  anotherActive,
  refused,

  /// The receipt was not judged, so the purchase may still be good.
  noAnswer,
}

final _uuid = RegExp(
  r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$',
  caseSensitive: false,
);

/// The account our server has signed in, as the store side needs it.
class StoreAccount {
  const StoreAccount({
    required this.pubkey,
    this.token,
    this.androidToken = '',
    this.appleId,
  });

  factory StoreAccount.fromStatus(String pubkey, Map<dynamic, dynamic> status) {
    final token = status['store_account_token'];
    final androidToken = status['android_purchase_token'];
    final appleId = status['apple_original_transaction_id'];
    return StoreAccount(
      pubkey: pubkey,
      token:
          status['pubkey'] == pubkey && token is String && _uuid.hasMatch(token)
          ? token
          : null,
      androidToken: androidToken is String ? androidToken : '',
      appleId: appleId is String ? appleId : null,
    );
  }

  final String pubkey;

  /// Given to the store with a purchase, so the purchase names its account.
  /// Null when the server does not send one.
  final String? token;

  /// The Google purchase the server has for this account, or empty.
  final String androidToken;

  /// The Apple subscription the server has for this account. Empty when it has
  /// none, null when it does not say.
  final String? appleId;
}

typedef StoreApiAnswer = ({int status, Object? body});

typedef StoreApiRequest =
    Future<StoreApiAnswer> Function(
      String method,
      String path,
      Map<String, dynamic>? data,
    );

class StorePurchaseApi {
  StorePurchaseApi({
    StoreApiRequest? request,
    Future<bool> Function()? renewSession,
  }) : _request = request ?? _send,
       _renewSession = renewSession ?? (() => yakiProAuthCubit.renewSession());

  static const renewTimeout = Duration(seconds: 45);

  final StoreApiRequest _request;
  final Future<bool> Function() _renewSession;

  static bool _isSignedIn(String pubkey) =>
      pubkey.isNotEmpty && currentSigner?.getPublicKey() == pubkey;

  /// Null when the server did not answer for [pubkey]: a receipt is filed under
  /// the session's account, so a session of another account must not be used.
  ///
  /// A check in the background never opens the Amber app to log in again: it
  /// would come back each time the user returns to this app.
  Future<StoreAccount?> account(
    String pubkey, {
    bool isBackground = false,
  }) async {
    final answer = await _call(
      pubkey,
      'GET',
      '/api/v1/subscription-status',
      canRenew: !isBackground || currentSigner is! AmberEventSigner,
      isUsable: (body) => body is Map && (body['pubkey'] ?? pubkey) == pubkey,
    );
    final body = answer?.body;
    return answer?.status == 200 && body is Map
        ? StoreAccount.fromStatus(pubkey, body)
        : null;
  }

  /// Takes the [account] that [StorePurchaseApi.account] confirmed.
  Future<IapValidation> validate({
    required StoreAccount account,
    required bool isApple,
    required String receipt,
    required String productId,
  }) async {
    final pubkey = account.pubkey;
    final answer = await _call(
      pubkey,
      'POST',
      '/api/v1/iap/validate',
      data: {
        'platform': isApple ? 'ios' : 'android',
        'receipt': receipt,
        'product_id': productId,
        'pubkey': pubkey,
      },
    );
    final verdict = answer == null
        ? IapValidation.noAnswer
        : _verdict(answer, pubkey: pubkey, isApple: isApple);
    lg.i('[IAP] $productId: status=${answer?.status} -> ${verdict.name}');
    return verdict;
  }

  static IapValidation _verdict(
    StoreApiAnswer answer, {
    required String pubkey,
    required bool isApple,
  }) {
    final body = answer.body;
    if (body is! Map) return IapValidation.noAnswer;
    switch (answer.status) {
      case 200:
        return (body['pubkey'] ?? pubkey) == pubkey
            ? IapValidation.valid
            : IapValidation.noAnswer;
      case 409:
        return body['reason'] == 'another_iap_subscription_active'
            ? IapValidation.anotherActive
            : IapValidation.otherAccount;
      case 402:
        // The server also answers 402 when Apple or Google failed to answer it.
        final isUnchecked = isApple
            ? const {-1, 'jws_unverified'}.contains(body['appleStatus'])
            : body['androidStatus'] != null;
        return isUnchecked ? IapValidation.noAnswer : IapValidation.refused;
      default:
        return IapValidation.noAnswer;
    }
  }

  /// Null when there was no answer, or [pubkey] is no longer the signed-in
  /// account.
  Future<StoreApiAnswer?> _call(
    String pubkey,
    String method,
    String path, {
    Map<String, dynamic>? data,
    bool Function(Object? body)? isUsable,
    bool canRenew = true,
  }) async {
    try {
      if (!_isSignedIn(pubkey)) return null;
      var answer = await _request(method, path, data);
      bool isOtherSession() =>
          answer.status == 200 && isUsable != null && !isUsable(answer.body);
      // The session is tied to the network address, so it ends on a change of
      // network while the user is still signed in.
      if (answer.status == 401 || isOtherSession()) {
        if (!canRenew || !_isSignedIn(pubkey)) return null;
        // A signer outside the app may never answer.
        if (!await _renewSession().timeout(renewTimeout)) return null;
        if (!_isSignedIn(pubkey)) return null;
        answer = await _request(method, path, data);
        if (isOtherSession()) return null;
      }
      return _isSignedIn(pubkey) ? answer : null;
    } catch (e) {
      lg.i('StorePurchaseApi $path: ${e.runtimeType}');
      return null;
    }
  }

  static Future<StoreApiAnswer> _send(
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
