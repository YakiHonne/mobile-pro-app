import 'dart:async';
import 'dart:convert';

import 'package:cookie_jar/cookie_jar.dart';
import 'package:dio/dio.dart';
import 'package:dio_cookie_manager/dio_cookie_manager.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:path_provider/path_provider.dart';

import '../common/functions/payment_stream_parser.dart';
import '../models/points_system_models.dart';
import '../models/yakipro_pricing_plan_model.dart';
import '../models/yakipro_subscription_model.dart';
import '../utils/utils.dart';

// ==================================================
// MAIN HTTP REPOSITORY CLASS
// ==================================================

class HttpFunctionsRepository {
  // Private Dio instances
  static Dio? _dio;
  static Dio? _smDio;

  // Shared timeout constants
  static const _kConnectTimeout = Duration(seconds: 10);
  static const _kReceiveTimeout = Duration(seconds: 15);
  static const _kSendTimeout = Duration(seconds: 15);

  // ==================================================
  // DIO FACTORY METHODS (PRESERVED EXACTLY)
  // ==================================================

  static Future<Dio>? _dioFuture;
  static Future<Dio>? _smDioFuture;
  static Future<Dio>? _yakiProDioFuture;

  @visibleForTesting
  static Future<String> Function() documentsPath = () async =>
      (await getApplicationDocumentsDirectory()).path;

  /// Concurrent first callers share one in-flight init; a failed init is
  /// dropped so the next call retries instead of caching the error.
  static Future<Dio> _memoize(
    Future<Dio>? Function() read,
    void Function(Future<Dio>?) write,
    Future<Dio> Function() create,
  ) {
    final existing = read();
    if (existing != null) return existing;

    late final Future<Dio> created;
    created = create().catchError((Object e) {
      if (identical(read(), created)) write(null);
      throw e;
    });
    write(created);
    return created;
  }

  static Future<Dio> getDio({Map<String, dynamic>? headers}) =>
      _memoize(() => _dioFuture, (f) => _dioFuture = f, () async {
        final appDocPath = await documentsPath();
        final cookieJar = PersistCookieJar(
          storage: FileStorage('$appDocPath/cookies'),
        );

        final dio = Dio(
          BaseOptions(
            connectTimeout: _kConnectTimeout,
            receiveTimeout: _kReceiveTimeout,
            sendTimeout: _kSendTimeout,
            headers: headers,
          ),
        );

        dio.options.headers['user-agent'] = 'Yakihonne';
        dio.options.headers['accept-encoding'] = 'gzip';
        dio.interceptors.add(CookieManager(cookieJar));
        return _dio = dio;
      });

  /// Own cookie directory: two [PersistCookieJar]s over the same files
  /// overwrite each other's writes.
  static Future<Dio> getSmDio() =>
      _memoize(() => _smDioFuture, (f) => _smDioFuture = f, () async {
        final appDocPath = await documentsPath();
        final cookieJar = PersistCookieJar(
          storage: FileStorage('$appDocPath/sm_cookies'),
        );

        final dio = Dio(
          BaseOptions(
            connectTimeout: _kConnectTimeout,
            receiveTimeout: _kReceiveTimeout,
            sendTimeout: _kSendTimeout,
          ),
        );

        dio.options.headers['user-agent'] = 'Yakihonne';
        dio.options.headers['accept-encoding'] = 'gzip';
        dio.interceptors.add(CookieManager(cookieJar));
        return _smDio = dio;
      });

  // ==================================================
  // BASIC HTTP METHODS (PRESERVED EXACTLY)
  // ==================================================

  static Options? _headerOptions(Map<String, String>? header) =>
      header == null ? null : Options(headers: header);

  static Future<Map<String, dynamic>?> get(
    String link, [
    Map<String, dynamic>? queryParameters,
    Map<String, String>? header,
    Map<String, dynamic>? data,
  ]) async {
    final dio = await getDio();

    try {
      final Response resp = await dio.get(
        link,
        queryParameters: queryParameters,
        data: data,
        options: _headerOptions(header),
      );

      if (resp.statusCode == 200) {
        if (resp.data is String) {
          final data = json.decode(resp.data);
          return data;
        }
        return resp.data is Map ? resp.data : {'data': resp.data};
      } else {
        return null;
      }
    } on DioException catch (ex) {
      if (kDebugMode) {
        print(ex.error);
      }
    }

    return null;
  }

