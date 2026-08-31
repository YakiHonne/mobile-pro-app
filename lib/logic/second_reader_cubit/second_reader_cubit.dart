import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../repositories/http_functions_repository.dart';
import '../../repositories/localdatabase_repository.dart';
import '../../utils/bot_toast_util.dart';
import '../subscription_cubit/usage_limit.dart';

part 'second_reader_state.dart';

const _kLastPersonaKey = 'sr_last_persona_id';
const _kReactionsPrefix = 'sr_reactions_';

class SecondReaderCubit extends Cubit<SecondReaderState> {
  SecondReaderCubit()
    : super(
        SecondReaderState(lastUsedPersonaId: prefs.getString(_kLastPersonaKey)),
      );

  // In-memory cache: personaId → reactions. Mirrors prefs for fast access.
  final Map<String, List<PersonaReaction>> _cache = {};

  @override
  void emit(SecondReaderState state) {
    if (!isClosed) super.emit(state);
  }

  Future<void> selectPersona(
    SecondReaderPersona persona,
    String article,
  ) async {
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
    final quota = usageLimitFor(kUsageKeySecondReader);
    if (quota != null) {
      BotToastUtils.showError(quota.message);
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
      final result = await HttpFunctionsRepository.secondReaderAnalyze(
        article: article,
        personaId: persona.id,
      );

      final rawList = result?['reactions'];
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
    final limit = await checkUsageLimit(kUsageKeySecondReader);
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

  void ignore(PersonaReaction reaction) {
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
    final id = state.activePersona?.id;
    if (id != null) {
      _cache.remove(id);
      prefs.remove('$_kReactionsPrefix$id');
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
    final json = jsonEncode(reactions.map((r) => r.toJson()).toList());
    prefs.setString('$_kReactionsPrefix$personaId', json);
  }

  List<PersonaReaction> _loadCached(String personaId) {
    final raw = prefs.getString('$_kReactionsPrefix$personaId');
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
