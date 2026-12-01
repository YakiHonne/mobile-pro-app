import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../repositories/http_functions_repository.dart';
import '../../repositories/localdatabase_repository.dart';
import '../../utils/bot_toast_util.dart';
import '../subscription_cubit/usage_limit.dart';

part 'second_reader_state.dart';

const _kLastPersonaKey = 'sr_last_persona_id';
const _kReactionsPrefix = 'sr_reactions_v2_';

class SecondReaderCubit extends Cubit<SecondReaderState> {
  SecondReaderCubit({
    this.owner,
    bool Function()? isEditorActive,
    @visibleForTesting
    Future<Map<String, dynamic>?> Function(String, String)? request,
    @visibleForTesting UsageLimit? Function()? cachedLimit,
    @visibleForTesting Future<UsageLimit?> Function()? checkLimit,
    @visibleForTesting void Function()? refreshUsage,
    @visibleForTesting void Function(UsageLimit)? showLimit,
  }) : _isEditorActive = isEditorActive ?? _alwaysActive,
       _request = request ?? _defaultRequest,
       _cachedLimit = cachedLimit ?? _defaultCachedLimit,
       _checkLimit = checkLimit,
       _refreshUsage = refreshUsage ?? refreshUsageAfterCall,
       _showLimit = showLimit ?? _defaultShowLimit,
       super(
         SecondReaderState(
           lastUsedPersonaId: prefs.getString(_kLastPersonaKey),
         ),
       );

  final String? owner;
  final bool Function() _isEditorActive;
  final Future<Map<String, dynamic>?> Function(String, String) _request;
  final UsageLimit? Function() _cachedLimit;
  final Future<UsageLimit?> Function()? _checkLimit;
  final void Function() _refreshUsage;
  final void Function(UsageLimit) _showLimit;
  static bool _alwaysActive() => true;
  static Future<Map<String, dynamic>?> _defaultRequest(
    String article,
    String persona,
  ) => HttpFunctionsRepository.secondReaderAnalyze(
    article: article,
    personaId: persona,
  );
  static UsageLimit? _defaultCachedLimit() =>
      usageLimitFor(kUsageKeySecondReader);
  static void _defaultShowLimit(UsageLimit limit) =>
      BotToastUtils.showError(limit.message);
  String? _articleHash;

  String _hash(String value) => sha256.convert(utf8.encode(value)).toString();
  String? _key(String personaId) => owner == null || _articleHash == null
      ? null
      : '$_kReactionsPrefix${_hash(jsonEncode([owner, _articleHash, personaId]))}';

  // In-memory cache: personaId → reactions. Mirrors prefs for fast access.
  final Map<String, List<PersonaReaction>> _cache = {};
  int _generation = 0;

  @override
  Future<void> close() {
    _generation++;
    return super.close();
  }

  bool _current(int generation) =>
      !isClosed && generation == _generation && _isEditorActive();

  @override
  void emit(SecondReaderState state) {
    if (!isClosed) super.emit(state);
  }

  Future<void> selectPersona(
    SecondReaderPersona persona,
    String article,
  ) async {
    if (state.isAnalyzing || !_isEditorActive()) return;
    final generation = ++_generation;
    final articleHash = _hash(article);
    if (_articleHash != articleHash) {
      _cache.clear();
      _articleHash = articleHash;
    }
    // Check in-memory cache first.
    final cached = _cache[persona.id];
    if (cached != null && cached.isNotEmpty) {
      emit(
        state.copyWith(
          view: SecondReaderView.active,
          activePersona: () => persona,
          lastUsedPersonaId: () => persona.id,
          reactions: cached,
          error: () => null,
        ),
      );
      prefs.setString(_kLastPersonaKey, persona.id);
      return;
    }

    // Check prefs (restored after app restart).
    final persisted = _loadCached(persona.id);
    if (persisted.isNotEmpty) {
      _cache[persona.id] = persisted;
      emit(
        state.copyWith(
          view: SecondReaderView.active,
          activePersona: () => persona,
          lastUsedPersonaId: () => persona.id,
          reactions: persisted,
          error: () => null,
        ),
      );
      prefs.setString(_kLastPersonaKey, persona.id);
      return;
    }

    final wordCount = article
        .trim()
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .length;
    if (wordCount < 50) {
      emit(state.copyWith(error: () => 'min_words'));
      return;
    }

    // Cached personas above stay readable when out of quota; only a fresh
    // analysis spends one.
    final quota = _cachedLimit();
    if (quota != null) {
      _showLimit(quota);
      return;
    }

    emit(
      state.copyWith(
        activePersona: () => persona,
        lastUsedPersonaId: () => persona.id,
        isAnalyzing: true,
        error: () => null,
        reactions: [],
      ),
    );

    try {
      final result = await _request(article, persona.id);
      if (!_current(generation)) return;
      if (result == null) throw StateError('Empty response');

      final rawList = result['reactions'];
      final reactions = (rawList is List)
          ? rawList
                .whereType<Map<String, dynamic>>()
                .map(PersonaReaction.fromJson)
                .toList()
          : <PersonaReaction>[];

      _cache[persona.id] = reactions;
      _persist(persona.id, reactions);
      prefs.setString(_kLastPersonaKey, persona.id);

      emit(
        state.copyWith(
          view: SecondReaderView.active,
          reactions: reactions,
          isAnalyzing: false,
        ),
      );
      _refreshUsage();
    } on DioException catch (e) {
      await _emitFailure(e.message ?? 'error', generation);
    } catch (_) {
      await _emitFailure('error', generation);
    }
  }

