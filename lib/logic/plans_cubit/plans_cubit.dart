import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:nostr_core_enhanced/nostr/nostr.dart';

import '../../models/creator_plans.dart';
import '../../models/yakipro_plans_model.dart';
import '../../repositories/creator_plans_repository.dart';
import '../../repositories/http_functions_repository.dart';
import '../../utils/utils.dart';

part 'plans_state.dart';

class PlansCubit extends Cubit<PlansState> {
  @override
  void emit(state) {
    if (!isClosed) super.emit(state);
  }

  PlansCubit({
    Future<dynamic> Function({
      required List<Map<String, dynamic>> pricings,
      required String currency,
      required String method,
    })?
    postProducts,
    Future<bool> Function({required String method})? changeProductStatus,
    Future<bool> Function({required String priceId, required String method})?
    removeProductRequest,
    Future<bool> Function(List<List<String>> tags)? publishPlans,
    Future<List<dynamic>?> Function()? getSubPlans,
    Future<Map<String, dynamic>?> Function()? getProvider,
    CreatorPlansRepository repository = const CreatorPlansRepository(),
  }) : _getSubPlans = getSubPlans ?? HttpFunctionsRepository.yakiProGetSubPlans,
       _getProvider = getProvider ?? HttpFunctionsRepository.yakiProGetProvider,
       _repository = repository,
       _postProducts =
           postProducts ?? HttpFunctionsRepository.yakiProPostProducts,
       _changeProductStatus =
           changeProductStatus ??
           HttpFunctionsRepository.yakiProChangeProductStatus,
       _removeProduct =
           removeProductRequest ?? HttpFunctionsRepository.yakiProRemoveProduct,
       _publishOverride = publishPlans,
       super(const PlansState());

  final Future<List<dynamic>?> Function() _getSubPlans;
  final Future<Map<String, dynamic>?> Function() _getProvider;
  final CreatorPlansRepository _repository;
  final Future<dynamic> Function({
    required List<Map<String, dynamic>> pricings,
    required String currency,
    required String method,
  })
  _postProducts;
  final Future<bool> Function({required String method}) _changeProductStatus;
  final Future<bool> Function({required String priceId, required String method})
  _removeProduct;
  final Future<bool> Function(List<List<String>> tags)? _publishOverride;

  bool _failed(String where, String message) {
    lg.e('PlansCubit.$where: $message');
    emit(state.copyWith(status: PlansStatus.loaded, errorMessage: message));
    return false;
  }

  bool _blockedByLoad() {
    lg.e('PlansCubit: current plans not loaded, nothing changed');
    emit(state.copyWith(status: PlansStatus.loaded, isBlockedByLoad: true));
    return false;
  }

  bool _isSameAccount(String? account) =>
      !isClosed && currentSigner?.getPublicKey() == account;

  /// Null when publishing could drop something that is not on screen.
  Future<OwnPlans?> _plansToReplace(String? account) async {
    if (!state.isLightningKnown) return null;
    final current = await _repository.load(account ?? '');
    if (!current.isKnown || !_isSameAccount(account)) return null;
    final losesFiat =
        !state.isFiatKnown && (current.plans?.hasPrices('fiat') ?? false);
    return losesFiat ? null : current;
  }

  Future<void> load({CreatorPlans? published}) async {
    final account = currentSigner?.getPublicKey();
    emit(state.copyWith(status: PlansStatus.loading));
    try {
      final (apiPlans, providerJson, own) = await (
        _getSubPlans(),
        _getProvider(),
        published != null
            ? Future.value(OwnPlans.loaded(published))
            : _repository.load(account ?? ''),
      ).wait;

      if (!_isSameAccount(account)) return;

      YakiProProviderAccount? provider;
      if (providerJson != null) {
        provider = YakiProProviderAccount.fromJson(providerJson);
      }

      emit(
        state.copyWith(
          status: PlansStatus.loaded,
          plans: _parsePlans(
            apiPlans ?? const [],
            own.plans?.lightningPrices ?? const [],
          ),
          provider: provider,
          isLightningKnown: own.isKnown,
          isFiatKnown: apiPlans != null,
        ),
      );
    } catch (e) {
      if (isClosed || currentSigner?.getPublicKey() != account) return;
      lg.e('PlansCubit.load: $e');
      emit(
        state.copyWith(status: PlansStatus.error, errorMessage: e.toString()),
      );
    }
  }