  static Future<String?> getStr(
    String link, [
    Map<String, dynamic>? queryParameters,
    Map<String, String>? header,
  ]) async {
    final dio = await getDio();
    try {
      final Response resp = await dio.get<String>(
        link,
        queryParameters: queryParameters,
        options: _headerOptions(header),
      );
      if (resp.statusCode == 200) {
        return resp.data;
      } else {
        return null;
      }
    } on DioException catch (ex) {
      if (kDebugMode) {
        print(ex.error);
      }
    }
    return null;
  }

  static Future<dynamic> getSpecified(
    String link, [
    Map<String, dynamic>? queryParameters,
    Map<String, String>? header,
  ]) async {
    final dio = await getDio();

    try {
      final Response resp = await dio.get(
        link,
        queryParameters: queryParameters,
        options: _headerOptions(header),
      );

      if (resp.statusCode == 200) {
        return resp.data;
      } else {
        return null;
      }
    } on DioException catch (ex) {
      if (kDebugMode) {
        print(ex.error);
      }
    }

    return null;
  }

  static Future<Map<String, dynamic>?> post(
    String link,
    Map<String, dynamic> data, [
    Map<String, String>? header,
    bool? addRedirectOption,
  ]) async {
    try {
      final dio = await getDio();

      final resp = await dio.post(
        link,
        data: data,
        options: _headerOptions(header),
      );

      return resp.data;
    } on DioException catch (ex) {
      lg.i(ex.response);
      rethrow;
    } catch (e, stack) {
      lg.i(stack);
      return null;
    }
  }

  // ==================================================
  // CONTENT TYPE & URL UTILITIES
  // ==================================================

  static Future<UrlType> getUrlType(String link) async {
    try {
      final dio = await _getHeadDio();

      final Response resp = await dio.head(link);
      if (resp.statusCode == 200 || resp.statusCode == 204) {
        final contentType =
            (resp.headers.map['content-type'] ??
                    resp.headers.map['Content-Type'])
                ?.first ??
            '';

        if (contentType.toLowerCase().startsWith('image')) {
          return UrlType.image;
        } else if (contentType.toLowerCase().startsWith('video')) {
          return UrlType.video;
        } else if (contentType.toLowerCase().startsWith('audio')) {
          return UrlType.audio;
        } else {
          return UrlType.text;
        }
      } else {
        return UrlType.text;
      }
    } catch (_) {
      return UrlType.text;
    }
  }

  static Dio? _headDio;

  static Future<Dio> _getHeadDio() async {
    if (_headDio == null) {
      _headDio = Dio(
        BaseOptions(
          connectTimeout: const Duration(seconds: 3),
          receiveTimeout: const Duration(seconds: 3),
          sendTimeout: const Duration(seconds: 3),
          followRedirects: true,
          maxRedirects: 3,
        ),
      );
      _headDio!.options.headers['user-agent'] = 'Yakihonne';
    }
    return _headDio!;
  }

  static Future<int> getUserFollowers(String pubkey) async {
    try {
      final response = await HttpFunctionsRepository.get(
        '${nostrBandURl}stats/profile/$pubkey',
      );
      lg.i(response);
      return (response?['stats']?[pubkey]?['followers_pubkey_count'] as num?)
              ?.toInt() ??
          0;
    } catch (e) {
      lg.i(e);
      return 0;
    }
  }

  static Dio? _yakiProDio;
  static PersistCookieJar? _yakiProCookieJar;

  static Future<PersistCookieJar> _openYakiProCookieJar() async =>
      PersistCookieJar(
        storage: FileStorage('${await documentsPath()}/yakipro_cookies'),
      );

  static Future<Dio> getYakiProDio() =>
      _memoize(() => _yakiProDioFuture, (f) => _yakiProDioFuture = f, () async {
        final cookieJar = await _openYakiProCookieJar();

        final dio = Dio(
          BaseOptions(
            baseUrl: dotenv.env['YAKIPRO_API_URL']!,
            connectTimeout: _kConnectTimeout,
            receiveTimeout: _kReceiveTimeout,
            sendTimeout: _kSendTimeout,
            headers: {
              'user-agent': 'YakiPro-Flutter',
              'accept-encoding': 'gzip',
            },
          ),
        );
        dio.interceptors.add(CookieManager(cookieJar));
        _yakiProCookieJar = cookieJar;
        return _yakiProDio = dio;
      });

