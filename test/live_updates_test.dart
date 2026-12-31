import 'package:flutter_test/flutter_test.dart';
import 'package:jio_tv_plus_flutter/services/live_session.dart';
import 'package:jio_tv_plus_flutter/services/tv_updates.dart';

void main() {
  test('only a newer stable GitHub release is eligible', () {
    expect(TvUpdates.newer('v1.10.0', '1.9.9'), isTrue);
    for (final tag in ['v1.0.0', '1.1.0', 'v2.0.0-beta', '../v3.0.0']) {
      expect(TvUpdates.newer(tag, '1.1.0'), isFalse);
    }
  });
  test('parallel segment requests renew once near expiry', () async {
    var calls = 0;
    final session = LiveSession(
      Uri.parse('https://example.org/a?hdnea=exp=120'),
      () async {
        calls++;
        return 'https://example.org/a?hdnea=exp=360';
      },
    );
    DateTime at(int s) => DateTime.fromMillisecondsSinceEpoch(s * 1000);
    await session.refreshIfNeeded(at(5));
    expect(calls, 0);
    await Future.wait([
      session.refreshIfNeeded(at(70)),
      session.refreshIfNeeded(at(71)),
    ]);
    expect(calls, 1);
    expect(session.token, 'exp=360');
    await session.refreshIfNeeded(at(100));
    expect(calls, 1);
  });
  test('cannot mix sessions between streams', () async {
    final session = LiveSession(
      Uri.parse('https://example.org/a?hdnea=exp=120'),
      () async => 'https://example.org/b?hdnea=exp=500',
    );
    await session.refreshIfNeeded(DateTime.fromMillisecondsSinceEpoch(90000));
    expect(session.token, 'exp=120');
  });
}