  YakiProPlans _parsePlans(
    List<dynamic> apiPlans,
    List<YakiProPrice> lnPrices,
  ) {
    final fiatEntry = apiPlans.firstWhere(
      (p) => p['provider'] == 'stripe-fiat',
      orElse: () => null,
    );
    final cryptoEntry = apiPlans.firstWhere(
      (p) => p['provider'] == 'stripe-crypto',
      orElse: () => null,
    );

    final fiat = fiatEntry != null
        ? (fiatEntry['pricing'] as List<dynamic>? ?? [])
              .map((p) => YakiProPrice.fromJson(p as Map<String, dynamic>))
              .toList()
        : <YakiProPrice>[];
    final crypto = cryptoEntry != null
        ? (cryptoEntry['pricing'] as List<dynamic>? ?? [])
              .map((p) => YakiProPrice.fromJson(p as Map<String, dynamic>))
              .toList()
        : <YakiProPrice>[];

    return YakiProPlans(
      fiat: fiat,
      crypto: crypto,
      ln: lnPrices,
      isFiatEnabled: _parseBool(fiatEntry?['active']),
      isCryptoEnabled: _parseBool(cryptoEntry?['active']),
      isLnEnabled: lnPrices.isNotEmpty,
      fiatCurrency: fiatEntry?['currency'] as String?,
    );
  }

  /// Save all plans: post new products to API, toggle statuses, then publish kind 30164.
  Future<bool> save({
    required List<YakiProPrice> fiat,
    required List<YakiProPrice> crypto,
    required List<YakiProPrice> ln,
    required bool enableFiat,
    required bool enableCrypto,
    required bool enableLn,
  }) async {
    final account = currentSigner?.getPublicKey();
    emit(state.copyWith(status: PlansStatus.saving, isBlockedByLoad: false));
    try {
      final current = await _plansToReplace(account);
      if (current == null) return _blockedByLoad();

      final fiatResult = await _postProducts(
        pricings: fiat.map((p) => p.toJson()).toList(),
        currency:
            (state.plans.fiatCurrency ??
                    localDatabaseRepository.getActiveCurrency())
                .toUpperCase(),
        method: 'fiat',
      );
      final cryptoResult = await _postProducts(
        pricings: crypto.map((p) => p.toJson()).toList(),
        currency: 'usdc',
        method: 'crypto',
      );

      // Publishing the unsaved lists would advertise tiers with no backend
      // price id, which nobody can subscribe to.
      final resolvedFiat = _toPriceList(fiatResult);
      final resolvedCrypto = _toPriceList(cryptoResult);
      if (resolvedFiat == null || resolvedCrypto == null) {
        return _failed('save', 'Failed to save pricing plans');
      }

      if (enableFiat != state.plans.isFiatEnabled &&
          !await _changeProductStatus(method: 'fiat')) {
        return _failed('save', 'Failed to update fiat plan status');
      }
      if (enableCrypto != state.plans.isCryptoEnabled &&
          !await _changeProductStatus(method: 'crypto')) {
        return _failed('save', 'Failed to update crypto plan status');
      }

      final tags = _buildKind30164Tags(
        fiat: resolvedFiat,
        crypto: resolvedCrypto,
        ln: ln,
        enableFiat: enableFiat,
        enableCrypto: enableCrypto,
        enableLn: enableLn,
      );

      return await _publishAndReload(current.plans, tags, account);
    } catch (e) {
      lg.e('PlansCubit.save: $e');
      emit(
        state.copyWith(status: PlansStatus.loaded, errorMessage: e.toString()),
      );
      return false;
    }
  }

  /// Delete a product from the API, update Nostr event.
  Future<bool> removeProduct({
    required String priceId,
    required String method,
    required List<YakiProPrice> currentFiat,
    required List<YakiProPrice> currentCrypto,
    required List<YakiProPrice> currentLn,
    required bool enableFiat,
    required bool enableCrypto,
    required bool enableLn,
  }) async {
    final account = currentSigner?.getPublicKey();
    emit(state.copyWith(status: PlansStatus.saving, isBlockedByLoad: false));
    try {
      final current = await _plansToReplace(account);
      if (current == null) return _blockedByLoad();

      // Lightning tiers live only on Nostr — there's no API product to remove.
      if (method != 'lightning' &&
          !await _removeProduct(priceId: priceId, method: method)) {
        return _failed('removeProduct', 'Failed to remove plan');
      }

      final updatedFiat = method == 'fiat'
          ? currentFiat.where((p) => p.id != priceId).toList()
          : currentFiat;
      final updatedCrypto = method == 'crypto'
          ? currentCrypto.where((p) => p.id != priceId).toList()
          : currentCrypto;
      final updatedLn = method == 'lightning'
          ? currentLn.where((p) => p.id != priceId).toList()
          : currentLn;

      final tags = _buildKind30164Tags(
        fiat: updatedFiat,
        crypto: updatedCrypto,
        ln: updatedLn,
        enableFiat: enableFiat,
        enableCrypto: enableCrypto,
        enableLn: enableLn,
      );
      final published = await _publishAndReload(current.plans, tags, account);
      if (!published) {
        emit(state.copyWith(errorMessage: 'Failed to publish plans'));
      }
      return published;
    } catch (e) {
      lg.e('PlansCubit.removeProduct: $e');
      emit(
        state.copyWith(status: PlansStatus.loaded, errorMessage: e.toString()),
      );
      return false;
    }
  }