  static Future<void> yakiProClearCookies() async {
    try {
      final uri = Uri.parse(dotenv.env['YAKIPRO_API_URL']!);
      // The session outlives the process, so it may exist before any request.
      final jar = _yakiProCookieJar ?? await _openYakiProCookieJar();
      await jar.delete(uri, true);
    } catch (_) {}
  }

  static Future<void> yakiProResetDio() async {
    try {
      await _yakiProDioFuture;
    } catch (_) {}
    await yakiProClearCookies();
    _yakiProDio?.close();
    _yakiProDio = null;
    _yakiProDioFuture = null;
    _yakiProCookieJar = null;
  }

  // -- Auth --

  static Future<Map<String, dynamic>?> yakiProLogin({
    required String pubkey,
    required String password,
  }) async {
    try {
      final dio = await getYakiProDio();

      final resp = await dio.post(
        '/api/v1/login',
        data: {'pubkey': pubkey, 'password': password},
      );

      return resp.data as Map<String, dynamic>?;
    } on DioException catch (ex) {
      lg.i(ex.message);
      return null;
    }
  }

  static Future<bool> yakiProLogout() async {
    try {
      final dio = await getYakiProDio();
      await dio.post('/api/v1/logout');
      return true;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> yakiProCheckOnline() async {
    try {
      final dio = await getYakiProDio();
      final resp = await dio.get('/api/v1/online');
      return resp.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  // -- Subscription --

  static Future<Map<String, dynamic>?> yakiProGetSubscriptionStatus() async {
    try {
      final dio = await getYakiProDio();
      final resp = await dio.get('/api/v1/subscription-status');
      return resp.data as Map<String, dynamic>?;
    } on DioException catch (ex) {
      lg.i(ex.response);
      return null;
    }
  }

  /// [onReceiptOwnedByOtherAccount] fires when the backend rejects the receipt
  /// with 409 because it is already bound to a different pubkey — a distinct
  /// outcome from "no purchase found", which callers surface differently.
  ///
  /// [onAnotherSubscriptionActive] fires on the other 409: this account is
  /// already subscribed through a different store subscription (typically the
  /// companion app), so a second one would be charged but never honoured.
  static Future<Map<String, dynamic>?> yakiProValidateIap({
    required String platform,
    required String receipt,
    required String productId,
    required String pubkey,
    VoidCallback? onReceiptOwnedByOtherAccount,
    VoidCallback? onAnotherSubscriptionActive,
  }) async {
    try {
      final dio = await getYakiProDio();
      final resp = await dio.post(
        '/api/v1/iap/validate',
        data: {
          'platform': platform,
          'receipt': receipt,
          'product_id': productId,
          'pubkey': pubkey,
        },
      );
      final data = resp.data;

      if (data is! Map<String, dynamic>) {
        lg.i('[IAP] validate returned unexpected body for $productId: $data');
        return null;
      }
      return data;
    } on DioException catch (ex) {
      lg.i(
        '[IAP] validate failed for $productId on $platform: '
        'status=${ex.response?.statusCode} '
        'type=${ex.type.name} '
        'body=${ex.response?.data}',
      );
      // Two distinct 409s share this path; `reason` marks the newer one.
      if (ex.response?.statusCode == 409) {
        final reason = (ex.response?.data as Map<String, dynamic>?)?['reason'];
        if (reason == 'another_iap_subscription_active') {
          onAnotherSubscriptionActive?.call();
        } else {
          onReceiptOwnedByOtherAccount?.call();
        }
      }
      return null;
    }
  }

  static Future<bool> yakiProCancelSubscription() async {
    try {
      final dio = await getYakiProDio();
      await dio.post('/api/v1/subscription-cancel');
      return true;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> yakiProResumeSubscription() async {
    try {
      final dio = await getYakiProDio();
      await dio.post('/api/v1/subscription-resume');
      return true;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> yakiProChangeSubscription({
    required String newPlan,
    required String newPriceId,
  }) async {
    try {
      final dio = await getYakiProDio();
      await dio.post(
        '/api/v1/subscription-change',
        data: {'new_plan': newPlan, 'new_price_id': newPriceId},
      );
      return true;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> yakiProCancelPendingChange() async {
    try {
      final dio = await getYakiProDio();
      await dio.post('/api/v1/subscription-change-cancel');
      return true;
    } catch (_) {
      return false;
    }
  }

  static Future<YakiProUsageData?> yakiProGetUsage() async {
    try {
      final dio = await getYakiProDio();
      final resp = await dio.get('/api/v1/usage');
      final data = resp.data;
      if (data is Map<String, dynamic>) {
        return YakiProUsageData.fromJson(data);
      }
      return null;
    } on DioException catch (ex) {
      lg.i(ex.response);
      return null;
    } catch (ex) {
      lg.e(ex);
      return null;
    }
  }

  static Future<String?> yakiProGetBillingPortal() async {
    try {
      final dio = await getYakiProDio();
      final resp = await dio.post(
        '/api/v1/billing-portal',
        data: {'main': true},
      );
      final data = resp.data;
      if (data is Map<String, dynamic>) {
        return data['url'] as String?;
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  static Future<List<YakiProRedeemCode>> yakiProGetRedeemCodes() async {
    try {
      final dio = await getYakiProDio();
      final resp = await dio.get('/api/v1/points/codes');
      final data = resp.data;
      if (data is Map<String, dynamic>) {
        final list = data['codes'] as List<dynamic>? ?? [];
        return list
            .map((e) => YakiProRedeemCode.fromJson(e as Map<String, dynamic>))
            .toList();
      }
      return [];
    } catch (_) {
      return [];
    }
  }

  static Future<void> yakiProRequestRedeemCode() async {
    final dio = await getYakiProDio();
    await dio.post('/api/v1/points/codes/request');
  }

  static Future<void> yakiProRedeemPointsCode({
    required String code,
    required String lightningAddress,
  }) async {
    final dio = await getYakiProDio();
    await dio.post(
      '/api/v1/points/codes/redeem',
      data: {'code': code, 'lightning_address': lightningAddress},
    );
  }

  // -- Creator Plans --
  static Future<List<dynamic>?> yakiProGetSubPlans() async {
    try {
      final dio = await getYakiProDio();
      final resp = await dio.get('/api/v1/subplans');
      return resp.data as List<dynamic>?;
    } on DioException catch (ex) {
      lg.i(ex.response);
      return null;
    }
  }

  static Future<Map<String, dynamic>?> yakiProGetProvider() async {
    try {
      final dio = await getYakiProDio();
      final resp = await dio.get('/api/v1/provider');
      return resp.data as Map<String, dynamic>?;
    } on DioException catch (ex) {
      lg.i(ex.response);
      return null;
    }
  }

  static Future<String?> yakiProGetProviderLogin() async {
    try {
      final dio = await getYakiProDio();
      final resp = await dio.get('/api/v1/provider-login');
      lg.i(resp);
      return resp.data as String?;
    } on DioException catch (ex) {
      lg.i(ex.response);
      return null;
    }
  }

  static Future<String?> yakiProEnableStripe({String? country}) async {
    try {
      final dio = await getYakiProDio();
      final resp = await dio.post(
        '/api/v1/enable-stripe',
        data: country != null ? {'country': country} : null,
      );

      lg.i(resp);
      return resp.data as String?;
    } on DioException catch (ex) {
      lg.i(ex.message);
      return null;
    }
  }

  static Future<dynamic> yakiProPostProducts({
    required List<Map<String, dynamic>> pricings,
    required String currency,
    required String method,
  }) async {
    try {
      final newPricings = pricings.where((p) => p['id'] == null).toList();
      if (newPricings.isEmpty) return pricings;
      final dio = await getYakiProDio();
      final resp = await dio.post(
        '/api/v1/products',
        data: {'pricings': newPricings, 'currency': currency, 'method': method},
      );
      return resp.data;
    } on DioException catch (ex) {
      lg.i(ex.response);
      return null;
    }
  }

  static Future<bool> yakiProRemoveProduct({
    required String priceId,
    required String method,
  }) async {
    try {
      final dio = await getYakiProDio();
      await dio.delete(
        '/api/v1/products',
        queryParameters: {'price_id': priceId, 'method': method},
      );
      return true;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> yakiProChangeProductStatus({
    required String method,
  }) async {
    try {
      final dio = await getYakiProDio();
      await dio.post('/api/v1/products/status', data: {'method': method});
      return true;
    } catch (_) {
      return false;
    }
  }

  static Future<String?> yakiProGetSubscriptionLink({
    required String plan,
  }) async {
    try {
      final dio = await getYakiProDio();
      final resp = await dio.post(
        '/api/v1/subscription-link',
        data: {'plan': plan, 'main': true},
      );
      return (resp.data as Map<String, dynamic>?)?['url'] as String?;
    } on DioException catch (ex) {
      lg.i(ex.response);
      return null;
    }
  }

  static Future<List<PricingPlan>> yakiProGetSubscriptionPlans() async {
    try {
      final dio = await getYakiProDio();
      final resp = await dio.get('/api/v1/plans');
      final raw =
          ((resp.data as Map<String, dynamic>?)?['plans'] as List<dynamic>? ??
                  [])
              .cast<Map<String, dynamic>>();
      if (raw.isEmpty) return [];

      final mostExpensivePlan =
          raw.reduce(
                (a, b) =>
                    (a['usd_price'] as num) >= (b['usd_price'] as num) ? a : b,
              )['plan']
              as String;

      return raw.map((p) {
        final plan = p['plan'] as String;
        final perks = (p['perks'] as List<dynamic>? ?? [])
            .map((e) => (text: e as String, dim: false))
            .toList();
        return (
          id: p['id'] as String? ?? '',
          plan: plan,
          priceId: p['price_id'] as String? ?? '',
          iapProductId: p['yakipro_iap_prod_id'] as String? ?? '',
          name: p['name'] as String? ?? '',
          price: '\$${(p['usd_price'] as num).toStringAsFixed(2)}',
          satsRaw: (p['sats_price'] as num?)?.toInt() ?? 0,
          sats: formatSatsPrice((p['sats_price'] as num?)?.toInt() ?? 0),
          period: kPricingPeriod,
          desc: '',
          highlighted: plan == mostExpensivePlan,
          features: perks,
        );
      }).toList();
    } on DioException catch (ex) {
      lg.i(ex.response);
      return [];
    }
  }

  /// Fetch lnurlp metadata from a lightning address (e.g. user@domain.com).
  static Future<Map<String, dynamic>?> lnurlpFetch(
    String lightningAddress,
  ) async {
    try {
      final parts = lightningAddress.split('@');
      if (parts.length != 2) return null;
      final username = parts[0];
      final domain = parts[1];
      final resp = await _lnurlDio().get(
        'https://$domain/.well-known/lnurlp/$username',
      );
      final data = resp.data;
      return data is Map<String, dynamic> ? data : null;
    } catch (_) {
      return null;
    }
  }

  /// Generate a Lightning invoice via LNURL callback.
  static Future<String?> lnurlpInvoice({
    required String callback,
    required int amountSats,
    required String comment,
  }) async {
    try {
      final resp = await _lnurlDio().get(
        callback,
        queryParameters: {'amount': amountSats * 1000, 'comment': comment},
      );
      final data = resp.data;
      return data is Map<String, dynamic> ? data['pr'] as String? : null;
    } catch (_) {
      return null;
    }
  }

  /// Third-party LNURL hosts can stall indefinitely, so unlike our own API
  /// these calls need explicit bounds.
  static Dio _lnurlDio() => Dio(
    BaseOptions(
      connectTimeout: _kConnectTimeout,
      receiveTimeout: _kReceiveTimeout,
      sendTimeout: _kSendTimeout,
    ),
  );

  /// SSE stream for Lightning payment confirmation.
  /// Yields parsed JSON objects as they arrive. Caller should cancel when `status == "paid"`.
  static Stream<Map<String, dynamic>> yakiProLightningPaymentStream(
    String pubkey,
  ) async* {
    final cancelToken = CancelToken();
    try {
      final dio = await getYakiProDio();
      // The stream idles until the payment lands, so the shared receive timeout
      // would kill it; connect stays bounded.
      final response = await dio.get<ResponseBody>(
        '/api/lightning/payment-stream/$pubkey',
        options: Options(
          responseType: ResponseType.stream,
          receiveTimeout: Duration.zero,
        ),
        cancelToken: cancelToken,
      );
      yield* parseSseJsonEvents(response.data!.stream);
    } finally {
      cancelToken.cancel();
    }
  }

  // -- Creator payment history --

  /// Returns the raw `{ payments: [...], subscribers: [...] }` body.
  static Future<Map<String, dynamic>?> yakiProGetPaymentHistory() async {
    try {
      final dio = await getYakiProDio();
      final resp = await dio.get('/api/v1/creator/payment-history');
      return resp.data as Map<String, dynamic>?;
    } on DioException catch (ex) {
      lg.i(ex.response);
      return null;
    }
  }

  // -- Relay Management --

  static Future<Map<String, dynamic>?> yakiProGetAllowedRelays() async {
    try {
      final dio = await getYakiProDio();
      final resp = await dio.get('/api/v1/allowed-relays');
      return resp.data as Map<String, dynamic>?;
    } on DioException catch (ex) {
      lg.i(ex.response);
      return null;
    }
  }

  static Future<String?> yakiProGetRelayInviteCode() async {
    try {
      final dio = await getYakiProDio();
      final resp = await dio.get('/api/v1/premium-relay/invite-code');
      final data = resp.data;
      if (data is Map) return data['code']?.toString();
      if (data is String && data.isNotEmpty) return data;
      return null;
    } on DioException catch (ex) {
      lg.i(ex.response);
      return null;
    }
  }

  static Future<bool> yakiProAddAllowedRelays({
    required List<String> relaysList,
    String? delegatedRelay,
    String? delegatedRelayAccessCode,
  }) async {
    try {
      final dio = await getYakiProDio();
      await dio.post(
        '/api/v1/allowed-relays',
        data: {
          'relays_list': relaysList,
          'delegated_relay': delegatedRelay,
          'delegated_relay_access_code': delegatedRelayAccessCode,
        },
      );
      return true;
    } catch (_) {
      return false;
    }
  }

  // -- Identity onboarding: username / NIP-05 / wallet --

  /// One row's availability verdict. [owned] means this account already holds
  /// the name, so there is nothing left to claim.
  static Future<({bool available, bool owned, String? reason})>
  _checkAvailability(String route, String name, {bool strict = false}) async {
    try {
      final dio = await getYakiProDio();

      final resp = await dio.get('/api/v1/user/$route-availability/$name');
      final data = resp.data;

      if (data is Map) {
        return (
          available: data['available'] == true,
          owned: data['owned'] == true,
          reason: data['reason']?.toString(),
        );
      }
      if (strict) throw const FormatException('Unreadable availability');
      return (available: true, owned: false, reason: null);
    } catch (_) {
      if (strict) rethrow;
      return (available: true, owned: false, reason: null);
    }
  }

  static Future<({bool available, bool owned, String? reason})>
  checkUsernameAvailability(String name, {bool strict = false}) =>
      _checkAvailability('username', name, strict: strict);

  static Future<({bool available, bool owned, String? reason})>
  checkNip05Availability(String name, {bool strict = false}) =>
      _checkAvailability('nip05', name, strict: strict);

  static Future<({bool available, bool owned, String? reason})>
  checkWalletAvailability(String name, {bool strict = false}) =>
      _checkAvailability('wallet', name, strict: strict);

  /// Claims a name. Returns null on success, otherwise the server's reason.
  /// Conflicts remain failures unless ownership was established separately.
  static Future<String?> _claim(String path, Map<String, dynamic> body) async {
    try {
      final dio = await getYakiProDio();
      await dio.post(path, data: body);
      return null;
    } on DioException catch (ex) {
      final data = ex.response?.data;
      final reason = data is Map ? data['reason']?.toString() : null;
      // A conflict does not prove that this requested name belongs to the
      // current account. Availability must confirm ownership on a later attempt.
      lg.i(ex.response);
      return reason ?? 'failed';
    }
  }

  static Future<String?> yakiProClaimUsername(String name) =>
      _claim('/api/v1/user/username', {'username': name});

  static Future<String?> yakiProClaimNip05({
    required String name,
    required String pubkey,
  }) => _claim('/api/v1/user/nip05', {'name': name, 'pubkey': pubkey});

  /// Creates a `name@wallet.yakihonne.com` wallet.
  ///
  /// [rejected] separates "the server refused this name" from "the call went
  /// through but the body did not parse". Only the former means the name is
  /// unusable — a 2xx we cannot read must not be reported as a taken name,
  /// since the wallet may well have been created.
  ///
  /// [refused] is the strict form: the server answered no, so nothing was
  /// created. A timeout or a 5xx is [rejected] but not [refused].
  static Future<
    ({
      String? lightningAddress,
      String? nwc,
      String? reason,
      bool rejected,
      bool refused,
    })
  >
  createLightningWallet(String name) async {
    try {
      final dio = await getYakiProDio();
      final resp = await dio.post('/api/v1/wallet', data: {'username': name});
      final data = resp.data;
      if (data is Map && data['connectionSecret'] != null) {
        return (
          lightningAddress:
              data['lightningAddress']?.toString() ??
              '$name@wallet.yakihonne.com',
          nwc: data['connectionSecret'].toString(),
          reason: null,
          rejected: false,
          refused: false,
        );
      }
      lg.i('[wallet] unreadable success body');
      return (
        lightningAddress: null,
        nwc: null,
        reason: null,
        rejected: false,
        refused: false,
      );
    } on DioException catch (ex) {
      final data = ex.response?.data;
      final status = ex.response?.statusCode ?? 0;
      lg.i('[wallet] create failed');
      final reason = data is Map ? data['reason']?.toString() : null;
      return (
        lightningAddress: null,
        nwc: null,
        reason: reason,
        rejected: true,
        refused: status >= 400 && status < 500 && status != 408,
      );
    }
  }

  /// Reports a failed request so onboarding does not claim completion.
  static Future<void> yakiProMarkOnboarded() async {
    final dio = await getYakiProDio();
    await dio.post('/api/v1/user/onboarded');
  }

  // -- Yaki Points --

  static Future<Map<String, dynamic>?> yakiProGetYakiChestStats() async {
    try {
      final dio = await getYakiProDio();
      final resp = await dio.get('/api/v1/yaki-chest/stats');
      return resp.data as Map<String, dynamic>?;
    } on DioException catch (ex) {
      lg.i(ex.response);
      return null;
    }
  }

  static Future<YakiProPointsConfig?> yakiProGetPointsConfig() async {
    try {
      final dio = await getYakiProDio();
      final resp = await dio.get('/api/v1/points/config');
      final data = resp.data;
      if (data is Map<String, dynamic>) {
        return YakiProPointsConfig.fromJson(data);
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  // ==================================================
  // AI WRITING TOOLS
  // ==================================================

  static Future<Map<String, dynamic>?> yakiProEnergyMapper(String note) async {
    try {
      final dio = await getYakiProDio();
      final res = await dio.post(
        '/api/v1/chat/energy-mapper',
        data: {'note': note},
      );
      lg.i(res);
      if (res.data is Map && res.data['success'] == true) {
        return res.data['data'] as Map<String, dynamic>;
      }
      return null;
    } catch (e) {
      lg.i(e);
      return null;
    }
  }

  static Future<Map<String, dynamic>?> yakiProSecondReaderFull({
    required String article,
    required String personaId,
  }) async {
    try {
      final dio = await getYakiProDio();
      final res = await dio.post(
        '/api/v1/chat/second-reader/full',
        data: {'article': article, 'personaId': personaId},
      );
      if (res.data is Map && res.data['success'] == true) {
        return res.data['data'] as Map<String, dynamic>;
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  static Future<Map<String, dynamic>?> yakiProSecondReaderParagraph({
    required String paragraph,
    required String contextBefore,
    required String contextAfter,
    required String personaId,
  }) async {
    try {
      final dio = await getYakiProDio();
      final res = await dio.post(
        '/api/v1/chat/second-reader/paragraph',
        data: {
          'paragraph': paragraph,
          'contextBefore': contextBefore,
          'contextAfter': contextAfter,
          'personaId': personaId,
        },
      );
      if (res.data is Map && res.data['success'] == true) {
        return res.data['data'] as Map<String, dynamic>;
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  static Future<Map<String, dynamic>?> yakiProAskAI({
    required String message,
    required String article,
  }) async {
    try {
      final dio = await getYakiProDio();
      final res = await dio.post(
        '/api/v1/chat/articles',
        data: {'message': message, 'article': article},
      );

      if (res.data is Map && res.data['success'] == true) {
        return res.data['data'] as Map<String, dynamic>;
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  static Future<Map<String, dynamic>?> secondReaderAnalyze({
    required String article,
    required String personaId,
  }) async {
    try {
      final dio = await getYakiProDio();
      final res = await dio.post(
        '/api/v1/chat/second-reader/full',
        data: {'article': article, 'personaId': personaId},
      );

      if (res.data is Map && res.data['success'] == true) {
        return res.data['data'] as Map<String, dynamic>;
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  // ==================================================

  /// Dispose of all Dio instances to free resources
  static void dispose() {
    _dio?.close();
    _smDio?.close();
    _yakiProDio?.close();
    _dio = null;
    _smDio = null;
    _yakiProDio = null;
    _dioFuture = null;
    _smDioFuture = null;
    _yakiProDioFuture = null;
    _yakiProCookieJar = null;
  }
}
