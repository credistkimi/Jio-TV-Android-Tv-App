import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:video_player/video_player.dart';
import '../models/channel.dart';
import '../models/program.dart';
import '../services/api_service.dart';
import '../services/channel_service.dart';
import '../widgets/tv_channel_logo.dart';
import '../widgets/tv_focusable.dart';
import '../services/tv_media.dart';

class PlayerScreen extends StatefulWidget {
  final Channel initialChannel;
  final Program? targetProgram;
  final String quality;
  final ChannelService channelService;
  final VoidCallback onBack;

  const PlayerScreen({
    super.key,
    required this.initialChannel,
    this.targetProgram,
    this.quality = 'Auto',
    required this.channelService,
    required this.onBack,
  });

  @override
  State<PlayerScreen> createState() => _PlayerScreenState();
}

class _PlayerScreenState extends State<PlayerScreen> {
  late Channel _currentChannel;
  VideoPlayerController? _controller;
  bool _isPlaying = true;
  bool _isMuted = false;
  bool _isOsdVisible = true;

  Timer? _osdTimer;
  Timer? _connectionTimer;
  int _attempt = 0;
  int _retries = 0;
  Program? _targetProgram;
  static const _retrySeconds = [1, 2, 4];

  // Diagnostics and Error State
  bool _isConnecting = true;
  String? _errorMessage;
  String? _lastAttemptedUrl;
  bool _showDebugOverlay = false;

  // Video aspect ratio mode: BoxFit.contain (default fit) vs BoxFit.cover (16:9 fill)
  BoxFit _aspectRatioFit = BoxFit.contain;

  final _remote = FocusNode(debugLabel: 'PlayerRemote');
  final _clock = ValueNotifier(DateTime.now());
  late final Timer _ticker;
  int _control = 2;
  int _similarIndex = 0;
  bool _browsing = false;
  bool _modal = false;

  @override
  void initState() {
    super.initState();
    _currentChannel = widget.initialChannel;
    _quality = RegExp(r'(\d+)p').firstMatch(widget.quality)?[1];
    _targetProgram = widget.targetProgram?.isPast == true
        ? widget.targetProgram
        : null;
    _ticker = Timer.periodic(
      const Duration(seconds: 15),
      (_) => _clock.value = DateTime.now(),
    );
    _startPlayback();
    _loadMiniGuideSchedule();
    _resetOsdTimer();
  }

  @override
  void dispose() {
    _ticker.cancel();
    _clock.dispose();
    _remote.dispose();
    _osdTimer?.cancel();
    _connectionTimer?.cancel();
    _attempt++;
    _controller?.dispose();
    super.dispose();
  }

  Future<void> _loadMiniGuideSchedule() async {
    final id = _currentChannel.channelId;
    _miniGuideSchedule = [];
    final items = await widget.channelService.getEpgForChannel(id);
    if (mounted && _currentChannel.channelId == id) {
      setState(() => _miniGuideSchedule = items);
    }
  }

  List<Program> _miniGuideSchedule = [];
  List<Channel> get _similar => widget.channelService.allChannels
      .where(
        (c) =>
            c.channelId != _currentChannel.channelId &&
            c.category == _currentChannel.category,
      )
      .take(24)
      .toList();
  void _resetOsdTimer() {
    _osdTimer?.cancel();
    if (_isOsdVisible && !_modal && !_browsing && _isPlaying) {
      _osdTimer = Timer(const Duration(seconds: 7), () {
        if (mounted) setState(() => _isOsdVisible = false);
      });
    }
  }

  void _show(bool value) {
    setState(() {
      _isOsdVisible = value;
      _browsing = false;
    });
    _resetOsdTimer();
  }

  void _back() {
    if (_isOsdVisible && _errorMessage == null) {
      _show(false);
    } else {
      widget.onBack();
    }
  }