  /// New account: POST with country → returns Stripe onboarding URL directly.
  Future<String?> enableStripe({required String country}) async {
    return HttpFunctionsRepository.yakiProEnableStripe(country: country);
  }

  /// Existing account not fully set up: POST without country → fresh onboarding URL.
  Future<String?> finishSetup() async {
    return HttpFunctionsRepository.yakiProEnableStripe();
  }

  /// Returns the Stripe dashboard login URL.
  Future<String?> getProviderLoginUrl() async {
    return HttpFunctionsRepository.yakiProGetProviderLogin();
  }

  // ---------------------------------------------------------------------------

  List<List<String>> _buildKind30164Tags({
    required List<YakiProPrice> fiat,
    required List<YakiProPrice> crypto,
    required List<YakiProPrice> ln,
    required bool enableFiat,
    required bool enableCrypto,
    required bool enableLn,
  }) {
    final pubkey = currentSigner?.getPublicKey() ?? '';
    final gatewayUrl = '$yakiProGatewayUrl$pubkey';
    final tags = <List<String>>[
      ['d', yakiProGatewayPubkey],
      ['u', gatewayUrl],
      ['gateway', yakiProGatewayPubkey],
    ];

    if (enableFiat && fiat.isNotEmpty) {
      tags.add(['method', 'fiat', 'Fiat', 'fiat']);
      for (final p in fiat) {
        tags.add([
          'price',
          'fiat',
          p.id ?? '',
          p.name,
          p.amount.toString(),
          p.interval,
        ]);
        if (p.currency != null &&
            !tags.any((t) => t[0] == 'currency' && t[1] == 'fiat')) {
          tags.add(['currency', 'fiat', p.currency!]);
        }
        if (p.discount > 0) {
          tags.add([
            'discount',
            'fiat',
            p.id ?? '',
            p.discount.toString(),
            'percentage',
          ]);
        }
      }
    }

    if (enableCrypto && crypto.isNotEmpty) {
      tags.add(['method', 'stable_coin', 'Stable Coin', 'crypto']);
      for (final p in crypto) {
        tags.add([
          'price',
          'stable_coin',
          p.id ?? '',
          p.name,
          p.amount.toString(),
          p.interval,
        ]);
        if (p.currency != null &&
            !tags.any((t) => t[0] == 'currency' && t[1] == 'stable_coin')) {
          tags.add(['currency', 'stable_coin', p.currency!]);
        }
        if (p.discount > 0) {
          tags.add([
            'discount',
            'stable_coin',
            p.id ?? '',
            p.discount.toString(),
            'percentage',
          ]);
        }
      }
    }

    if (enableLn && ln.isNotEmpty) {
      tags.add(['method', 'lightning', 'Lightning', 'lightning']);
      for (var i = 0; i < ln.length; i++) {
        final p = ln[i];
        final planId = p.id ?? 'p${i + 1}';
        tags.add([
          'price',
          'lightning',
          planId,
          p.name,
          p.amount.toString(),
          p.interval,
        ]);
        if (!tags.any((t) => t[0] == 'currency' && t[1] == 'lightning')) {
          tags.add(['currency', 'lightning', 'SATS']);
        }
        if (p.discount > 0) {
          tags.add([
            'discount',
            'lightning',
            planId,
            p.discount.toString(),
            'percentage',
          ]);
        }
      }
    }

    return tags;
  }

  Future<bool> _publishAndReload(
    CreatorPlans? current,
    List<List<String>> pricing,
    String? account,
  ) async {
    if (!_isSameAccount(account)) return _failed('publish', 'Account changed');
    final tags = CreatorPlans.tagsWithPricing(current, pricing);
    final override = _publishOverride;
    if (override != null) {
      final published = await override(tags);
      await load();
      return published;
    }
    final event = await _publish(current, tags);
    await load(published: event == null ? null : CreatorPlans(event));
    return event != null;
  }

  Future<Event?> _publish(
    CreatorPlans? current,
    List<List<String>> tags,
  ) async {
    final signer = currentSigner;
    if (signer == null) return null;
    try {
      final event = CreatorPlans.replacing(
        current,
        creator: signer.getPublicKey(),
        tags: tags,
        now: currentUnixTimestampSeconds(),
      );
      await signer.sign(event);
      if (event.sig.isEmpty) return null;
      return await _repository.publish(event) ? event : null;
    } catch (e) {
      lg.e('PlansCubit._publish: $e');
      return null;
    }
  }

  static bool _parseBool(dynamic value) {
    if (value is bool) return value;
    if (value is int) return value != 0;
    if (value is String) return value == 'true' || value == '1';
    return false;
  }

  List<YakiProPrice>? _toPriceList(dynamic result) {
    if (result is List) {
      return result
          .whereType<Map<String, dynamic>>()
          .map(YakiProPrice.fromJson)
          .toList();
    }
    return null;
  }
}
