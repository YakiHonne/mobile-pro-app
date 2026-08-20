import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../models/points_system_models.dart';
import '../../repositories/http_functions_repository.dart';
import '../../utils/utils.dart' hide getCurrentLevel;

part 'yaki_points_state.dart';

class YakiPointsCubit extends Cubit<YakiPointsState> {
  @override
  void emit(state) {
    if (!isClosed) super.emit(state);
  }

  YakiPointsCubit() : super(const YakiPointsState());

  Future<void> load() async {
    emit(state.copyWith(status: YakiPointsStatus.loading));
    try {
      final json = await HttpFunctionsRepository.yakiProGetYakiChestStats();
      lg.i(json);
      if (json == null) {
        emit(state.copyWith(status: YakiPointsStatus.error));
        return;
      }
      final stats = UserGlobalStats.fromMap(json);
      final level = stats.currentLevel();
      final currentLevelXp = getRemainingXp(level);
      final additionalXp = stats.xp - currentLevelXp;
      final nextLevelXp = getRemainingXp(level + 1);
      final denom = nextLevelXp - currentLevelXp;
      final percentage = denom == 0 ? 0.0 : additionalXp / denom;

      emit(
        state.copyWith(
          status: YakiPointsStatus.loaded,
          userGlobalStats: stats,
          currentXp: stats.xp,
          currentLevel: level,
          additionalXp: additionalXp,
          currentLevelXp: currentLevelXp,
          nextLevelXp: nextLevelXp,
          percentage: percentage.clamp(0.0, 1.0),
          consumablePoints: stats.currentPoints,
        ),
      );
    } catch (e) {
      lg.e('YakiPointsCubit.load: $e');
      emit(state.copyWith(status: YakiPointsStatus.error));
    }
  }
}
