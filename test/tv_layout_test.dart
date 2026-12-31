import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:jio_tv_plus_flutter/screens/auth_screen.dart';
import 'package:jio_tv_plus_flutter/screens/epg_screen.dart';
import 'package:jio_tv_plus_flutter/screens/home_screen.dart';
import 'package:jio_tv_plus_flutter/services/storage_service.dart';
import 'package:jio_tv_plus_flutter/services/api_service.dart';
import 'package:jio_tv_plus_flutter/services/channel_service.dart';
import 'package:jio_tv_plus_flutter/models/channel.dart';
import 'package:jio_tv_plus_flutter/models/program.dart';

class _Api extends ApiService {
  @override
  Future<Map<String, dynamic>> sendMobileOtp(String mobileNumber) async => {
    'success': true,
  };
  @override
  Future<List<Program>> fetchChannelEpg({
    required String channelId,
    int dayOffset = 0,
    String? token,
  }) async {
    final now = DateTime.now();
    return [
      Program(
        programId: 'p$channelId',
        channelId: channelId,
        title: 'A programme with an unusually long name on channel $channelId',
        synopsis: 'Long description. ' * 20,
        startTime: now.subtract(const Duration(minutes: 12)),
        endTime: now.add(const Duration(minutes: 30)),
      ),
    ];
  }
}

Future<StorageService> storage() async {
  SharedPreferences.setMockInitialValues({});
  final result = StorageService(await SharedPreferences.getInstance());
  await result.setAutoplayPreview(false);
  return result;
}

Future<void> press(WidgetTester t, LogicalKeyboardKey key) async {
  await t.sendKeyEvent(key);
  await t.pumpAndSettle();
}

void main() {
  testWidgets('OTP begins on 1 and accepts the first remote press', (t) async {
    final store = await storage();
    await t.pumpWidget(
      MaterialApp(
        home: AuthScreen(
          apiService: _Api(),
          storageService: store,
          onLoginSuccess: () {},
        ),
      ),
    );
    await t.pumpAndSettle();
    for (int i = 0; i < 10; i++) {
      await t.sendKeyEvent(LogicalKeyboardKey.digit9);
    }
    await t.pumpAndSettle();
    await press(t, LogicalKeyboardKey.enter);
    expect(find.textContaining('Enter OTP'), findsOneWidget);
    expect(FocusManager.instance.primaryFocus?.debugLabel, 'FirstNumpadKey');
    await press(t, LogicalKeyboardKey.arrowRight);
    await press(t, LogicalKeyboardKey.arrowLeft);
    expect(FocusManager.instance.primaryFocus?.debugLabel, 'FirstNumpadKey');
    await press(t, LogicalKeyboardKey.select);
    expect(find.text('1'), findsNWidgets(2));
    await t.pumpWidget(const SizedBox());
  });
  for (final size in [
    const Size(960, 540),
    const Size(1280, 720),
    const Size(1920, 1080),
  ]) {
    testWidgets('Compact billboard and seven guide rows at $size', (t) async {
      await t.binding.setSurfaceSize(size);
      addTearDown(() => t.binding.setSurfaceSize(null));
      final store = await storage();
      final api = _Api();
      final service = ChannelService(api, store);
      final channels = List.generate(
        12,
        (i) => Channel(
          channelId: '$i',
          channelNo: 100 + i,
          channelName: 'Channel $i',
          logoUrl: '',
          streamUrl: '',
          category: i.isEven ? 'News' : 'Sports',
          language: i.isEven ? 'Hindi' : 'English',
        ),
      );
      channels.first.currentProgram = (await api.fetchChannelEpg(
        channelId: '0',
      )).first;
      service.setChannelsForTesting(channels);
      await t.pumpWidget(
        MaterialApp(
          home: HomeScreen(
            channelService: service,
            storageService: store,
            onOpenPlayer: (_) {},
            onNavigate: (_) {},
          ),
        ),
      );
      await t.pumpAndSettle();
      final title = find.byKey(const ValueKey('billboard-title'));
      expect(t.getSize(title).width, lessThan(size.width * .45));
      expect(t.getSize(title).height, lessThan(size.height * .12));
      String? tuned;
      await t.pumpWidget(
        MaterialApp(
          home: EpgScreen(
            channelService: service,
            onBack: () {},
            onPlayProgram: (ch, p) => tuned = ch.channelId,
          ),
        ),
      );
      await t.pumpAndSettle();
      expect(find.byKey(const ValueKey('guide-row-6')), findsOneWidget);
      expect(find.byKey(const ValueKey('guide-row-7')), findsNothing);
      expect(find.text('Language'), findsOneWidget);
      expect(find.text('Category'), findsOneWidget);
      for (int i = 0; i < 7; i++) {
        await press(t, LogicalKeyboardKey.arrowDown);
      }
      await press(t, LogicalKeyboardKey.select);
      expect(tuned, '7');
      await press(t, LogicalKeyboardKey.arrowLeft);
      await press(t, LogicalKeyboardKey.enter);
      await t.tap(find.text('Hindi').last);
      await t.pumpAndSettle();
      expect(find.text('6 channels'), findsOneWidget);
      await t.tap(find.text('Category'));
      await t.pumpAndSettle();
      await t.tap(find.text('Sports').last);
      await t.pumpAndSettle();
      expect(find.text('No channels match these filters'), findsOneWidget);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    });
  }
}
