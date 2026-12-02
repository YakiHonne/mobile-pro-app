import 'package:flutter_bloc/flutter_bloc.dart';

import '../../repositories/http_functions_repository.dart';
import '../../utils/bot_toast_util.dart';
import '../../utils/utils.dart';
import '../subscription_cubit/usage_limit.dart';

part 'energy_mapper_state.dart';

class EnergyMapperCubit extends Cubit<EnergyMapperState> {
  EnergyMapperCubit() : super(const EnergyMapperState());

  @override
  void emit(EnergyMapperState state) {
    if (!isClosed) super.emit(state);
  }

  Future<void> analyze(String content) async {
    if (state.isLoading) return;
    if (content.trim().isEmpty) {
      emit(const EnergyMapperState());
      return;
    }

    final quota = usageLimitFor(kUsageKeyEnergyMapper);
    if (quota != null) {
      emit(state.copyWith(isLoading: false, error: () => quota.message));
      BotToastUtils.showError(quota.message);
      return;
    }

    emit(state.copyWith(isLoading: true, error: () => null));

    try {
      final data = await HttpFunctionsRepository.yakiProEnergyMapper(
        content.trim(),
      );

      if (data == null) {
        emit(
          state.copyWith(
            isLoading: false,
            error: () => t.energy_mapper_error,
          ),
        );
        await _warnIfLimitReached();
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
      refreshUsageAfterCall();
    } catch (e) {
      lg.i(e);
      emit(
        state.copyWith(isLoading: false, error: () => t.energy_mapper_error),
      );
      await _warnIfLimitReached();
    }
  }

  Future<void> _warnIfLimitReached() async {
    final limit = await checkUsageLimit(kUsageKeyEnergyMapper);
    if (limit != null) BotToastUtils.showError(limit.message);
  }

  void selectSentence(int index) {
    emit(state.copyWith(selectedIndex: () => index));
  }

  void clearSelection() {
    emit(state.copyWith(selectedIndex: () => null));
  }
}
