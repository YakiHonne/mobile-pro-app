import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../globals.dart';
import '../../repositories/http_functions_repository.dart';
import '../../repositories/localdatabase_repository.dart';
import '../../utils/bot_toast_util.dart';
import '../subscription_cubit/usage_limit.dart';

part 'second_reader_state.dart';

const _kLastPersonaKey = 'sr_last_persona_id';
const _kReactionsPrefix = 'sr_reactions_';

typedef SecondReaderAnalyzer =
    Future<Map<String, dynamic>?> Function({
      required String article,
      required String personaId,
    });

/// Stable across launches, unlike [String.hashCode].
String secondReaderContentHash(String article) {
  var hash = 0x811c9dc5;
  for (final unit in article.trim().codeUnits) {
    hash = ((hash ^ unit) * 0x01000193) & 0xffffffff;
  }
  return hash.toRadixString(16);
}

class SecondReaderCubit extends Cubit<SecondReaderState> {
  SecondReaderCubit({
    SecondReaderAnalyzer? analyze,
    String Function()? pubkey,
    Future<UsageLimit?> Function()? checkLimit,
  }) : _analyze = analyze ?? HttpFunctionsRepository.secondReaderAnalyze,
       _pubkey = pubkey ?? (() => currentSigner?.getPublicKey() ?? ''),
       _checkLimit =
           checkLimit ?? (() => checkUsageLimit(kUsageKeySecondReader)),
       super(
         SecondReaderState(lastUsedPersonaId: prefs.getString(_kLastPersonaKey)),
       );

  final SecondReaderAnalyzer _analyze;
  final String Function() _pubkey;
  final Future<UsageLimit?> Function() _checkLimit;

  final Map<String, List<PersonaReaction>> _cache = {};
  String? _activeKey;

  @override
  void emit(SecondReaderState state) {
    if (!isClosed) super.emit(state);
  }

  String _cacheKey(String personaId, String article) =>
      '${_pubkey()}_${personaId}_${secondReaderContentHash(article)}';

  Future<void> selectPersona(
    SecondReaderPersona persona,
    String article,
  ) async {
    if (state.isAnalyzing) return;

    final key = _cacheKey(persona.id, article);

    final cached = _cache[key] ?? _loadCached(key);
    if (cached.isNotEmpty) {
      _cache[key] = cached;
      _activeKey = key;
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
    final quota = usageLimitFor(kUsageKeySecondReader);
    if (quota != null) {
      BotToastUtils.showError(quota.message);
      return;
    }

    _activeKey = key;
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
      final result = await _analyze(article: article, personaId: persona.id);
      if (result == null) {
        await _emitFailure('error');
        return;
      }

      final rawList = result['reactions'];
      final reactions = (rawList is List)
          ? rawList
                .whereType<Map<String, dynamic>>()
                .map(PersonaReaction.fromJson)
                .toList()
          : <PersonaReaction>[];

      _cache[key] = reactions;
      _persist(key, reactions);
      prefs.setString(_kLastPersonaKey, persona.id);

      emit(
        state.copyWith(
          view: SecondReaderView.active,
          reactions: reactions,
          isAnalyzing: false,
        ),
      );
      refreshUsageAfterCall();
    } on DioException catch (e) {
      await _emitFailure(e.message ?? 'error');
    } catch (_) {
      await _emitFailure('error');
    }
  }

  /// The toast replaces the inline error when the failure was a quota
  /// rejection, so the two don't report the same thing twice.
  Future<void> _emitFailure(String error) async {
    UsageLimit? limit;
    try {
      limit = await _checkLimit();
    } catch (_) {
      limit = null;
    }
    emit(
      state.copyWith(
        isAnalyzing: false,
        error: () => limit == null ? error : null,
      ),
    );
    if (limit != null) BotToastUtils.showError(limit.message);
  }

  void switchToPicker() {
    emit(state.copyWith(view: SecondReaderView.picker));
  }

  void ignore(PersonaReaction reaction) =>
      _setStatus(reaction, ReactionStatus.ignored);

  void markFixed(PersonaReaction reaction) =>
      _setStatus(reaction, ReactionStatus.fixed);

  void _setStatus(PersonaReaction reaction, ReactionStatus status) {
    final updated = state.reactions
        .map((r) => r == reaction ? r.copyWith(status: status) : r)
        .toList();
    final key = _activeKey;
    if (key != null) {
      _cache[key] = updated;
      _persist(key, updated);
    }
    emit(state.copyWith(reactions: updated));
  }

  void clearReactions() {
    final key = _activeKey;
    if (key != null) {
      _cache.remove(key);
      prefs.remove('$_kReactionsPrefix$key');
    }
    emit(state.copyWith(reactions: [], error: () => null));
  }

  void dismissError() {
    emit(state.copyWith(error: () => null));
  }

  /// Wipes every cached reaction, for any account, persona or article version.
  static Future<void> clearAllReactions() async {
    final keys = prefs
        .getKeys()
        .where((k) => k.startsWith(_kReactionsPrefix))
        .toList();
    for (final key in keys) {
      await prefs.remove(key);
    }
  }

  // ── Prefs helpers ─────────────────────────────────────────────────────────

  void _persist(String key, List<PersonaReaction> reactions) {
    final json = jsonEncode(reactions.map((r) => r.toJson()).toList());
    prefs.setString('$_kReactionsPrefix$key', json);
  }

  List<PersonaReaction> _loadCached(String key) {
    final raw = prefs.getString('$_kReactionsPrefix$key');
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
