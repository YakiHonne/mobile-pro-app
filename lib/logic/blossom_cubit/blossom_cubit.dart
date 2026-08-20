import 'package:crypto/crypto.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:nostr_core_enhanced/nostr/nostr.dart';

import '../../models/blossom_media.dart';
import '../../repositories/blossom_repository.dart';
import '../../utils/bot_toast_util.dart';
import '../../utils/utils.dart';
import 'blossom_state.dart';

class BlossomCubit extends Cubit<BlossomState> {
  @override
  void emit(state) {
    if (!isClosed) super.emit(state);
  }

  BlossomCubit({
    required BlossomRepository repository,
    required this.blossomServers,
    required this.pubkey,
  }) : _repository = repository,
       super(BlossomState.initial()) {
    _emit(servers: blossomServers);
    loadMedia();
  }

  final BlossomRepository _repository;
  final List<String> blossomServers;
  final String pubkey;

  void _emit({
    List<BlossomAggregatedMedia>? allMedia,
    List<BlossomAggregatedMedia>? filteredMedia,
    List<String>? servers,
    int? selectedServerIndex,
    bool? isGridView,
    bool? isLoading,
    String? searchQuery,
  }) {
    if (!isClosed) {
      emit(
        state.copyWith(
          allMedia: allMedia,
          filteredMedia: filteredMedia,
          servers: servers,
          selectedServerIndex: selectedServerIndex,
          isGridView: isGridView,
          isLoading: isLoading,
          searchQuery: searchQuery,
        ),
      );
    }
  }

  Future<void> loadMedia({String? targetServer}) async {
    _emit(isLoading: true);
    try {
      final Map<String, BlossomAggregatedMedia> map = {};
      final serversToFetch = targetServer != null
          ? [targetServer]
          : blossomServers;

      for (final server in serversToFetch) {
        final authEvent = await _createAuthEvent('list');
        if (authEvent == null) continue;

        final items = await _repository.fetchMediaList(
          serverUrl: server,
          pubkey: pubkey,
          authEvent: authEvent,
        );

        for (final m in items) {
          if (map.containsKey(m.sha256)) {
            final existing = map[m.sha256]!;
            if (!existing.serverUrls.contains(server)) {
              map[m.sha256] = BlossomAggregatedMedia(
                media: existing.media,
                serverUrls: [...existing.serverUrls, server],
              );
            }
          } else {
            map[m.sha256] = BlossomAggregatedMedia(
              media: m,
              serverUrls: [server],
            );
          }
        }
      }

      final sorted = map.values.toList()
        ..sort((a, b) => b.media.uploaded.compareTo(a.media.uploaded));

      _emit(allMedia: sorted, isLoading: false);
      _applyFilter();
    } catch (e) {
      lg.e('BlossomCubit.loadMedia: $e');
      _emit(isLoading: false);
    }
  }

  void _applyFilter() {
    var media = state.allMedia;

    if (state.selectedServerIndex != -1) {
      final server = state.servers[state.selectedServerIndex];
      media = media.where((m) => m.serverUrls.contains(server)).toList();
    }

    final query = state.searchQuery.trim().toLowerCase();
    if (query.isNotEmpty) {
      media = media
          .where(
            (m) =>
                m.media.type.toLowerCase().contains(query) ||
                m.media.sha256.toLowerCase().contains(query),
          )
          .toList();
    }

    _emit(filteredMedia: media);
  }

  void search(String query) {
    _emit(searchQuery: query);
    _applyFilter();
  }

  void selectFilter(int index) {
    _emit(selectedServerIndex: index);
    if (index == -1) {
      loadMedia();
    } else {
      loadMedia(targetServer: state.servers[index]);
    }
  }

  void toggleViewMode() => _emit(isGridView: !state.isGridView);

  Future<void> deleteMedia(String hash) async {
    final authEvent = await _createAuthEvent('delete', hash: hash);
    if (authEvent == null) {
      BotToastUtils.showError(t.media_encryption_failed);
      return;
    }

    final targetServers = state.selectedServerIndex == -1
        ? state.allMedia.firstWhere((m) => m.media.sha256 == hash).serverUrls
        : [state.servers[state.selectedServerIndex]];

    bool anySuccess = false;
    for (final server in targetServers) {
      if (await _repository.deleteMedia(
        serverUrl: server,
        hash: hash,
        authEvent: authEvent,
      )) {
        anySuccess = true;
      }
    }

    if (anySuccess) {
      BotToastUtils.showSuccess(t.media_delete_success);
      loadMedia();
    } else {
      BotToastUtils.showError(t.media_delete_failed);
    }
  }

  Future<void> mirrorMedia(BlossomAggregatedMedia item) async {
    if (currentSigner == null) return;

    final targetServers = state.servers
        .where((s) => !item.serverUrls.contains(s))
        .toList();
    if (targetServers.isEmpty) {
      BotToastUtils.showInformation(t.media_mirror_success);
      return;
    }

    final cancel = BotToastUtils.showLoading();
    try {
      final authEvent = await _createAuthEvent(
        'upload',
        hash: item.media.sha256,
      );
      if (authEvent == null) {
        cancel();
        BotToastUtils.showError(t.media_encryption_failed);
        return;
      }

      bool anySuccess = false;
      for (final server in targetServers) {
        if (await _repository.mirrorMedia(
          serverUrl: server,
          sourceUrl: item.media.url,
          authEvent: authEvent,
        )) {
          anySuccess = true;
        }
      }

      cancel();
      if (anySuccess) {
        BotToastUtils.showSuccess(t.media_mirror_success);
        loadMedia();
      } else {
        BotToastUtils.showError(t.media_mirror_failed);
      }
    } catch (e) {
      cancel();
      BotToastUtils.showError(t.media_mirror_failed);
    }
  }

  Future<void> uploadMedia({
    required List<int> fileBytes,
    required String filePath,
    required String mimeType,
    required List<String> targetServers,
  }) async {
    if (targetServers.isEmpty) return;

    final cancel = BotToastUtils.showLoading();
    try {
      final fileName = filePath.split('/').last;
      final hash = sha256.convert(fileBytes).toString();

      bool anySuccess = false;
      for (final server in targetServers) {
        final authEvent = await _createAuthEvent('upload', hash: hash);
        if (authEvent == null) continue;

        if (await _repository.uploadMedia(
          serverUrl: server,
          fileBytes: fileBytes,
          fileName: fileName,
          mimeType: mimeType,
          authEvent: authEvent,
        )) {
          anySuccess = true;
        }
      }

      cancel();
      if (anySuccess) {
        BotToastUtils.showSuccess(t.media_upload_success);
        loadMedia();
      } else {
        BotToastUtils.showError(t.media_upload_failed);
      }
    } catch (e) {
      cancel();
      lg.e('BlossomCubit.uploadMedia: $e');
      BotToastUtils.showError(t.media_upload_failed);
    }
  }

  Future<Event?> _createAuthEvent(String type, {String? hash}) =>
      blossomAuthEvent(type, hash: hash);
}
