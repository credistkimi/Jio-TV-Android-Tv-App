import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;

class TvUpdates {
  static const _platform = MethodChannel('tv/updates');
  static bool _busy = false;
  static const repo = 'credistkimi/Jio-TV-Android-Tv-App';

  static bool newer(String tag, String installed) {
    final pattern = RegExp(r'^v?(\d+)\.(\d+)\.(\d+)$');
    final a = pattern.firstMatch(tag);
    final b = pattern.firstMatch(installed);
    if (a == null || b == null) return false;
    for (var i = 1; i <= 3; i++) {
      final diff = int.parse(a[i]!) - int.parse(b[i]!);
      if (diff != 0) return diff > 0;
    }
    return false;
  }

  static Future<void> check(
    BuildContext context, {
    bool silent = false,
    bool Function()? playing,
  }) async {
    if (_busy) return;
    _busy = true;
    void message(String text) {
      if (context.mounted && !silent) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(text)));
      }
    }

    try {
      final current = await _platform.invokeMethod<String>('version');
      if (current == null) return;
      message('Checking GitHub for updates…');
      final response = await http
          .get(
            Uri.https('api.github.com', '/repos/$repo/releases/latest'),
            headers: {
              'Accept': 'application/vnd.github+json',
              'User-Agent': 'JioTVPlus-TV',
            },
          )
          .timeout(const Duration(seconds: 12));
      if (response.statusCode != 200) throw const FormatException();
      final release = jsonDecode(response.body);
      final tag = release['tag_name'] as String;
      if (!newer(tag, current)) {
        message('You have the latest version ($current).');
        return;
      }
      final asset = (release['assets'] as List).firstWhere(
        (a) => a['name'] == 'app-release.apk',
      );
      message('Downloading $tag…');
      await _platform.invokeMethod<void>('download', {
        'tag': tag,
        'digest': asset['digest'] ?? '',
      });
      if (!context.mounted ||
          (playing?.call() ?? false) ||
          ModalRoute.of(context)?.isCurrent == false) {
        return;
      }
      var permission = false;
      while (true) {
        if (!context.mounted) return;
        final install = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            backgroundColor: const Color(0xff151922),
            title: Text('JioTV+ $tag'),
            content: Text(
              permission
                  ? 'Allow installation from this app in Android settings, then try again.'
                  : 'The update is ready. Confirm installation on the next screen.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Later'),
              ),
              FilledButton(
                autofocus: true,
                onPressed: () => Navigator.pop(ctx, true),
                child: Text(permission ? 'Try again' : 'Install update'),
              ),
            ],
          ),
        );
        if (install != true || !context.mounted) return;
        if (await _platform.invokeMethod<bool>('install') == true) return;
        permission = true;
      }
    } catch (_) {
      message(
        'Update unavailable. Check your connection and Android install permissions.',
      );
    } finally {
      _busy = false;
    }
  }
}