  static const blue = Color(0xff486de3);
  static const _labels = [
    'Favorite',
    'Previous',
    'Play',
    'Next',
    'Mute',
    'Guide',
    'Quality',
    'Audio',
    'Subtitles',
    'Channel Info',
    'Fit',
    'Back',
  ];
  static const _icons = [
    Icons.favorite_border,
    Icons.skip_previous_rounded,
    Icons.play_arrow_rounded,
    Icons.skip_next_rounded,
    Icons.volume_up_rounded,
    Icons.calendar_view_week_rounded,
    Icons.hd_outlined,
    Icons.audiotrack,
    Icons.closed_caption_outlined,
    Icons.info_outline,
    Icons.aspect_ratio,
    Icons.arrow_back_rounded,
  ];
  String _label(int i) => switch (i) {
    0 => _currentChannel.isFavorite ? 'Unfavorite' : 'Favorite',
    2 => _isPlaying ? 'Pause' : 'Play',
    4 => _isMuted ? 'Unmute' : 'Mute',
    10 => _aspectRatioFit == BoxFit.contain ? 'Fill' : 'Fit',
    _ => _labels[i],
  };
  void _activate(int i) async {
    _control = i;
    switch (i) {
      case 0:
        await widget.channelService.toggleFavorite(_currentChannel);
        if (mounted) setState(() {});
      case 1:
        _tunePrevious();
      case 2:
        _togglePlayPause();
      case 3:
        _tuneNext();
      case 4:
        _toggleMute();
      case 10:
        _toggleAspectRatio();
      case 11:
        widget.onBack();
      default:
        await _panel(_labels[i]);
    }
    if (mounted) _resetOsdTimer();
  }

  KeyEventResult _key(FocusNode n, KeyEvent event) {
    if (event is KeyUpEvent || _modal) return KeyEventResult.ignored;
    final k = event.logicalKey;

    final left = k == LogicalKeyboardKey.arrowLeft;
    final right = k == LogicalKeyboardKey.arrowRight;
    final ok = [
      LogicalKeyboardKey.select,
      LogicalKeyboardKey.enter,
      LogicalKeyboardKey.space,
      LogicalKeyboardKey.gameButtonA,
      LogicalKeyboardKey.numpadEnter,
    ].contains(k);
    if (event is KeyRepeatEvent && !left && !right) {
      return KeyEventResult.handled;
    }
    if (k == LogicalKeyboardKey.mediaFastForward ||
        k == LogicalKeyboardKey.mediaRewind) {
      final c = _controller;
      if (c != null && c.value.isInitialized && _targetProgram != null) {
        final delta = k == LogicalKeyboardKey.mediaFastForward ? 30 : -30;
        c.seekTo(
          Duration(
            seconds: (c.value.position.inSeconds + delta).clamp(
              0,
              c.value.duration.inSeconds,
            ),
          ),
        );
        _show(true);
      }
      return KeyEventResult.handled;
    }
    if (k == LogicalKeyboardKey.escape || k == LogicalKeyboardKey.goBack) {
      _back();
    } else if (k == LogicalKeyboardKey.pageDown ||
        k == LogicalKeyboardKey.channelDown) {
      _tuneNext();
    } else if (k == LogicalKeyboardKey.pageUp ||
        k == LogicalKeyboardKey.channelUp) {
      _tunePrevious();
    } else if (k == LogicalKeyboardKey.mediaPlayPause ||
        k == LogicalKeyboardKey.mediaPlay && !_isPlaying ||
        k == LogicalKeyboardKey.mediaPause && _isPlaying) {
      _togglePlayPause();
    } else if (_errorMessage != null) {
      return KeyEventResult.ignored;
    } else if (!_isOsdVisible) {
      if (left) {
        _tunePrevious();
      } else if (right) {
        _tuneNext();
      } else if (ok ||
          k == LogicalKeyboardKey.arrowUp ||
          k == LogicalKeyboardKey.arrowDown) {
        _show(true);
      } else {
        return KeyEventResult.ignored;
      }
    } else if (left || right) {
      final d = left ? -1 : 1;
      setState(() {
        if (_browsing && _similar.isNotEmpty) {
          _similarIndex = (_similarIndex + d).clamp(0, _similar.length - 1);
        } else {
          _control = (_control + d).clamp(0, _labels.length - 1);
        }
      });
    } else if (k == LogicalKeyboardKey.arrowDown) {
      if (_similar.isNotEmpty) setState(() => _browsing = true);
    } else if (k == LogicalKeyboardKey.arrowUp) {
      if (_browsing) {
        setState(() => _browsing = false);
      } else {
        _panel('Guide');
      }
    } else if (ok) {
      if (_browsing && _similar.isNotEmpty) {
        _switchChannel(_similar[_similarIndex]);
      } else {
        _activate(_control);
      }
    } else {
      return KeyEventResult.ignored;
    }
    _resetOsdTimer();
    return KeyEventResult.handled;
  }

