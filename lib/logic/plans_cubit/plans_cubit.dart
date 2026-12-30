import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../models/creator_plans.dart';
import '../../models/yakipro_plans_model.dart';
import '../../repositories/creator_plans_editor.dart';
import '../../repositories/creator_plans_repository.dart';
import '../../repositories/http_functions_repository.dart';
import '../../utils/timed_signer.dart';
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
    Future<List<dynamic>?> Function()? getSubPlans,
    Future<Map<String, dynamic>?> Function()? getProvider,
    CreatorPlansRepository repository = const CreatorPlansRepository(),
    Future<void> Function(String pubkey, String? event)? savePendingPlans,
    this.retryDelay = const Duration(seconds: 2),
    this.signTimeout = TimedSigner.signTimeout,
  }) : _getSubPlans = getSubPlans ?? HttpFunctionsRepository.yakiProGetSubPlans,
       _getProvider = getProvider ?? HttpFunctionsRepository.yakiProGetProvider,
       _repository = repository,
       _savePendingPlans =
           savePendingPlans ??
           ((pubkey, event) =>
               localDatabaseRepository.setPendingPlans(pubkey, event)),
       _postProducts =
           postProducts ?? HttpFunctionsRepository.yakiProPostProducts,
       _changeProductStatus =
           changeProductStatus ??
           HttpFunctionsRepository.yakiProChangeProductStatus,
       _removeProduct =
           removeProductRequest ?? HttpFunctionsRepository.yakiProRemoveProduct,
       super(const PlansState());

  final Future<List<dynamic>?> Function() _getSubPlans;
  final Future<Map<String, dynamic>?> Function() _getProvider;
  final CreatorPlansRepository _repository;
  final Future<void> Function(String pubkey, String? event) _savePendingPlans;
  final Duration retryDelay;
  final Duration signTimeout;
  final Future<dynamic> Function({
    required List<Map<String, dynamic>> pricings,
    required String currency,
    required String method,
  })
  _postProducts;
  final Future<bool> Function({required String method}) _changeProductStatus;
  final Future<bool> Function({required String priceId, required String method})
  _removeProduct;

  static final _lightningId = RegExp(r'^p(\d{1,9})$');

  int _generation = 0;

  /// The newest plans seen here: relays can still have older ones.
  CreatorPlans? _known;

  /// Set while it is not clear whether the last new prices were saved, so that
  /// saving again does not make them twice.
  Set<String?>? _idsBeforePost;

  static String? get _pubkey => currentSigner?.getPublicKey();

  /// Not whether this is closed: what the payments API has already saved must
  /// still be published when the screen is left.
  bool _isAccount(String account) => _pubkey == account;

  CreatorPlansEditor _editor(String account) => CreatorPlansEditor(
    plans: _repository,
    account: account,
    isActive: () => _isAccount(account),
    knownPlans: () => switch (_knownOf(account)) {
      final known? => OwnPlans.loaded(known),
      null => null,
    },
    savePending: _savePendingPlans,
    retryDelay: retryDelay,
    signTimeout: signTimeout,
  );

  CreatorPlans? _knownOf(String account) =>
      _known?.event.pubkey == account ? _known : null;

  /// [PlansState.edits], but right after the screen is closed too: a save that
  /// is still running must know what is already saved.
  PlansEdits _edits = const PlansEdits();

  void edit(PlansEdits edits) {
    _edits = edits;
    emit(state.copyWith(edits: edits));
  }

  /// Switching off also drops the new prices, which are no longer on screen.
  void switchFiat(bool isEnabled) => edit(
    (isEnabled ? _edits : _edits.withFiat(const [])).withFiatEnabled(
      isEnabled == state.plans.isFiatEnabled ? null : isEnabled,
    ),
  );

  void switchLightning(bool isEnabled) => edit(
    (isEnabled ? _edits : _edits.withLn(const [])).withLnEnabled(
      isEnabled == state.plans.isLnEnabled ? null : isEnabled,
    ),
  );

  Future<void> load() async {
    if (state.status == PlansStatus.saving) return;
    final account = _pubkey;
    final generation = ++_generation;
    bool isCurrent() =>
        !isClosed && generation == _generation && _pubkey == account;
    emit(state.copyWith(status: PlansStatus.loading));
    try {
      final (server, providerJson, loaded) = await (
        _loadServer(),
        _getProvider(),
        _repository.load(account ?? ''),
      ).wait;
      if (!isCurrent()) return;

      final known = account == null ? null : _knownOf(account);
      final own =
          loaded.isKnown &&
              known != null &&
              (loaded.plans?.event.createdAt ?? 0) < known.event.createdAt
          ? OwnPlans.loaded(known)
          : loaded;
      _known = own.plans ?? known;
      if (server != null) _dropSavedEdits(server);
      emit(
        _shown(server, own).copyWith(
          provider: providerJson == null
              ? null
              : YakiProProviderAccount.fromJson(providerJson),
        ),
      );
    } catch (e) {
      if (!isCurrent()) return;
      lg.e('PlansCubit.load: ${e.runtimeType}');
      emit(
        state.copyWith(status: PlansStatus.error, errorMessage: e.toString()),
      );
    }
  }

  PlansState _shown(YakiProPlans? server, OwnPlans own) {
    final ln = own.plans?.lightningPrices ?? const <YakiProPrice>[];
    return state.copyWith(
      status: PlansStatus.loaded,
      plans: YakiProPlans(
        fiat: server?.fiat ?? const [],
        crypto: server?.crypto ?? const [],
        ln: ln,
        isFiatEnabled: server?.isFiatEnabled ?? false,
        isCryptoEnabled: server?.isCryptoEnabled ?? false,
        isLnEnabled: ln.isNotEmpty,
        fiatCurrency: server?.fiatCurrency,
      ),
      isLightningKnown: own.isKnown,
      isFiatKnown: server != null,
      needsPublish: own.isKnown && _needsPublish(server, own.plans),
    );
  }

  bool _needsPublish(YakiProPlans? server, CreatorPlans? published) {
    if (published != null &&
        _repository.pendingOf(published.event.pubkey)?.id ==
            published.event.id) {
      return true;
    }
    if (server == null) return false;
    final saved = {
      if (server.isFiatEnabled)
        for (final price in server.fiat) price.id ?? '',
    };
    final shown = published?.priceIds('fiat') ?? const <String>{};
    return saved.length != shown.length || !saved.containsAll(shown);
  }

  /// Null when the payments API does not answer.
  Future<YakiProPlans?> _loadServer() async {
    final plans = await _orNull(_getSubPlans);
    return plans == null ? null : _parsePlans(plans);
  }

  static Future<T?> _orNull<T>(Future<T?> Function() request) async {
    try {
      return await request();
    } catch (e) {
      lg.i('PlansCubit: ${e.runtimeType}');
      return null;
    }
  }

  YakiProPlans _parsePlans(List<dynamic> apiPlans) {
    final fiatEntry = apiPlans.firstWhere(
      (p) => p['provider'] == 'stripe-fiat',
      orElse: () => null,
    );
    final cryptoEntry = apiPlans.firstWhere(
      (p) => p['provider'] == 'stripe-crypto',
      orElse: () => null,
    );
    return YakiProPlans(
      fiat: _parsePrices(fiatEntry?['pricing']),
      crypto: _parsePrices(cryptoEntry?['pricing']),
      isFiatEnabled: _parseBool(fiatEntry?['active']),
      isCryptoEnabled: _parseBool(cryptoEntry?['active']),
      fiatCurrency: fiatEntry?['currency'] as String?,
    );
  }

  static List<YakiProPrice> _parsePrices(dynamic prices) => [
    if (prices is List)
      for (final price in prices)
        if (price is Map<String, dynamic>) YakiProPrice.fromJson(price),
  ];

  /// Adds [PlansState.edits] to what is saved and published now, which can be
  /// newer than what the screen shows.
  Future<PlansSaveResult> save() {
    final edits = _edits;
    return _change(
      needsServer: edits.fiat.isNotEmpty || edits.enableFiat != null,
      onServer: _saveFiat,
      lightning: edits.ln.isEmpty && edits.enableLn == null
          ? null
          : (current) => _withEdits(current, edits),
      onPublished: () => edit(_edits.withLn(const []).withLnEnabled(null)),
    );
  }

  Future<PlansSaveResult> removeProduct({
    required String priceId,
    required String method,
  }) => method == 'lightning'
      // Lightning tiers live only on Nostr, so there is no product to remove.
      ? _change(
          needsServer: false,
          lightning: (current) => _withoutPrice(current, priceId),
        )
      : _change(
          needsServer: true,
          onServer: (server, account) => _removeFiat(server, priceId),
        );

  Future<PlansSaveResult> _change({
    required bool needsServer,
    Future<(YakiProPlans, bool)> Function(YakiProPlans server, String account)?
    onServer,
    List<List<String>> Function(List<List<String>> current)? lightning,
    void Function()? onPublished,
  }) async {
    final account = _pubkey;
    if (account == null || state.status == PlansStatus.saving) {
      return PlansSaveResult.failed;
    }
    _generation++;
    emit(state.copyWith(status: PlansStatus.saving));

    YakiProPlans? server;
    var own = const OwnPlans.notLoaded();
    PlansSaveResult finish(PlansSaveResult result) {
      emit(
        _isAccount(account) && own.isKnown
            ? _shown(server, own)
            : state.copyWith(status: PlansStatus.loaded),
      );
      return result;
    }

    try {
      final editor = _editor(account);
      final (loadedServer, loaded) = await (
        _loadServer(),
        editor.current(),
      ).wait;
      if (!_isAccount(account)) return finish(PlansSaveResult.failed);
      if (!loaded.isKnown || (loadedServer == null && needsServer)) {
        return finish(PlansSaveResult.notLoaded);
      }
      server = loadedServer;
      own = loaded;

      if (server != null && onServer != null) {
        final (saved, isSaved) = await onServer(server, account);
        server = saved;
        if (!isSaved || !_isAccount(account)) {
          return finish(PlansSaveResult.failed);
        }
        // That can take long enough for the plans to be changed elsewhere.
        final latest = await editor.current();
        if (!latest.isKnown || !_isAccount(account)) {
          return finish(PlansSaveResult.notPublished);
        }
        own = latest;
      }

      final result = await editor.setPricing(
        own.plans,
        [
          ..._gatewayTags(account),
          if (server != null) ..._fiatTags(server),
          ...?lightning?.call(own.plans?.pricingOf('lightning') ?? const []),
        ],
        replacing: {
          if (server != null) 'fiat',
          if (lightning != null) 'lightning',
        },
        onSigned: (plans) {
          _known = plans;
          own = OwnPlans.loaded(plans);
          onPublished?.call();
        },
      );
      return finish(
        result == PlansEditResult.done
            ? PlansSaveResult.done
            : PlansSaveResult.notPublished,
      );
    } catch (e) {
      lg.e('PlansCubit.change: ${e.runtimeType}');
      return finish(PlansSaveResult.failed);
    }
  }

  /// The plans as they are on the server now, and whether everything the user
  /// asked for is in them.
  Future<(YakiProPlans, bool)> _saveFiat(
    YakiProPlans before,
    String account,
  ) async {
    _dropSavedEdits(before);
    var server = before;
    final added = _edits.fiat;
    if (added.isNotEmpty) {
      final currency =
          (before.fiatCurrency ?? localDatabaseRepository.getActiveCurrency())
              .toUpperCase();
      // The currency was set elsewhere since the user typed the amount.
      if (added.any(
        (p) => (p.currency ?? currency).toUpperCase() != currency,
      )) {
        edit(_edits.withFiat(const []));
        return (server, false);
      }
      final ids = {for (final price in before.fiat) price.id};
      _idsBeforePost = ids;
      final answer = await _orNull<dynamic>(
        () => _postProducts(
          pricings: added.map((p) => p.toJson()).toList(),
          currency: currency,
          method: 'fiat',
        ),
      );
      if (!_isAccount(account)) return (server, false);

      // The answer may hold every price or only the new ones.
      final reloaded = await _loadServer();
      if (!_isAccount(account)) return (server, false);
      final prices = <String, YakiProPrice>{
        for (final price in [
          ...(reloaded ?? before).fiat,
          ..._parsePrices(answer),
        ])
          if (price.id?.isNotEmpty ?? false) price.id!: price,
      };
      final created = prices.keys.where((id) => !ids.contains(id)).length;
      server = _withFiat(reloaded ?? before, prices.values.toList());
      if (answer is List && created >= added.length) {
        _idsBeforePost = null;
        edit(_edits.withFiat(const []));
      } else {
        _dropSavedEdits(server, isFinal: false);
        if (_edits.fiat.isNotEmpty) return (server, false);
        _idsBeforePost = null;
      }
      // A first price may have turned fiat on by itself.
      if (reloaded == null && _edits.enableFiat != null) return (server, false);
    }

    // The API can only flip the switch, so it has to be known how it is now.
    final isEnabled = _edits.enableFiat;
    if (isEnabled != null && isEnabled != server.isFiatEnabled) {
      final isChanged =
          await _orNull(() => _changeProductStatus(method: 'fiat')) ?? false;
      if (!_isAccount(account)) return (server, false);
      final now = isChanged
          ? isEnabled
          : (await _loadServer())?.isFiatEnabled ?? server.isFiatEnabled;
      server = _withFiat(server, server.fiat, isEnabled: now);
      if (now != isEnabled) return (server, false);
    }
    edit(_edits.withFiatEnabled(null));
    return (server, true);
  }

  Future<(YakiProPlans, bool)> _removeFiat(
    YakiProPlans before,
    String priceId,
  ) async {
    bool isIn(YakiProPlans plans) => plans.fiat.any((p) => p.id == priceId);

    if (isIn(before)) {
      final isRemoved =
          await _orNull(
            () => _removeProduct(priceId: priceId, method: 'fiat'),
          ) ??
          false;
      if (!isRemoved) {
        final now = await _loadServer();
        if (now == null || isIn(now)) return (now ?? before, false);
      }
    }
    return (
      _withFiat(before, before.fiat.where((p) => p.id != priceId).toList()),
      true,
    );
  }

  /// New prices the server has after all, although it did not say so.
  void _dropSavedEdits(YakiProPlans server, {bool isFinal = true}) {
    final before = _idsBeforePost;
    if (before == null) return;
    final created = [
      for (final price in server.fiat)
        if (!before.contains(price.id)) price,
    ];
    final left = <YakiProPrice>[];
    for (final price in _edits.fiat) {
      final match = created.indexWhere(
        (p) => p.name == price.name && p.amount == price.amount,
      );
      match < 0 ? left.add(price) : created.removeAt(match);
    }
    if (left.length != _edits.fiat.length) {
      edit(_edits.withFiat(left));
    }
    if (isFinal && left.isEmpty) _idsBeforePost = null;
  }

  static YakiProPlans _withFiat(
    YakiProPlans plans,
    List<YakiProPrice> fiat, {
    bool? isEnabled,
  }) => YakiProPlans(
    fiat: fiat,
    crypto: plans.crypto,
    isFiatEnabled: isEnabled ?? plans.isFiatEnabled,
    isCryptoEnabled: plans.isCryptoEnabled,
    fiatCurrency: plans.fiatCurrency,
  );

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

  static List<List<String>> _gatewayTags(String account) => [
    ['d', yakiProGatewayPubkey],
    ['u', '$yakiProGatewayUrl$account'],
    ['gateway', yakiProGatewayPubkey],
  ];

  static List<List<String>> _fiatTags(YakiProPlans server) {
    if (!server.isFiatEnabled || server.fiat.isEmpty) return const [];
    final currency =
        server.fiat.map((p) => p.currency).nonNulls.firstOrNull ??
        server.fiatCurrency;
    return [
      ['method', 'fiat', 'Fiat', 'fiat'],
      if (currency != null) ['currency', 'fiat', currency],
      for (final price in server.fiat)
        ..._priceTags('fiat', price.id ?? '', price),
    ];
  }

  static List<List<String>> _priceTags(
    String method,
    String id,
    YakiProPrice price,
  ) => [
    ['price', method, id, price.name, price.amount.toString(), price.interval],
    if (price.discount > 0)
      ['discount', method, id, price.discount.toString(), 'percentage'],
  ];

  static List<List<String>> _withEdits(
    List<List<String>> current,
    PlansEdits edits,
  ) {
    final isEnabled =
        edits.enableLn ?? (current.isNotEmpty || edits.ln.isNotEmpty);
    if (!isEnabled) return const [];
    if (edits.ln.isEmpty) return current;
    bool has(String name) => current.any((t) => t[0] == name);
    var last = 0;
    for (final tag in current) {
      if (tag.length < 3) continue;
      final number = int.parse(_lightningId.firstMatch(tag[2])?[1] ?? '0');
      if (number > last) last = number;
    }
    return [
      if (!has('method')) ['method', 'lightning', 'Lightning', 'lightning'],
      ...current,
      if (!has('currency')) ['currency', 'lightning', 'SATS'],
      for (final (index, price) in edits.ln.indexed)
        ..._priceTags('lightning', 'p${last + index + 1}', price),
    ];
  }

  static List<List<String>> _withoutPrice(
    List<List<String>> current,
    String priceId,
  ) {
    final left = [
      for (final tag in current)
        if (tag.length < 3 ||
            (tag[0] != 'price' && tag[0] != 'discount') ||
            tag[2] != priceId)
          tag,
    ];
    return left.any((t) => t[0] == 'price') ? left : const [];
  }

  static bool _parseBool(dynamic value) {
    if (value is bool) return value;
    if (value is int) return value != 0;
    if (value is String) return value == 'true' || value == '1';
    return false;
  }
}
