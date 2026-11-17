import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';

import 'enums.dart';
import 'models.dart';
import 'player_platform_interface.dart';

abstract class PlayerBaseController {
  const PlayerBaseController();

  abstract final ValueNotifier<Duration> position;
  abstract final ValueNotifier<Duration> bufferedPosition;
  abstract final ValueNotifier<Duration> duration;
  abstract final ValueNotifier<dynamic> error;
  abstract final ValueNotifier<String?> fatalError;

  abstract final ValueNotifier<PlaybackState> playbackState;
  abstract final ValueNotifier<bool> isPlaying;

  @mustCallSuper
  void dispose() {
    position.dispose();
    bufferedPosition.dispose();
    duration.dispose();
    playbackState.dispose();
    isPlaying.dispose();
    error.dispose();
    fatalError.dispose();
  }

  Future<String?> getVideoThumbnail(int position);
}

class PlayerController extends PlayerBaseController {
  PlayerController({this.onGetPlayBackInfo, this.onPlaybackStatusUpdate}) {
    index.addListener(() {
      title.value = currentItem?.title;
      subTitle.value = currentItem?.description ?? '';
      isFirst.value = index.value == 0;
      isLast.value = index.value == playlist.value.length - 1;
    });
    PlayerPlatform.instance.setMethodCallHandler((call) async {
      switch (call.method) {
        case 'position':
          position.value = Duration(milliseconds: (call.arguments as num).toInt());
        case 'duration':
          duration.value = Duration(milliseconds: (call.arguments as num).toInt());
        case 'networkSpeed':
          networkSpeed.value = call.arguments;
        case 'playbackState':
          playbackState.value = PlaybackState.fromInt(call.arguments);
          if (playbackState.value != PlaybackState.idle) {
            fatalError.value = null;
            error.value = null;
          }
          if (playbackState.value == PlaybackState.ended && index.value != null) {
            await next(index.value! + 1);
          }
        case 'isPlaying':
          isPlaying.value = call.arguments;
          if (isPlaying.value) {
            _subscription?.resume();
          } else {
            _subscription?.pause();
          }
        case 'bufferingUpdate':
          bufferedPosition.value = Duration(milliseconds: (call.arguments as num).toInt());
        case 'tracksChanged':
          final List<MediaTrack> tracks = (call.arguments as List<dynamic>).map(MediaTrack.fromJson).toList();
          trackGroup.value = MediaTrackGroup.fromTracks(tracks);
        case 'error':
          error.value = call.arguments;
        case 'fatalError':
          fatalError.value = call.arguments;
        case 'beforeMediaChange':
          if (duration.value > Duration.zero) {
            final data = MediaChange.fromJson(call.arguments);
            beforeMediaChanged.value = (data, duration.value);
          }
        case 'mediaChanged':
          final mediaChange = MediaChange.fromJson(call.arguments);
          position.value = mediaChange.position;
          error.value = null;
        case 'mediaIndexChanged':
          index.value = call.arguments;
        case 'volumeChanged':
          volume.value = call.arguments;
        case 'willSkip':
          willSkip.value = UniqueKey();
      }
    });

    if (onPlaybackStatusUpdate != null) {
      _subscription = _timer.listen((_) {
        if (isPlaying.value) {
          onPlaybackStatusUpdate!(
            _playlistItem.value!.others,
            PlaybackStatusEvent.progress,
            position.value,
            duration.value,
          );
        }
      });
    }
  }

  final ValueNotifier<List<PlaylistItem>> playlist = ValueNotifier([]);
  final ValueNotifier<int?> index = ValueNotifier(null);
  final ValueNotifier<bool> isFirst = ValueNotifier(true);
  final ValueNotifier<bool> isLast = ValueNotifier(true);
  final ValueNotifier<String?> title = ValueNotifier(null);
  final ValueNotifier<String> subTitle = ValueNotifier('');
  @override
  final ValueNotifier<dynamic> error = ValueNotifier(null);
  @override
  final ValueNotifier<String?> fatalError = ValueNotifier(null);
  final ValueNotifier<double> playbackSpeed = ValueNotifier(1);
  final ValueNotifier<AspectRatioType> aspectRatio = ValueNotifier(AspectRatioType.auto);
  final ValueNotifier<ResizeMode> resizeMode = ValueNotifier(ResizeMode.fit);
  final ValueNotifier<double> volume = ValueNotifier(1);
  @override
  final ValueNotifier<Duration> position = ValueNotifier(Duration.zero);
  @override
  final ValueNotifier<Duration> duration = ValueNotifier(Duration.zero);
  final ValueNotifier<int> networkSpeed = ValueNotifier(0);
  @override
  final ValueNotifier<Duration> bufferedPosition = ValueNotifier(Duration.zero);
  @override
  final ValueNotifier<PlaybackState> playbackState = ValueNotifier(PlaybackState.idle);
  @override
  final ValueNotifier<bool> isPlaying = ValueNotifier(false);
  final ValueNotifier<MediaTrackGroup> trackGroup = ValueNotifier(MediaTrackGroup.empty());
  final ValueNotifier<dynamic> willSkip = ValueNotifier(null);
  final ValueNotifier<bool> pipMode = ValueNotifier(false);
  final ValueNotifier<bool> isCasting = ValueNotifier(false);
  final ValueNotifier<int?> onMediaIndexChanged = ValueNotifier(null);
  final ValueNotifier<(MediaChange, Duration)?> beforeMediaChanged = ValueNotifier(null);
  final Future<PlayerFileInfo> Function(PlaylistItem)? onGetPlayBackInfo;
  final Future<void> Function(dynamic, PlaybackStatusEvent, Duration, Duration)? onPlaybackStatusUpdate;
  final ValueNotifier<PlayerFileInfo?> _playlistItem = ValueNotifier(null);
  final Stream<int?> _timer = Stream.periodic(const Duration(seconds: 10));
  StreamSubscription<dynamic>? _subscription;

