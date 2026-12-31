import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:jio_tv_plus_flutter/models/channel.dart';
import 'package:jio_tv_plus_flutter/models/program.dart';
import 'package:jio_tv_plus_flutter/screens/player_screen.dart';
import 'package:jio_tv_plus_flutter/services/api_service.dart';
import 'package:jio_tv_plus_flutter/services/channel_service.dart';
import 'package:video_player_platform_interface/video_player_platform_interface.dart';

class _Channels extends Fake implements ChannelService {
  int calls = 0;
  Completer<String>? pending;
  @override
  Channel? currentChannel;
  @override
  void nextChannel() {
    currentChannel = Channel(
      channelId: '2',
      channelNo: 2,
      channelName: 'Second',
      logoUrl: '',
      streamUrl: '',
      category: 'News',
      language: 'Hindi',
    );
  }

  @override
  void tuneChannel(Channel channel) => currentChannel = channel;
  @override
  List<Channel> get allChannels => [
    if (currentChannel != null) currentChannel!,
  ];
  @override
  Future<List<Program>> getEpgForChannel(
    String id, {
    int dayOffset = 0,
  }) async => [];
  @override
  Future<String> resolvePlaybackUrl(Channel channel, {Program? program}) async {
    calls++;
    if (channel.channelId == '1' && pending != null) return pending!.future;
    return 'https://example.test/${channel.channelId}.m3u8?attempt=$calls';
  }
}

class _Player extends VideoPlayerPlatform {
  final urls = <String?>[];
  late StreamController<VideoEvent> events;
  @override
  Future<void> init() async {}
  @override
  Future<int> create(DataSource source) async {
    urls.add(source.uri);
    events = StreamController<VideoEvent>();
    return urls.length;
  }

  @override
  Stream<VideoEvent> videoEventsFor(int playerId) => events.stream;
  @override
  Future<void> dispose(int playerId) async {
    await events.close();
  }

  @override
  Future<void> setLooping(int playerId, bool looping) async {}
  @override
  Future<void> setVolume(int playerId, double volume) async {}
  @override
  Future<void> setPlaybackSpeed(int playerId, double speed) async {}
  @override
  Future<void> play(int playerId) async {}
  @override
  Future<void> pause(int playerId) async {}
  @override
  Future<Duration> getPosition(int playerId) async => Duration.zero;
  @override
  Widget buildView(int playerId) => Text('video $playerId');

  void ready() => events.add(
    VideoEvent(
      eventType: VideoEventType.initialized,
      duration: const Duration(minutes: 10),
      size: const Size(1920, 1080),
    ),
  );
  void fail() => events.addError(
    PlatformException(
      code: 'VideoError',
      message: 'Video player had error X.o: Source error',
    ),
  );
}

void main() {
  late _Player player;
  late _Channels channels;
  Future<void> open(WidgetTester tester) async {
    final original = VideoPlayerPlatform.instance;
    player = _Player();
    channels = _Channels();
    VideoPlayerPlatform.instance = player;
    addTearDown(() => VideoPlayerPlatform.instance = original);
    await tester.binding.setSurfaceSize(const Size(1920, 1080));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        home: PlayerScreen(
          initialChannel: Channel(
            channelId: '1',
            channelName: 'Test',
            channelNo: 1,
            logoUrl: '',
            streamUrl: '',
            category: 'News',
            language: 'Hindi',
          ),
          channelService: channels,
          onBack: () {},
        ),
      ),
    );
    await tester.pump();
  }

  testWidgets(
    'runtime source error reconnects with a fresh URL and stops on exit',
    (tester) async {
      await open(tester);
      player.ready();
      await tester.pump();
      await tester.pump();
      expect(find.text('video 1'), findsOneWidget);
      player.fail();
      await tester.pump();
      expect(find.text('Retry Stream'), findsNothing);
      await tester.pump(const Duration(seconds: 1));
      player.ready();
      await tester.pump();
      await tester.pump();
      expect(find.text('video 2'), findsOneWidget);
      expect(player.urls.toSet(), hasLength(2));
      player.fail();
      await tester.pump();
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 10));
      expect(channels.calls, 2);
    },
  );

  testWidgets('startup failures count once and stop after three retries', (
    tester,
  ) async {
    await open(tester);
    for (final delay in [1, 2, 4]) {
      player.fail();
      await tester.pump();
      await tester.pump(Duration(seconds: delay));
    }
    player.fail();
    await tester.pump();
    await tester.pump(const Duration(seconds: 10));
    expect(channels.calls, 4);
    expect(find.text('Retry Stream'), findsOneWidget);
    await tester.tap(find.text('Retry Stream'));
    await tester.pump();
    expect(channels.calls, 5);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a late reconnect cannot replace the newly selected channel', (
    tester,
  ) async {
    await open(tester);
    channels.pending = Completer<String>();
    player.fail();
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(channels.calls, 2);
    await tester.sendKeyEvent(LogicalKeyboardKey.pageDown);
    await tester.pump();
    expect(player.urls.last, contains('/2.m3u8'));
    channels.pending!.complete('https://example.test/stale.m3u8');
    await tester.pump();
    expect(player.urls, hasLength(2));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a stalled startup times out and retries', (tester) async {
    await open(tester);
    await tester.pump(const Duration(seconds: 20));
    await tester.pump(const Duration(seconds: 1));
    expect(channels.calls, 2);
    await tester.pumpWidget(const SizedBox());
  });
  testWidgets('Down and Select tune a similar channel', (tester) async {
    await open(tester);
    channels.nextChannel();
    player.ready();
    await tester.pump();
    await tester.pump();
    expect(find.text('Similar Channels'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump();
    expect(find.byKey(const ValueKey('active-similar')), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.select);
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pump();
    expect(player.urls.last, contains('/2.m3u8'));
    await tester.pumpWidget(const SizedBox());
  });
  for (final status in [401, 403]) {
    test('signed-in playback surfaces HTTP $status', () async {
      final api = ApiService(
        client: MockClient((_) async => http.Response('', status)),
      );
      await expectLater(
        api.getPlaybackUrl(channelId: '1', accessToken: 'test'),
        throwsA(
          isA<PlaybackAccessDenied>().having((e) => e.status, 'status', status),
        ),
      );
    });
  }
}
