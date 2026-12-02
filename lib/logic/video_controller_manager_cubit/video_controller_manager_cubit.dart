import 'dart:async';
import 'dart:io';

import 'package:chewie/chewie.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:video_player/video_player.dart';
import 'package:yaki_pro/views/widgets/app_video_player/custom_video_controls.dart';
import 'package:yaki_pro/views/widgets/app_video_player/fullscreen_video_player.dart';

import '../../common/media_handler/media_handler.dart';
import '../../utils/utils.dart';
import '../../views/widgets/link_previewer.dart';

part 'video_controller_manager_state.dart';

class VideoControllerManagerCubit extends Cubit<VideoControllerManagerState> {
  VideoControllerManagerCubit() : super(const VideoControllerManagerState());

  // ── Registry — plain mutable fields, never copied into state ──────────────
  final _videoControllers = <String, VideoPlayerController>{};
  final _chewieControllers = <String, ChewieController>{};

  // url → set of ownerIds currently using it (O(1) ref-count, replaces containsValue scan)
  final _urlOwners = <String, Set<String>>{};

  // Per-URL broadcast streams — only that URL's StreamBuilder is woken up
  final _urlStreams = <String, StreamController<void>>{};

  final _inProcessUrls = <String>{};
  final _toBeAdded = <String>{};

  // requested url → url whose controller actually serves it (fallback case)
  final _fallbackOf = <String, String>{};

  // urls whose initialisation failed, so listeners can stop showing a spinner
  final _failedUrls = <String>{};

  // ── Public getters ────────────────────────────────────────────────────────
  String _resolve(String url) => _fallbackOf[url] ?? url;

  VideoPlayerController? getVideoController(String url) =>
      _videoControllers[_resolve(url)];

  ChewieController? getChewieController(String url) =>
      _chewieControllers[_resolve(url)];

  bool hasFailed(String url) => _failedUrls.contains(url);

  /// Returns a stream that emits whenever [url]'s controller changes.
  /// Each widget subscribes only to its own URL — no cross-video rebuilds.
  Stream<void> watchUrl(String url) {
    return (_urlStreams[url] ??= StreamController<void>.broadcast(
      sync: true,
    )).stream;
  }

  void _notifyUrl(String url) {
    _urlStreams[url]?.add(null);
    final used = _fallbackOf[url];
    if (used != null) _urlStreams[used]?.add(null);
  }

  bool _hasOwners(String url) => _urlOwners[url]?.isNotEmpty ?? false;

  /// A controller key stays alive while an owner holds it directly or through
  /// a fallback that resolved to it.
  bool _isInUse(String key) =>
      _hasOwners(key) ||
      _fallbackOf.entries.any((e) => e.value == key && _hasOwners(e.key));

  void _markFailed(String url) {
    _failedUrls.add(url);
    _inProcessUrls.remove(url);
    _notifyUrl(url);
  }