  Future<void> _panel(String title) async {
    if (_modal) return;
    _modal = true;
    _osdTimer?.cancel();
    final channel = _currentChannel;
    final player = _controller;
    final stamp = _attempt;
    final list = _miniGuideSchedule.isEmpty ? [channel.activeProgram] : _miniGuideSchedule;
    final choices = <(String, String, bool)>[];
    String? detail;
    final time = DateFormat('h:mm a');
    try {
      if (title == 'Guide') {
        if (_targetProgram != null) choices.add(('live', 'Switch to live', false));
        for (final p in list) {
          choices.add((
            p.programId,
            '${time.format(p.startTime)}    ${p.title}',
            p.isLive,
          ));
        }
        detail =
            '${channel.channelNo}   ${channel.channelName}    •    Select a past show for catch up';
      } else if (title == 'Channel Info') {
        final p = _targetProgram ?? channel.activeProgram;
        detail =
            '${channel.channelNo}   ${channel.channelName}   •   ${channel.category}   •   ${channel.language}\n\n${p.title}\n${time.format(p.startTime)} – ${time.format(p.endTime)}\n\n${p.synopsis}';
      } else if (player != null && player.value.isInitialized) {
        try {
          for (final item in await TvMedia.tracks(_mediaId(player), title)) {
            choices.add((item['id'], item['label'], item['selected']));
          }
        } on MissingPluginException {
          detail = 'Track selection requires Android TV.';
        }
        if (choices.isEmpty || title == 'Subtitles' && choices.length == 1) {
          detail ??= 'No additional tracks on this channel.';
        }
        if (title == 'Quality') {
          detail =
              'Auto adapts to your connection. Select a maximum resolution.';
        }
      } else {
        detail = 'Waiting for the stream to start.';
      }
      if (!mounted || stamp != _attempt) return;
      final active = choices.indexWhere((c) => c.$3);
      final result = await showDialog<int>(
        context: context,
        barrierColor: Colors.black45,
        builder: (ctx) => Align(
          alignment: Alignment.centerRight,
          child: Material(
            color: const Color(0xf5111622),
            child: SizedBox(
              width:
                  MediaQuery.sizeOf(ctx).width * (title == 'Guide' ? .7 : .42),
              height: double.infinity,
              child: SafeArea(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 26,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Expanded(
                        child: SingleChildScrollView(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              if (detail != null)
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 16),
                                  child: Text(
                                    detail,
                                    style: const TextStyle(
                                      fontSize: 16,
                                      color: Colors.white70,
                                    ),
                                  ),
                                ),
                              for (int i = 0; i < choices.length; i++)
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 6),
                                  child: TvFocusable(
                                    autofocus: i == (active < 0 ? 0 : active),
                                    onPressed: () => Navigator.pop(ctx, i),
                                    backgroundColor: Colors.white10,
                                    focusedBackgroundColor: blue,
                                    focusedBorderColor: Colors.white,
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 12,
                                      horizontal: 16,
                                    ),
                                    child: Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            choices[i].$2,
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontSize: 16,
                                            ),
                                          ),
                                        ),
                                        if (choices[i].$3)
                                          const Icon(
                                            Icons.check,
                                            color: Colors.white,
                                          ),
                                      ],
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                      TextButton(
                        autofocus: choices.isEmpty,
                        onPressed: () => Navigator.pop(ctx),
                        child: const Text(
                          'Close',
                          style: TextStyle(color: Colors.white),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      if (!mounted || result == null || stamp != _attempt) return;
      if (title == 'Guide') {
        if (_targetProgram != null && result == 0) {
          _targetProgram = null;
          _startPlayback();
          return;
        }
        final p = list[result - (_targetProgram == null ? 0 : 1)];
        if (p.isFuture || p.isPast && (!p.hasCatchup || !channel.isCatchup)) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('This programme is unavailable for playback.'),
            ),
          );
        } else {
          _targetProgram = p.isPast ? p : null;
          _startPlayback();
        }
      } else if (player != null) {
        await TvMedia.select(_mediaId(player), title, choices[result].$1);
        if (title == 'Quality') _quality = choices[result].$1;
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Track unavailable. Try another option.'),
          ),
        );
      }
    } finally {
      _modal = false;
      if (mounted) {
        _remote.requestFocus();
        _resetOsdTimer();
      }
    }
  }

  String? _quality;

  // The pinned video_player plugin exposes its platform handle through this getter.
  // ignore: invalid_use_of_visible_for_testing_member
  int _mediaId(VideoPlayerController controller) => controller.playerId;
  Map<String, String> _buildPlayerHeaders(String streamUrl) {
    final uri = Uri.tryParse(streamUrl);
    final hdnea =
        uri?.queryParameters['hdnea'] ??
        uri?.queryParameters['__hdnea__'] ??
        '';
    return {
      'User-Agent': 'plaYtv/7.1.8 (Linux;Android 8.1.0) ExoPlayerLib/2.11.7',
      'Accept': '*/*',
      if (hdnea.isNotEmpty) 'Cookie': '__hdnea__=$hdnea',
    };
  }

  void _startPlayback() {
    _retries = 0;
    _isPlaying = true;
    _connect();
  }

  Future<void> _connect() async {
    _connectionTimer?.cancel();
    final attempt = ++_attempt;
    bool current() => mounted && attempt == _attempt;
    final previous = _controller;
    setState(() {
      _controller = null;
      _isConnecting = true;
      _errorMessage = null;
      _lastAttemptedUrl = null;
    });

    void failed(Object error) {
      if (!current()) return;
      // A failed initialization may notify the listener AND throw.
      _attempt++;
      _connectionTimer?.cancel();
      final failedController = _controller;
      final denied = error is PlaybackAccessDenied;
      final retry = !denied && _retries < _retrySeconds.length;
      setState(() {
        _controller = null;
        _isConnecting = retry;
        if (!retry) {
          _errorMessage = denied
              ? error.message
              : _interpretErrorMessage(error.toString());
        }
      });
      // Leave the controller's notification stack before disposing it.
      if (failedController != null) {
        scheduleMicrotask(failedController.dispose);
      }
      if (retry) {
        _connectionTimer = Timer(
          Duration(seconds: _retrySeconds[_retries++]),
          _connect,
        );
      }
    }

    try {
      unawaited(previous?.dispose());
      if (!current()) return;
      final url = await widget.channelService.resolvePlaybackUrl(
        _currentChannel,
        program: _targetProgram,
      );
      if (!current()) return;
      final uri = Uri.parse(url);
      _lastAttemptedUrl = '${uri.host}${uri.path}';
      final controller = VideoPlayerController.networkUrl(
        uri,
        httpHeaders: _buildPlayerHeaders(url),
      );
      _controller = controller;
      final stable = Stopwatch();
      controller.addListener(() {
        if (!current()) return;
        final value = controller.value;
        if (value.hasError) {
          failed(value.errorDescription ?? 'Unknown streaming error');
        } else if (_retries > 0) {
          if (value.isPlaying && !value.isBuffering) {
            stable.start();
            if (stable.elapsed >= const Duration(seconds: 30)) _retries = 0;
          } else {
            stable.stop();
            stable.reset();
          }
        }
      });

      _connectionTimer = Timer(
        const Duration(seconds: 20),
        () => failed(TimeoutException('Stream connection timed out')),
      );
      await controller.initialize();
      if (!current()) return;
      _connectionTimer?.cancel();
      await controller.setLooping(_targetProgram == null);
      if (!current()) return;
      if (_quality != null) {
        try {
          await TvMedia.select(_mediaId(controller), 'Quality', _quality!);
        } on MissingPluginException {
          _quality = null;
        }
      }
      if (!current()) return;
      await controller.setVolume(_isMuted ? 0.0 : 1.0);
      if (!current()) return;
      if (_isPlaying) {
        try {
          await controller.play();
        } catch (_) {
          if (!current()) return;
          await controller.setVolume(0.0);
          if (!current()) return;
          await controller.play();
        }
      }
      if (current()) {
        setState(() => _isConnecting = false);
        if (!_modal) _remote.requestFocus();
        _resetOsdTimer();
      }
    } catch (error) {
      failed(error);
    }
  }

  String _interpretErrorMessage(String rawError) {
    if (rawError.contains('MEDIA_ERR_SRC_NOT_SUPPORTED') ||
        rawError.contains('DEMUXER_ERROR') ||
        rawError.contains('format not supported')) {
      return 'Desktop Web Browser Limitation.\n'
          'Desktop Chrome lacks native HLS (.m3u8) demuxing.\n'
          'Deploy to Android TV, Google TV, or an Android device for native ExoPlayer playback.';
    } else if (rawError.contains('403') || rawError.contains('Forbidden')) {
      return 'Stream Access Denied (HTTP 403 Forbidden).\n'
          'Live streams on Jio CDN are protected by Akamai EdgeAuth.\n'
          'Please ensure you are signed in with an active Jio mobile number to obtain signed playback tokens.';
    } else if (rawError.contains('400')) {
      return 'Playback Request Rejected (HTTP 400 Bad Request).\n'
          'The JioTV Playback API requires a valid subscriber session and parameters.';
    } else if (rawError.contains('CORS') ||
        rawError.contains('Cross-Origin') ||
        rawError.contains('Failed to fetch')) {
      return 'Network / CORS Policy Error.\n'
          'Browsers block cross-origin requests to Jio streaming CDNs on localhost.\n'
          'Please run on Android TV, mobile device, or with a backend proxy.';
    }
    return 'Stream playback error: $rawError';
  }

  void _switchChannel(Channel channel) {
    setState(() {
      _currentChannel = channel;
      _browsing = false;
      _similarIndex = 0;
      _control = 2;
      _targetProgram = null;
      _isOsdVisible = true;
    });
    widget.channelService.tuneChannel(channel);
    _loadMiniGuideSchedule();
    _startPlayback();
    _resetOsdTimer();
  }

  void _tunePrevious() {
    widget.channelService.previousChannel();
    if (widget.channelService.currentChannel != null) {
      _switchChannel(widget.channelService.currentChannel!);
    }
  }

  void _tuneNext() {
    widget.channelService.nextChannel();
    if (widget.channelService.currentChannel != null) {
      _switchChannel(widget.channelService.currentChannel!);
    }
  }

  void _togglePlayPause() {
    if (_controller != null && _controller!.value.isInitialized) {
      if (_controller!.value.isPlaying) {
        _controller!.pause();
        setState(() => _isPlaying = false);
      } else {
        _controller!.play();
        setState(() => _isPlaying = true);
      }
    }
    _resetOsdTimer();
  }

  void _toggleMute() {
    setState(() {
      _isMuted = !_isMuted;
      _controller?.setVolume(_isMuted ? 0.0 : 1.0);
    });
    _resetOsdTimer();
  }

  void _toggleAspectRatio() {
    setState(() {
      _aspectRatioFit = (_aspectRatioFit == BoxFit.contain)
          ? BoxFit.cover
          : BoxFit.contain;
    });
    _resetOsdTimer();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (done, _) {
        if (!done) _back();
      },
      child: Scaffold(
        backgroundColor: Colors.black,
        body: Focus(
          focusNode: _remote,
          autofocus: true,
          onKeyEvent: _key,
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (controller != null && controller.value.isInitialized)
                GestureDetector(
                  onTap: () => _show(!_isOsdVisible),
                  child: FittedBox(
                    fit: _aspectRatioFit,
                    child: SizedBox(
                      width: controller.value.size.width > 0
                          ? controller.value.size.width
                          : 1280,
                      height: controller.value.size.height > 0
                          ? controller.value.size.height
                          : 720,
                      child: VideoPlayer(controller),
                    ),
                  ),
                )
              else if (_errorMessage != null)
                _buildErrorView()
              else
                _buildConnectingView(),
              if (_isOsdVisible && _errorMessage == null)
                Align(
                  alignment: Alignment.bottomCenter,
                  child: Container(
                    width: double.infinity,
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.transparent,
                          Color(0xbe000000),
                          Color(0xf2070a10),
                        ],
                        stops: [0, .35, 1],
                      ),
                    ),
                    child: SafeArea(
                      top: false,
                      child: FittedBox(
                        fit: BoxFit.contain,
                        child: SizedBox(
                          width: 1280,
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(62, 85, 62, 30),
                            child: ValueListenableBuilder<DateTime>(
                              valueListenable: _clock,
                              builder: (_, now, __) => _controls(now),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  double get _catchupProgress {
    final value = _controller?.value;
    if (value == null || value.duration.inMilliseconds <= 0) return 0;
    return (value.position.inMilliseconds / value.duration.inMilliseconds)
        .clamp(0, 1);
  }

  Widget _controls(DateTime now) {
    final ch = _currentChannel;
    final p =
        _targetProgram ??
        _miniGuideSchedule.where((p) => p.isLive).firstOrNull ??
        ch.activeProgram;
    final similar = _similar;
    final offset = (_similarIndex - 2).clamp(
      0,
      (similar.length - 6).clamp(0, similar.length),
    );
    final time = DateFormat('h:mm a');
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                '${ch.channelNo}   ${ch.channelName}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 27,
                  fontWeight: FontWeight.w900,
                  color: Colors.white,
                ),
              ),
            ),
            Text(
              DateFormat('EEE d MMM    h:mm a').format(now),
              style: const TextStyle(fontSize: 19, color: Colors.white),
            ),
          ],
        ),
        const SizedBox(height: 5),
        Row(
          children: [
            Expanded(
              child: Text(
                '${p.title}    •    ${time.format(p.startTime)} – ${time.format(p.endTime)}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Colors.white70, fontSize: 18),
              ),
            ),
            if (_targetProgram == null)
              const Text(
                '●  LIVE',
                style: TextStyle(
                  color: Color(0xffff5574),
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                ),
              )
            else
              TextButton(
                onPressed: () {
                  _targetProgram = null;
                  _startPlayback();
                },
                child: const Text('Switch to live'),
              ),
          ],
        ),
        const SizedBox(height: 12),
        LinearProgressIndicator(
          value: _targetProgram == null ? p.progressFraction : _catchupProgress,
          color: blue,
          backgroundColor: Colors.white24,
          minHeight: 4,
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            for (int i = 0; i < _labels.length; i++)
              Expanded(
                child: GestureDetector(
                  key: !_browsing && i == _control
                      ? const ValueKey('active-control')
                      : null,
                  onTap: () => _activate(i),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 120),
                    margin: const EdgeInsets.symmetric(horizontal: 2),
                    padding: const EdgeInsets.symmetric(vertical: 9),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(18),
                      color: !_browsing && _control == i
                          ? blue
                          : Colors.white10,
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          i == 2 && _isPlaying
                              ? Icons.pause_rounded
                              : i == 0 && ch.isFavorite
                              ? Icons.favorite
                              : i == 4 && _isMuted
                              ? Icons.volume_off
                              : _icons[i],
                          size: 26,
                          color: Colors.white,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          _label(i),
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w600,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
        if (similar.isNotEmpty) ...[
          const SizedBox(height: 18),
          const Text(
            'Similar Channels',
            style: TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w800,
              fontSize: 19,
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              for (int i = offset; i < offset + 6 && i < similar.length; i++)
                GestureDetector(
                  key: _browsing && i == _similarIndex
                      ? const ValueKey('active-similar')
                      : null,
                  onTap: () => _switchChannel(similar[i]),
                  child: AnimatedContainer(
                    key: ValueKey('similar-${similar[i].channelId}'),
                    duration: const Duration(milliseconds: 110),
                    width: 181,
                    height: 102,
                    margin: const EdgeInsets.only(right: 11),
                    padding: const EdgeInsets.all(7),
                    decoration: BoxDecoration(
                      color: _browsing && i == _similarIndex
                          ? blue
                          : const Color(0xff242935),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: _browsing && i == _similarIndex
                            ? Colors.white
                            : Colors.transparent,
                        width: 3,
                      ),
                    ),
                    child: Column(
                      children: [
                        Expanded(
                          child: TvChannelLogo(channel: similar[i], height: 50),
                        ),
                        Text(
                          '${similar[i].channelNo}  ${similar[i].channelName}',
                          overflow: TextOverflow.ellipsis,
                          maxLines: 1,
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ],
      ],
    );
  }

  Widget _buildConnectingView() {
    return Container(
      color: Colors.black,
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_isConnecting) ...[
              const SizedBox(
                width: 32,
                height: 32,
                child: CircularProgressIndicator(
                  color: Color(0xFFE50914),
                  strokeWidth: 3,
                ),
              ),
              const SizedBox(height: 14),
              Text(
                _retries > 0
                    ? 'Reconnecting ($_retries/${_retrySeconds.length})...'
                    : 'Connecting to ${_currentChannel.channelName}...',
                style: const TextStyle(fontSize: 14, color: Colors.white70),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildErrorView() {
    return Container(
      color: const Color(0xFF0D1117),
      padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 24),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 580),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.red.withValues(alpha: 0.15),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.error_outline_rounded,
                  color: Colors.redAccent,
                  size: 36,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'Unable to Play ${_currentChannel.channelName}',
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                _errorMessage ?? 'Stream playback failed.',
                style: const TextStyle(
                  fontSize: 13,
                  height: 1.4,
                  color: Colors.white70,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),

              Wrap(
                alignment: WrapAlignment.center,
                spacing: 12,
                runSpacing: 8,
                children: [
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFE50914),
                      foregroundColor: Colors.white,
                    ),
                    autofocus: true,
                    onPressed: _startPlayback,
                    icon: const Icon(Icons.refresh_rounded, size: 16),
                    label: const Text('Retry Stream'),
                  ),
                  OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.white,
                      side: const BorderSide(color: Colors.white24),
                    ),
                    onPressed: widget.onBack,
                    child: const Text('Back to Guide'),
                  ),
                  TextButton(
                    onPressed: () =>
                        setState(() => _showDebugOverlay = !_showDebugOverlay),
                    child: Text(
                      _showDebugOverlay ? 'Hide Debug' : 'Debug Info',
                      style: const TextStyle(color: Colors.white54),
                    ),
                  ),
                ],
              ),

              if (_showDebugOverlay) ...[
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.7),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.white24, width: 1),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text(
                        'TECHNICAL DEBUG LOGS',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: Colors.amber,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Channel ID: ${_currentChannel.channelId}',
                        style: const TextStyle(
                          fontSize: 11,
                          color: Colors.white70,
                        ),
                      ),
                      Text(
                        'Last Target URL: ${_lastAttemptedUrl ?? "None"}',
                        style: const TextStyle(
                          fontSize: 10,
                          color: Colors.white60,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
