import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:video_player_platform_interface/video_player_platform_interface.dart';

/// Android TV uses a Media3 surface so track changes keep the same live buffer.
class TvMedia extends VideoPlayerPlatform {
  static const _channel = MethodChannel('tv/media');
  final _events = <int, StreamController<VideoEvent>>{};
  final _captions = <int, ValueNotifier<String>>{};
  static void register() {
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      VideoPlayerPlatform.instance = TvMedia();
    }
  }

  @override
  Future<void> init() async {
    _channel.setMethodCallHandler((call) async {
      final id = call.arguments['id'] as int;
      final value = call.arguments['value'];
      final stream = _events[id];
      if (stream == null) return;
      switch (call.method) {
        case 'ready':
          stream.add(
            VideoEvent(
              eventType: VideoEventType.initialized,
              duration: Duration(milliseconds: value[0]),
              size: Size(value[1].toDouble(), value[2].toDouble()),
            ),
          );
        case 'buffering':
          stream.add(VideoEvent(eventType: VideoEventType.bufferingStart));
        case 'buffered':
          stream.add(VideoEvent(eventType: VideoEventType.bufferingEnd));
        case 'ended':
          stream.add(VideoEvent(eventType: VideoEventType.completed));
        case 'caption':
          _captions[id]?.value = value;
        case 'error':
          stream.addError(
            PlatformException(code: 'VideoError', message: value),
          );
      }
    });
    await _channel.invokeMethod<void>('reset');
  }

  @override
  Future<int> createWithOptions(VideoCreationOptions options) async {
    final src = options.dataSource;
    final id = (await _channel.invokeMethod<int>('create', {
      'url': src.uri,
      'headers': src.httpHeaders,
    }))!;
    _events[id] = StreamController<VideoEvent>();
    _captions[id] = ValueNotifier('');
    return id;
  }

  Future<void> _send(int id, String op, [num? value]) =>
      _channel.invokeMethod<void>(op, {'id': id, 'value': value});
  @override
  Stream<VideoEvent> videoEventsFor(int playerId) {
    final stream = _events[playerId]!;
    _send(playerId, 'prepare').catchError((Object e) {
      if (!stream.isClosed) stream.addError(e);
    });
    return stream.stream;
  }

  @override
  Future<void> dispose(int playerId) async {
    _captions.remove(playerId)?.dispose();
    unawaited(_events.remove(playerId)?.close());
    await _send(playerId, 'dispose');
  }

  @override
  Future<void> setVolume(int playerId, double volume) =>
      _send(playerId, 'volume', volume);
  @override
  Future<void> setLooping(int playerId, bool looping) =>
      _send(playerId, 'repeat', looping ? 1 : 0);
  @override
  Future<void> play(int playerId) => _send(playerId, 'play');
  @override
  Future<void> pause(int playerId) => _send(playerId, 'pause');
  @override
  Future<void> seekTo(int playerId, Duration position) =>
      _send(playerId, 'seek', position.inMilliseconds);
  @override
  Future<void> setPlaybackSpeed(int playerId, double speed) =>
      _send(playerId, 'speed', speed);
  @override
  Future<Duration> getPosition(int playerId) async => Duration(
    milliseconds:
        await _channel.invokeMethod<int>('position', {'id': playerId}) ?? 0,
  );
  @override
  Widget buildViewWithOptions(VideoViewOptions options) {
    final id = options.playerId;
    final captions = _captions[id];
    return Stack(
      fit: StackFit.expand,
      children: [
        Texture(textureId: id),
        if (captions != null)
          Align(
            alignment: const Alignment(0, .82),
            child: ValueListenableBuilder<String>(
              valueListenable: captions,
              builder: (ctx, text, _) => Text(
                text,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: const Color(0xffffffff),
                  backgroundColor: const Color(0xbb000000),
                  fontSize: MediaQuery.sizeOf(ctx).height * .048,
                ),
              ),
            ),
          ),
      ],
    );
  }

  static Future<List<Map>> tracks(int id, String kind) async =>
      (await _channel.invokeListMethod<Map>('tracks', {
        'id': id,
        'kind': kind,
      })) ??
      [];
  static Future<void> select(int id, String kind, String track) => _channel
      .invokeMethod<void>('select', {'id': id, 'kind': kind, 'track': track});
}