  /// The toast replaces the inline error when the failure was a quota
  /// rejection, so the two don't report the same thing twice.
  Future<void> _emitFailure(String error, int generation) async {
    if (!_current(generation)) return;
    UsageLimit? limit;
    try {
      limit = _checkLimit != null
          ? await _checkLimit()
          : await checkUsageLimit(
              kUsageKeySecondReader,
              isCurrent: () => _current(generation),
            );
    } catch (_) {
      // A failed usage refresh remains a generic analysis failure.
    }
    if (!_current(generation)) return;
    emit(
      state.copyWith(
        isAnalyzing: false,
        error: () => limit == null ? error : null,
      ),
    );
    if (limit != null) _showLimit(limit);
  }

  void switchToPicker() {
    if (!_isEditorActive()) return;
    emit(state.copyWith(view: SecondReaderView.picker));
  }

  void ignore(PersonaReaction reaction) {
    if (!_isEditorActive()) return;
    final updated = state.reactions
        .map(
          (r) => r == reaction ? r.copyWith(status: ReactionStatus.ignored) : r,
        )
        .toList();
    final id = state.activePersona?.id ?? '';
    _cache[id] = updated;
    _persist(id, updated);
    emit(state.copyWith(reactions: updated));
  }

  void markFixed(PersonaReaction reaction) {
    if (!_isEditorActive()) return;
    final updated = state.reactions
        .map(
          (r) => r == reaction ? r.copyWith(status: ReactionStatus.fixed) : r,
        )
        .toList();
    final id = state.activePersona?.id ?? '';
    _cache[id] = updated;
    _persist(id, updated);
    emit(state.copyWith(reactions: updated));
  }

  void clearReactions() {
    if (!_isEditorActive()) return;
    final id = state.activePersona?.id;
    if (id != null) {
      _cache.remove(id);
      final key = _key(id);
      if (key != null) prefs.remove(key);
    }
    emit(state.copyWith(reactions: [], error: () => null));
  }

  void dismissError() {
    emit(state.copyWith(error: () => null));
  }

  /// Wipes cached reactions for every persona, e.g. when the article they
  /// were written against is deleted.
  static void clearAllReactions() {
    for (final persona in secondReaderPersonas) {
      prefs.remove('$_kReactionsPrefix${persona.id}');
    }
  }

  // ── Prefs helpers ─────────────────────────────────────────────────────────

  void _persist(String personaId, List<PersonaReaction> reactions) {
    final key = _key(personaId);
    if (key == null) return;
    final json = jsonEncode(reactions.map((r) => r.toJson()).toList());
    prefs.setString(key, json);
  }

  List<PersonaReaction> _loadCached(String personaId) {
    final key = _key(personaId);
    final raw = key == null ? null : prefs.getString(key);
    if (raw == null) return [];
    try {
      final list = jsonDecode(raw) as List;
      return list
          .whereType<Map<String, dynamic>>()
          .map(PersonaReaction.fromJson)
          .toList();
    } catch (_) {
      return [];
    }
  }
}