  PlaylistItem? get currentItem => index.value == null ? null : playlist.value.elementAtOrNull(index.value!);

  @override
  void dispose() {
    super.dispose();
    if (onPlaybackStatusUpdate != null && _playlistItem.value != null) {
      onPlaybackStatusUpdate!(_playlistItem.value!.others, PlaybackStatusEvent.stop, position.value, duration.value);
    }
    PlayerPlatform.instance.setMethodCallHandler(null);
    index.dispose();
    isFirst.dispose();
    isLast.dispose();
    title.dispose();
    subTitle.dispose();
    playbackSpeed.dispose();
    aspectRatio.dispose();
    resizeMode.dispose();
    trackGroup.dispose();
    _playlistItem.dispose();
    _subscription?.cancel();
    beforeMediaChanged.dispose();
    pipMode.dispose();
  }

  Future<void> play() {
    return PlayerPlatform.instance.play();
  }

  Future<void> pause() {
    return PlayerPlatform.instance.pause();
  }

  Future<void> next(int index) async {
    if (index < 0 || index >= playlist.value.length) {
      return;
    }
    if (index != this.index.value) {
      this.index.value = index;
      if (error.value != null) {
        error.value = null;
      }
      if (fatalError.value != null) {
        fatalError.value = null;
      }
      // await setSource(null);
      if (onPlaybackStatusUpdate != null && _playlistItem.value != null) {
        await onPlaybackStatusUpdate!(
          _playlistItem.value!.others,
          PlaybackStatusEvent.stop,
          position.value,
          duration.value,
        );
      }
      try {
        if (onGetPlayBackInfo == null) {
          _playlistItem.value = PlayerFileInfo(url: currentItem!.url!);
          await setSource(_playlistItem.value);
        } else {
          _playlistItem.value = await onGetPlayBackInfo!(currentItem!);
          await setSource(_playlistItem.value);
        }
        if (onPlaybackStatusUpdate != null) {
          await onPlaybackStatusUpdate!(
            _playlistItem.value!.others,
            PlaybackStatusEvent.start,
            currentItem!.start,
            duration.value,
          );
        }
      } on PlatformException catch (e) {
        playbackState.value = PlaybackState.idle;
        fatalError.value = 'Code: ${e.code}, Message: ${e.message}';
      } catch (e) {
        playbackState.value = PlaybackState.idle;
        fatalError.value = e.toString();
      }
    }
  }

  Future<void> seekTo(Duration position) async {
    if (position != this.position.value) {
      await PlayerPlatform.instance.seekTo(position);
    }
  }

  Future<void> setPlaybackSpeed(double speed) {
    playbackSpeed.value = speed;
    return PlayerPlatform.instance.setPlaybackSpeed(speed);
  }

  Future<void> setTrack(String type, String? id) {
    if (id == 'null') {
      id = null;
    }
    return PlayerPlatform.instance.setTrack(type, id);
  }

  void setSkipPosition(String type, Duration duration) {
    switch (type) {
      case 'intro':
        playlist.value = playlist.value.map((item) => item.copyWith(start: duration)).toList();
      case 'ending':
        playlist.value = playlist.value.map((item) => item.copyWith(end: duration)).toList();
    }
  }

  @override
  Future<String?> getVideoThumbnail(int position) {
    return PlayerPlatform.instance.getVideoThumbnail(position);
  }

  Future<void> setTransform(List<double> matrix) {
    return PlayerPlatform.instance.setTransform(matrix);
  }

  Future<void> setAspectRatio(double? aspectRatio) {
    return PlayerPlatform.instance.setAspectRatio(aspectRatio);
  }

  Future<void> setResizeMode(int mode) {
    return PlayerPlatform.instance.setResizeMode(mode);
  }

  Future<void> updateSource(PlaylistItem source, int index) {
    playlist.value[index] = source;
    return PlayerPlatform.instance.updateSource({
      'title': source.title,
      'description': source.description,
      'poster': source.poster,
      'start': source.start.inMilliseconds,
      'end': source.end.inMilliseconds,
      'url': source.url.toString(),
      'mimeType': parseMimeType(source.url!),
      'subtitle': null,
    }, index);
  }

  Future<void> setSource(PlayerFileInfo? playItem) async {
    String? poster;
    if (currentItem?.poster != null) {
      final FileInfo? fileInfo = await DefaultCacheManager().getFileFromCache(currentItem!.poster!);
      poster = fileInfo?.file.path;
    }
    return PlayerPlatform.instance.setSource(
      playItem != null
          ? {
              'title': currentItem?.title,
              'description': currentItem?.description,
              'poster': poster,
              'start': currentItem?.start.inMilliseconds,
              'end': currentItem?.end.inMilliseconds,
              'url': playItem.url.toString(),
              'mimeType': parseMimeType(playItem.url),
              'subtitle': playItem.subtitles?.map((e) => e.toJson()).toList(),
            }
          : null,
    );
  }

  void setPlaylist(List<PlaylistItem> playlist) {
    if (playlist.length == this.playlist.value.length &&
        List.generate(playlist.length, (i) => i).every((index) => playlist[index] == this.playlist.value[index])) {
      return;
    }
    index.value = null;
    this.playlist.value = playlist;
  }

  Future<void> setSubtitleStyle(List<int> style) {
    return PlayerPlatform.instance.setSubtitleStyle(style);
  }

  static Future<void> setPlayerConfiguration(Map<String, dynamic> configuration) {
    return PlayerPlatform.instance.setPlayerConfiguration(configuration);
  }
}
