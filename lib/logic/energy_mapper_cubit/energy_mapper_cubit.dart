import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter/foundation.dart';

import '../../repositories/http_functions_repository.dart';
import '../../utils/bot_toast_util.dart';
import '../../utils/utils.dart';
import '../subscription_cubit/usage_limit.dart';

part 'energy_mapper_state.dart';

class EnergyMapperCubit extends Cubit<EnergyMapperState> {
  EnergyMapperCubit({
    @visibleForTesting Future<Map<String, dynamic>?> Function(String)? request,
    @visibleForTesting UsageLimit? Function()? cachedLimit,
    @visibleForTesting Future<UsageLimit?> Function()? checkLimit,
    @visibleForTesting void Function()? refreshUsage,
    @visibleForTesting void Function(UsageLimit)? showLimit,
  }) : _request = request ?? HttpFunctionsRepository.yakiProEnergyMapper,
       _cachedLimit = cachedLimit ?? _defaultCachedLimit,
       _checkLimit = checkLimit,
       _refreshUsage = refreshUsage ?? refreshUsageAfterCall,
       _showLimit = showLimit ?? _defaultShowLimit,
       super(const EnergyMapperState());

  final Future<Map<String, dynamic>?> Function(String) _request;
  final UsageLimit? Function() _cachedLimit;
  final Future<UsageLimit?> Function()? _checkLimit;
  final void Function() _refreshUsage;
  final void Function(UsageLimit) _showLimit;
  static UsageLimit? _defaultCachedLimit() =>
      usageLimitFor(kUsageKeyEnergyMapper);
  static void _defaultShowLimit(UsageLimit limit) =>
      BotToastUtils.showError(limit.message);
  int _generation = 0;
  String? _content;
  bool _current(int generation) => !isClosed && generation == _generation;

  @override
  Future<void> close() {
    _generation++;
    return super.close();
  }

  @override
  void emit(EnergyMapperState state) {
    if (!isClosed) super.emit(state);
  }

  Future<void> analyze(String content) async {
    // A repeat of the in-flight text would spend quota twice; new text
    // supersedes it.
    if (state.isLoading && content == _content) return;
    _content = content;
    final generation = ++_generation;
    if (content.trim().isEmpty) {
      emit(const EnergyMapperState());
      return;
    }

    final quota = _cachedLimit();
    if (quota != null) {
      emit(state.copyWith(isLoading: false, error: () => quota.message));
      _showLimit(quota);
      return;
    }

    emit(state.copyWith(isLoading: true, error: () => null));

    try {
      final data = await _request(content.trim());
      if (!_current(generation)) return;

      if (data == null) {
        emit(
          state.copyWith(isLoading: false, error: () => t.energy_mapper_error),
        );
        await _warnIfLimitReached(generation);
        return;
      }

      final rawSentences = data['sentences'] as List<dynamic>? ?? [];
      final sentences = rawSentences.map((s) {
        final energy = (s['energy'] as num?)?.toDouble() ?? 0.0;
        return SentenceEnergy(
          index: (s['index'] as num?)?.toInt() ?? 0,
          text: s['text'] as String? ?? '',
          score: (energy * 100).clamp(0.0, 100.0),
          label: s['label'] as String? ?? '',
          reasons: [
            if ((s['reason'] as String?)?.isNotEmpty == true)
              s['reason'] as String,
          ],
        );
      }).toList();

      emit(
        EnergyMapperState(
          sentences: sentences,
          summary: data['summary'] as String?,
          isLoading: false,
        ),
      );
      _refreshUsage();
    } catch (e) {
      if (!_current(generation)) return;
      lg.i(e);
      emit(
        state.copyWith(isLoading: false, error: () => t.energy_mapper_error),
      );
      await _warnIfLimitReached(generation);
    }
  }

  Future<void> _warnIfLimitReached(int generation) async {
    UsageLimit? limit;
    try {
      limit = _checkLimit != null
          ? await _checkLimit()
          : await checkUsageLimit(
              kUsageKeyEnergyMapper,
              isCurrent: () => _current(generation),
            );
    } catch (_) {
      return;
    }
    if (_current(generation) && limit != null) {
      _showLimit(limit);
    }
  }

  void selectSentence(int index) {
    emit(state.copyWith(selectedIndex: () => index));
  }

  void clearSelection() {
    emit(state.copyWith(selectedIndex: () => null));
  }
}