  // ── Acquire ───────────────────────────────────────────────────────────────
  Future<void> acquireVideo(
    String url,
    String id, {
    bool autoPlay = false,
    bool isNetwork = true,
    bool looping = false,
    bool showControls = true,
    bool enableSound = true,
    double? aspectRatio,
    bool? removeControls,
    List<String>? fallbackUrls,
    Function(String)? onFallbackUrlCalled,
    Function(String)? onDownloadVideo,
  }) async {
    // Register owner
    _urlOwners.putIfAbsent(url, () => {}).add(id);

    // Already loaded or loading — notify widget so it can render the controller
    if (getVideoController(url) != null || _inProcessUrls.contains(url)) {
      _notifyUrl(url);
      return;
    }

    // Fast-scroll guard — wait to confirm the user is still on this item
    _toBeAdded.add(id);
    await Future.delayed(const Duration(milliseconds: 500));
    if (!_toBeAdded.contains(id)) {
      return;
    }

    // Double-check after delay
    if (getVideoController(url) != null || _inProcessUrls.contains(url)) {
      _notifyUrl(url);
      return;
    }

    try {
      VideoPlayerController? videoController;
      String usedUrl = url;
      _inProcessUrls.add(url);
      _failedUrls.remove(url);

      // Other widgets may have joined this URL while it initialised, so the
      // result is only discarded once nobody is left to render it.
      Future<bool> abandoned(VideoPlayerController? controller) async {
        if (_hasOwners(url)) return false;
        await controller?.dispose();
        _inProcessUrls.remove(url);
        return true;
      }

      if (isNetwork) {
        videoController = await _initNetworkVideo(
          url,
          enableSound: enableSound,
        );

        if (await abandoned(videoController)) return;

        if (videoController == null && fallbackUrls != null) {
          for (final fallbackUrl in fallbackUrls) {
            videoController = await _initNetworkVideo(
              fallbackUrl,
              enableSound: enableSound,
            );

            if (await abandoned(videoController)) return;

            if (videoController != null) {
              usedUrl = fallbackUrl;
              onFallbackUrlCalled?.call(fallbackUrl);
              break;
            }
          }
        }
      } else {
        final file = File(url);
        videoController = enableSound
            ? VideoPlayerController.file(file)
            : VideoPlayerController.file(
                file,
                videoPlayerOptions: VideoPlayerOptions(mixWithOthers: true),
              );
        await videoController.initialize();

        if (await abandoned(videoController)) return;
      }

      _inProcessUrls.remove(url);

      if (videoController == null) {
        _markFailed(url);
        return;
      }

      if (!enableSound) {
        videoController.setVolume(0);
      }

      final chewieController = ChewieController(
        videoPlayerController: videoController,
        autoPlay: autoPlay,
        allowPlaybackSpeedChanging: false,
        showControlsOnInitialize: false,
        showControls: showControls,
        looping: looping,
        aspectRatio: aspectRatio,
        routePageBuilder:
            (context, animation, secondaryAnimation, controllerProvider) =>
                FullScreenVideoPlayer(
                  url: usedUrl,
                  provider: controllerProvider,
                ),
        deviceOrientationsOnEnterFullScreen: Platform.isAndroid
            ? [DeviceOrientation.portraitUp]
            : null,
        customControls: removeControls != null
            ? TapPlayPauseControls(controller: videoController)
            : CustomCupertinoControls(
                backgroundColor: kBlack,
                iconColor: kWhite,
                onDownload: () => onDownloadVideo?.call(usedUrl),
              ),
      );

      _videoControllers[usedUrl] = videoController;
      _chewieControllers[usedUrl] = chewieController;

      // Owners stay registered under the requested URL; the alias lets every
      // one of them (not just the widget that triggered the fallback) resolve
      // and later release the fallback's controller.
      if (usedUrl != url) {
        _fallbackOf[url] = usedUrl;
      }

      _notifyUrl(url);
    } catch (e) {
      lg.i(e);
      _markFailed(url);
    }
  }

  // ── Release ───────────────────────────────────────────────────────────────
  void releaseVideo({required String url, required String id}) {
    _toBeAdded.remove(id);

    final owners = _urlOwners[url];
    if (owners == null) {
      return;
    }

    owners.remove(id);

    // Other widgets still reference this URL — keep controller alive
    if (owners.isNotEmpty) {
      return;
    }

    _urlOwners.remove(url);
    _failedUrls.remove(url);
    final used = _fallbackOf.remove(url);

    for (final key in {url, ?used}) {
      if (_isInUse(key)) continue;
      _chewieControllers.remove(key)?.dispose();
      _videoControllers.remove(key)?.dispose();

      // Notify before closing so the widget can show the loading placeholder
      _urlStreams[key]?.add(null);

      // Close and remove the per-URL stream — no more listeners needed
      _urlStreams.remove(key)?.close();
    }
  }

  // ── Playback helpers ──────────────────────────────────────────────────────
  void pauseVideo(String url) => getVideoController(url)?.pause();

  Future<void> downloadVideo(String url, Function(double) onProgress) async {
    await MediaHandler.saveNetworkVideo(
      url,
      onProgress: onProgress,
      showSuccessMessage: false,
    );
  }

  // ── Internal ──────────────────────────────────────────────────────────────
  Future<VideoPlayerController?> _initNetworkVideo(
    String url, {
    bool enableSound = true,
  }) async {
    try {
      bool hasBeenDisposed = false;

      final normalizedUrl = normalizeMediaUrl(url);
      final videoController = enableSound
          ? VideoPlayerController.networkUrl(Uri.parse(normalizedUrl))
          : VideoPlayerController.networkUrl(
              Uri.parse(normalizedUrl),
              videoPlayerOptions: VideoPlayerOptions(mixWithOthers: true),
            );

      await videoController.initialize().timeout(
        const Duration(seconds: 5),
        onTimeout: () {
          videoController.dispose();
          hasBeenDisposed = true;
        },
      );

      return hasBeenDisposed ? null : videoController;
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> close() {
    for (final c in _chewieControllers.values) {
      c.dispose();
    }
    for (final c in _videoControllers.values) {
      c.dispose();
    }
    for (final sc in _urlStreams.values) {
      sc.close();
    }
    return super.close();
  }
}
