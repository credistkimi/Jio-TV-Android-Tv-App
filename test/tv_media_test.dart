import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jio_tv_plus_flutter/services/storage_service.dart';
import 'package:jio_tv_plus_flutter/services/stream_proxy_service.dart';
import 'package:jio_tv_plus_flutter/services/tv_media.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:video_player_platform_interface/video_player_platform_interface.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'Media3 bridge uses the correct player for prepare, tracks and release',
    () async {
      const channel = MethodChannel('tv/media');
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      final calls = <MethodCall>[];
      messenger.setMockMethodCallHandler(channel, (call) async {
        calls.add(call);
        if (call.method == 'create') return 42;
        if (call.method == 'tracks') {
          return [
            {'id': '720', 'label': '720p', 'selected': false},
          ];
        }
        return null;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
      final platform = TvMedia();
      await platform.init();
      final id = await platform.createWithOptions(
        VideoCreationOptions(
          dataSource: DataSource(
            sourceType: DataSourceType.network,
            uri: 'https://example.org/live.m3u8',
          ),
          viewType: VideoViewType.textureView,
        ),
      );
      final stream = platform.videoEventsFor(id);
      final ready = stream.first;
      await messenger.handlePlatformMessage(
        channel.name,
        channel.codec.encodeMethodCall(
          const MethodCall('ready', {
            'id': 42,
            'value': [60000, 1280, 720],
          }),
        ),
        (_) {},
      );
      expect((await ready).size?.width, 1280);
      final tracks = await TvMedia.tracks(id, 'Quality');
      await TvMedia.select(id, 'Quality', tracks.single['id']);
      await platform.dispose(id);
      expect(calls.map((c) => c.method), [
        'reset',
        'create',
        'prepare',
        'tracks',
        'select',
        'dispose',
      ]);
      expect(calls[4].arguments, {'id': 42, 'kind': 'Quality', 'track': '720'});
    },
  );

  test(
    'loopback playback keeps alternate audio and media playlists playable',
    () async {
      // Use real sockets only for the local fixture, restoring Flutter's test client afterwards.
      final overrides = HttpOverrides.current;
      HttpOverrides.global = null;
      addTearDown(() => HttpOverrides.global = overrides);
      SharedPreferences.setMockInitialValues({});
      final service = StreamProxyService(
        StorageService(await SharedPreferences.getInstance()),
      );
      await service.start();
      addTearDown(service.stop);
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(() => server.close(force: true));
      server.listen((req) {
        req.response.write(switch (req.uri.path) {
          '/index.m3u8' =>
            '#EXTM3U\n#EXT-X-MEDIA:TYPE=AUDIO,GROUP-ID="alt",URI="audio.m3u8"\n#EXT-X-STREAM-INF:BANDWIDTH=1234\nvideo.m3u8\n',
          '/piece.ts' => 'sample',
          _ => '#EXTM3U\n#EXTINF:4.0,\npiece.ts\n',
        });
        req.response.close();
      });
      final client = HttpClient();
      addTearDown(() => client.close(force: true));
      Future<String> get(String url) async {
        final response = await (await client.getUrl(Uri.parse(url))).close();
        expect(response.statusCode, 200);
        return utf8.decoder.bind(response).join();
      }

      String local(String path) => service.buildPlayableUrl(
        rawMasterUrl: 'http://127.0.0.1:${server.port}/$path',
        channelId: '1',
      );
      final master = await get(local('index.m3u8'));
      final audio = RegExp('URI="([^"]+)"').firstMatch(master)![1]!;
      for (final url in [
        audio,
        master.trim().split('\n').last,
        local('direct.m3u8'),
      ]) {
        expect(url, startsWith(service.baseUrl!));
        final playlist = await get(url);
        expect(await get(playlist.trim().split('\n').last), 'sample');
      }
    },
  );
}
