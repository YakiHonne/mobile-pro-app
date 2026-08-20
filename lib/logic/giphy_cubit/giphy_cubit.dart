import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:giphy_api_client/giphy_api_client.dart';

import '../../utils/utils.dart';

part 'giphy_state.dart';

class GiphyCubit extends Cubit<GiphyState> {
  GiphyCubit()
    : super(
        const GiphyState(
          gifs: [],
          stickers: [],
          gifsUpdatingState: UpdatingState.progress,
          stickersUpdatingState: UpdatingState.progress,
        ),
      ) {
    _initView();
  }

  static const int _limit = 20;
  final _client = GiphyClient(apiKey: giphyApiKey);
  Timer? _timer;

  Future<void> _initView() async {
    try {
      final res = await Future.wait([
        _client.trending(limit: _limit, type: GiphyType.gifs.name),
        _client.trending(limit: _limit, type: GiphyType.stickers.name),
      ]);
      if (!isClosed) {
        emit(
          state.copyWith(
            gifs: res[0].data,
            stickers: res[1].data,
            gifsUpdatingState: UpdatingState.success,
            stickersUpdatingState: UpdatingState.success,
          ),
        );
      }
    } catch (_) {
      if (!isClosed) {
        emit(
          state.copyWith(
            gifsUpdatingState: UpdatingState.failure,
            stickersUpdatingState: UpdatingState.failure,
          ),
        );
      }
    }
  }

  void startSearch({required GiphyType giphyType, required String text}) {
    _timer?.cancel();
    _timer = Timer(
      const Duration(milliseconds: 600),
      () => _search(giphyType: giphyType, text: text),
    );
  }

  Future<void> _search({
    required GiphyType giphyType,
    required String text,
  }) async {
    try {
      if (!isClosed) {
        emit(
          state.copyWith(
            gifsUpdatingState: giphyType == GiphyType.gifs
                ? UpdatingState.progress
                : null,
            stickersUpdatingState: giphyType == GiphyType.stickers
                ? UpdatingState.progress
                : null,
            gifs: giphyType == GiphyType.gifs ? [] : null,
            stickers: giphyType == GiphyType.stickers ? [] : null,
          ),
        );
      }

      final res = text.trim().isEmpty
          ? await _client.trending(limit: _limit, type: giphyType.name)
          : await _client.search(text, limit: _limit, type: giphyType.name);

      if (!isClosed) {
        emit(
          state.copyWith(
            gifs: giphyType == GiphyType.gifs ? res.data : null,
            stickers: giphyType == GiphyType.stickers ? res.data : null,
            gifsUpdatingState: giphyType == GiphyType.gifs
                ? UpdatingState.success
                : null,
            stickersUpdatingState: giphyType == GiphyType.stickers
                ? UpdatingState.success
                : null,
          ),
        );
      }
    } catch (_) {
      if (!isClosed) {
        emit(
          state.copyWith(
            gifsUpdatingState: giphyType == GiphyType.gifs
                ? UpdatingState.failure
                : null,
            stickersUpdatingState: giphyType == GiphyType.stickers
                ? UpdatingState.failure
                : null,
          ),
        );
      }
    }
  }

  Future<void> loadMore(GiphyType giphyType) async {
    try {
      if (giphyType == GiphyType.gifs) {
        if (state.isLoadingMoreGifs || state.gifsNoMoreData) return;
        emit(state.copyWith(isLoadingMoreGifs: true));
        final res = await _client.trending(
          limit: _limit,
          offset: state.gifsOffset + _limit,
          type: GiphyType.gifs.name,
        );
        final data = res.data ?? [];
        if (!isClosed) {
          emit(
            data.isEmpty
                ? state.copyWith(isLoadingMoreGifs: false, gifsNoMoreData: true)
                : state.copyWith(
                    gifs: [...state.gifs, ...data],
                    gifsOffset: state.gifsOffset + _limit,
                    isLoadingMoreGifs: false,
                  ),
          );
        }
      } else {
        if (state.isLoadingMoreStickers || state.stickersNoMoreData) return;
        emit(state.copyWith(isLoadingMoreStickers: true));
        final res = await _client.trending(
          limit: _limit,
          offset: state.stickersOffset + _limit,
          type: GiphyType.stickers.name,
        );
        final data = res.data ?? [];
        if (!isClosed) {
          emit(
            data.isEmpty
                ? state.copyWith(
                    isLoadingMoreStickers: false,
                    stickersNoMoreData: true,
                  )
                : state.copyWith(
                    stickers: [...state.stickers, ...data],
                    stickersOffset: state.stickersOffset + _limit,
                    isLoadingMoreStickers: false,
                  ),
          );
        }
      }
    } catch (_) {
      if (!isClosed) {
        emit(
          state.copyWith(
            isLoadingMoreGifs: false,
            isLoadingMoreStickers: false,
          ),
        );
      }
    }
  }

  @override
  Future<void> close() {
    _timer?.cancel();
    return super.close();
  }
}
