import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jio_tv_plus_flutter/models/channel.dart';
import 'package:jio_tv_plus_flutter/models/program.dart';
import 'package:jio_tv_plus_flutter/screens/player_screen.dart';
import 'package:jio_tv_plus_flutter/services/api_service.dart';
import 'package:jio_tv_plus_flutter/services/channel_service.dart';
import 'package:jio_tv_plus_flutter/services/storage_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final mockChannel = Channel(
    channelId: '1006',
    channelName: 'ABP News India',
    channelNo: 1006,
    category: 'News',
    language: 'Hindi',
    isHd: true,
    streamUrl:
        'https://jiotvcod.cdn.jio.com/bpk-tv/ABP_News_MOB/Live/index.m3u8',
    logoUrl:
        'https://jiotv.catchup.cdn.jio.com/dare_images/images/ABP_News.png',
  );

  final mockSimilar = Channel(
    channelId: '1014',
    channelName: 'DD News',
    channelNo: 1014,
    category: 'News',
    language: 'Hindi',
    streamUrl:
        'https://jiotvcod.cdn.jio.com/bpk-tv/DD_News_MOB/Live/index.m3u8',
    logoUrl: 'https://jiotv.catchup.cdn.jio.com/dare_images/images/DD_News.png',
  );

  final mockProgram = Program(
    programId: 'p1',
    channelId: '1006',
    title: 'ABP News India Live Broadcast',
    synopsis: 'Live daily prime news and political debate analysis',
    startTime: DateTime.now().subtract(const Duration(minutes: 15)),
    endTime: DateTime.now().add(const Duration(minutes: 15)),
  );

  testWidgets(
    'PlayerScreen renders full TV playback layout matching reference design',
    (tester) async {
      tester.view.physicalSize = const Size(1920, 1080);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final storage = StorageService(prefs);
      final api = ApiService();
      final channelService = ChannelService(api, storage);
      channelService.setChannelsForTesting([mockChannel, mockSimilar]);

      await tester.pumpWidget(
        MaterialApp(
          home: PlayerScreen(
            initialChannel: mockChannel,
            targetProgram: mockProgram,
            channelService: channelService,
            onBack: () {},
          ),
        ),
      );
      await tester.pump();

      for (final label in [
        'Back',
        'Channel Info',
        'Quality',
        'Audio',
        'Subtitles',
        'Guide',
        'Next',
        'Similar Channels',
      ]) {
        expect(find.text(label), findsOneWidget);
      }
      expect(find.textContaining('ABP News India'), findsWidgets);
      expect(find.textContaining('LIVE'), findsWidgets);
      await tester.pumpWidget(const SizedBox());
    },
  );
  testWidgets(
    'PlayerScreen D-Pad control and similar-channel navigation allows accessing all controls without traps',
    (tester) async {
      tester.view.physicalSize = const Size(1920, 1080);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final storage = StorageService(prefs);
      final api = ApiService();
      final channelService = ChannelService(api, storage);
      channelService.setChannelsForTesting([mockChannel, mockSimilar]);

      await tester.pumpWidget(
        MaterialApp(
          home: PlayerScreen(
            initialChannel: mockChannel,
            targetProgram: mockProgram,
            channelService: channelService,
            onBack: () {},
          ),
        ),
      );
      await tester.pump();
      Finder active(String name) => find.descendant(
        of: find.byKey(const ValueKey('active-control')),
        matching: find.text(name),
      );
      expect(active('Pause'), findsOneWidget);
      for (final label in [
        'Next',
        'Mute',
        'Guide',
        'Quality',
        'Audio',
        'Subtitles',
        'Channel Info',
        'Fill',
        'Back',
      ]) {
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
        await tester.pump();
        expect(active(label), findsOneWidget);
      }
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();
      expect(find.byKey(const ValueKey('active-similar')), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
      await tester.pump();
      expect(active('Back'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    },
  );
}
