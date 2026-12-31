import 'dart:async';

/// Keep the last working URL while the playback service renews this live stream.
class LiveSession {
  LiveSession(this.master, this.renew);
  Uri master;
  final Future<String?> Function()? renew;
  DateTime? _next;
  Future<void>? _pending;
  String get token =>
      master.queryParameters['__hdnea__'] ??
      master.queryParameters['hdnea'] ??
      '';

  Future<void> refreshIfNeeded(DateTime now) {
    final callback = renew;
    final seconds = int.tryParse(
      RegExp(r'(?:^|~)exp=(\d+)').firstMatch(token)?[1] ?? '',
    );
    if (callback == null ||
        seconds == null ||
        seconds * 1000 > now.millisecondsSinceEpoch + 60000 ||
        (_next?.isAfter(now) ?? false)) {
      return _pending ?? Future.value();
    }
    _next = now.add(const Duration(seconds: 20));
    return _pending ??= _renew(callback).whenComplete(() => _pending = null);
  }

  Future<void> _renew(Future<String?> Function() callback) async {
    try {
      final url = await callback();
      final next = url == null ? null : Uri.tryParse(url);
      if (next == null ||
          next.origin != master.origin ||
          next.path != master.path) {
        return;
      }
      final replacement =
          next.queryParameters['__hdnea__'] ?? next.queryParameters['hdnea'];
      if (replacement != null && replacement.isNotEmpty) master = next;
    } catch (_) {
      // The normal playback error path handles an expired account or outage.
    }
  }
}
