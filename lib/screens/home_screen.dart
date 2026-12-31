import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:video_player/video_player.dart';
import '../models/channel.dart';
import '../services/channel_service.dart';
import '../services/storage_service.dart';
import '../theme/tv_colors.dart';

import '../widgets/tv_badge.dart';
import '../widgets/tv_channel_logo.dart';
import '../widgets/tv_focusable.dart';
import '../widgets/tv_nav_bar.dart';

class HomeScreen extends StatefulWidget {
  final ChannelService channelService;
  final StorageService storageService;
  final ValueChanged<Channel> onOpenPlayer;
  final ValueChanged<TvNavDestination> onNavigate;

  const HomeScreen({
    super.key,
    required this.channelService,
    required this.storageService,
    required this.onOpenPlayer,
    required this.onNavigate,
  });

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  Channel? _activeChannel;
  VideoPlayerController? _previewController;
  Timer? _previewDebounce;
  Timer? _artworkDebounce;
  int _previewGeneration = 0;
  bool _isVideoPlaying = false;

  // Active Category & Channel tracking for Row-Swapping Stage
  int _currentCategoryIndex = 0;
  int _currentChannelIndex = 0;

  late final FocusNode _heroWatchLiveFocusNode;
  late final FocusNode _heroFavoriteFocusNode;
  late final FocusNode _heroInfoFocusNode;

  final _nav = FocusNode(debugLabel: 'ActiveTab');
  final _row = FocusNode(debugLabel: 'ChannelRow');
  final _positions = <String, int>{};
  bool _inRow = false;
  @override
  void initState() {
    super.initState();
    _heroWatchLiveFocusNode = FocusNode(debugLabel: 'HeroWatchLive');
    _heroFavoriteFocusNode = FocusNode();
    _heroInfoFocusNode = FocusNode();
    widget.channelService.addListener(_sync);
    _sync();
  }

  @override
  void dispose() {
    widget.channelService.removeListener(_sync);
    _artworkDebounce?.cancel();
    _previewDebounce?.cancel();
    _previewController?.dispose();
    for (final node in [
      _nav,
      _row,
      _heroWatchLiveFocusNode,
      _heroFavoriteFocusNode,
      _heroInfoFocusNode,
    ]) {
      node.dispose();
    }
    super.dispose();
  }

  List<MapEntry<String, List<Channel>>> get _rows => widget
      .channelService
      .channelsByCategory
      .entries
      .where((e) => e.value.isNotEmpty)
      .toList();
  void _sync() {
    final rows = _rows;
    _currentCategoryIndex = _currentCategoryIndex.clamp(
      0,
      rows.isEmpty ? 0 : rows.length - 1,
    );
    final row = rows.isEmpty ? null : rows[_currentCategoryIndex];
    _currentChannelIndex = row == null
        ? 0
        : (_positions[row.key] ?? 0).clamp(0, row.value.length - 1);
    final channel = row?.value[_currentChannelIndex];
    if (channel?.channelId != _activeChannel?.channelId) {
      _isVideoPlaying = false;
      _activeChannel = channel;
      _previewGeneration++;
      _artworkDebounce?.cancel();
      if (channel != null) {
        _artworkDebounce = Timer(const Duration(milliseconds: 350), () async {
          final programs = await widget.channelService.getEpgForChannel(
            channel.channelId,
          );
          if (!mounted || _activeChannel != channel) return;
          final live = programs.where((p) => p.isLive).firstOrNull;
          if (live != null) setState(() => channel.currentProgram = live);
        });
      }
      if (channel != null) {
        _schedulePreviewForChannel(channel);
      } else {
        _previewDebounce?.cancel();
        _previewController?.dispose();
        _previewController = null;
      }
    }
    setState(() {});
  }

  KeyEventResult _move(FocusNode node, KeyEvent e) {
    if (e is KeyUpEvent) return KeyEventResult.ignored;
    final rows = _rows;
    final key = e.logicalKey;
    if (rows.isEmpty) return KeyEventResult.ignored;
    final row = rows[_currentCategoryIndex];
    if (key == LogicalKeyboardKey.arrowLeft ||
        key == LogicalKeyboardKey.arrowRight) {
      _positions[row.key] =
          (_currentChannelIndex +
                  (key == LogicalKeyboardKey.arrowRight ? 1 : -1))
              .clamp(0, row.value.length - 1);
    } else if (key == LogicalKeyboardKey.arrowDown) {
      if (_currentCategoryIndex < rows.length - 1) _currentCategoryIndex++;
    } else if (key == LogicalKeyboardKey.arrowUp) {
      if (_currentCategoryIndex == 0) {
        _heroWatchLiveFocusNode.requestFocus();
        return KeyEventResult.handled;
      }
      _currentCategoryIndex--;
    } else {
      return KeyEventResult.ignored;
    }
    _sync();
    return KeyEventResult.handled;
  }

  void _schedulePreviewForChannel(Channel channel) {
    _previewDebounce?.cancel();
    _previewController?.dispose();
    _previewController = null;

    final isAutoplayEnabled = widget.storageService.getAutoplayPreview();
    if (!isAutoplayEnabled) {
      return;
    }

    final delaySeconds = widget.storageService.getPreviewAutoplayDelay();
    final delayMs = (delaySeconds * 1000).round();

    _previewDebounce = Timer(Duration(milliseconds: delayMs), () {
      if (mounted && _activeChannel?.channelId == channel.channelId) {
        _startPreviewForChannel(channel);
      }
    });
  }

  Future<void> _startPreviewForChannel(Channel channel) async {
    final generation = _previewGeneration;
    String streamUrl;
    try {
      streamUrl = await widget.channelService.resolvePlaybackUrl(channel);
    } catch (_) {
      return;
    }
    if (!mounted || generation != _previewGeneration) return;

    final oldController = _previewController;
    final uri = Uri.tryParse(streamUrl) ?? Uri.parse(streamUrl);
    final hdnea =
        uri.queryParameters['hdnea'] ?? uri.queryParameters['__hdnea__'] ?? '';
    final headers = <String, String>{
      'User-Agent': 'plaYtv/7.1.8 (Linux;Android 8.1.0) ExoPlayerLib/2.11.7',
      'Accept': '*/*',
      if (hdnea.isNotEmpty) 'Cookie': '__hdnea__=$hdnea',
    };

    debugPrint(
      '[HomeScreen] Starting video preview for ${channel.channelName} after delay',
    );
    final newController = VideoPlayerController.networkUrl(
      uri,
      httpHeaders: headers,
    );

    try {
      await newController.initialize().timeout(const Duration(seconds: 16));
      await newController.setVolume(0.0);
      await newController.setLooping(true);
      await newController.play();

      if (mounted && _previewGeneration == generation) {
        setState(() {
          _previewController = newController;
          _isVideoPlaying = true;
        });
        oldController?.dispose();
      } else {
        newController.dispose();
      }
    } catch (e) {
      debugPrint(
        '[HomeScreen] Video preview failed for ${channel.channelName}: $e',
      );
      newController.dispose();
    }
  }

  void _showChannelInfoDialog(BuildContext context, Channel channel) {
    final prog = channel.activeProgram;
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: const Color(0xFF151922),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: Color(0xFF2E241E)),
        ),
        child: Container(
          width: 500,
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  TvChannelLogo(channel: channel, height: 36),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          channel.channelName,
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w900,
                            color: Colors.white,
                          ),
                        ),
                        Text(
                          'Channel ${channel.channelNo} • ${channel.category} • ${channel.language}',
                          style: const TextStyle(
                            fontSize: 12,
                            color: TvColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (channel.isHd) const TvHdBadge(),
                ],
              ),
              const SizedBox(height: 16),
              const Divider(color: Color(0xFF2E241E)),
              const SizedBox(height: 12),
              Text(
                prog.title,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                prog.synopsis.isNotEmpty ? prog.synopsis : channel.channelName,
                style: const TextStyle(
                  fontSize: 13,
                  color: Color(0xFFC7BFB5),
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 20),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TvFocusable(
                    onPressed: () => Navigator.of(ctx).pop(),
                    borderRadius: BorderRadius.circular(10),
                    backgroundColor: const Color(0xFF2A221C),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),
                    child: const Text(
                      'Close',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  TvFocusable(
                    autofocus: true,
                    onPressed: () {
                      Navigator.of(ctx).pop();
                      widget.onOpenPlayer(channel);
                    },
                    borderRadius: BorderRadius.circular(10),
                    backgroundColor: const Color(0xFFE50914),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 8,
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        HugeIcon(
                          icon: HugeIcons.strokeRoundedPlay,
                          color: Colors.white,
                          size: 16,
                        ),
                        SizedBox(width: 6),
                        Text(
                          'Watch Live',
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final rows = _rows;
    final ch = _activeChannel;
    final fav = widget.channelService.filterOnlyFavorites;
    final nav = TvNavBar(
      activeNode: _nav,
      currentDestination: fav
          ? TvNavDestination.favorites
          : TvNavDestination.liveGuide,
      onDown: ch == null
          ? null
          : () {
              _heroWatchLiveFocusNode.requestFocus();
            },
      onDestinationSelected: (d) {
        _currentCategoryIndex = 0;
        widget.onNavigate(d);
        if (d == TvNavDestination.liveGuide ||
            d == TvNavDestination.favorites) {
          _sync();
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) _nav.requestFocus();
          });
        }
      },
    );
    if (ch == null || rows.isEmpty) {
      return Scaffold(
        body: SafeArea(
          child: Column(
            children: [
              nav,
              Expanded(
                child: Center(
                  child: FilledButton(
                    autofocus: true,
                    onPressed: () =>
                        widget.onNavigate(TvNavDestination.liveGuide),
                    child: Text(
                      fav
                          ? 'No favorites yet  •  Browse For You'
                          : 'Browse channels',
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }
    final program = ch.activeProgram;
    final art = program.thumbnailUrl;
    final row = rows[_currentCategoryIndex];
    final start = (_currentChannelIndex - 2).clamp(
      0,
      (row.value.length - 5).clamp(0, row.value.length),
    );
    Widget action(
      FocusNode node,
      IconData icon,
      String label,
      VoidCallback tap,
    ) => TvFocusable(
      focusNode: node,
      onPressed: tap,
      borderRadius: BorderRadius.circular(30),
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
      backgroundColor: const Color(0x99343842),
      focusedBackgroundColor: const Color(0xff4267df),
      focusedBorderColor: Colors.white,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: Colors.white, size: 17),
          const SizedBox(width: 7),
          Text(
            label,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.bold,
              fontSize: 13,
            ),
          ),
        ],
      ),
    );
    return Scaffold(
      backgroundColor: const Color(0xff090b11),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, box) {
            final h = box.maxHeight;
            final w = box.maxWidth;
            return Stack(
              fit: StackFit.expand,
              children: [
                Positioned(
                  left: w * .22,
                  top: 0,
                  right: 0,
                  height: h * .78,
                  child: ClipRect(
                    child: _isVideoPlaying && _previewController != null
                        ? FittedBox(
                            fit: BoxFit.cover,
                            child: SizedBox(
                              width: 1280,
                              height: 720,
                              child: VideoPlayer(_previewController!),
                            ),
                          )
                        : AnimatedSwitcher(
                            duration: const Duration(milliseconds: 220),
                            child: Container(
                              key: ValueKey(ch.channelId),
                              decoration: const BoxDecoration(
                                gradient: RadialGradient(
                                  colors: [
                                    Color(0xff425782),
                                    Color(0xff161d30),
                                  ],
                                  radius: .8,
                                ),
                              ),
                              child: art != null && art.isNotEmpty
                                  ? Image.network(
                                      art,
                                      width: double.infinity,
                                      height: double.infinity,
                                      fit: BoxFit.cover,
                                      errorBuilder: (_, __, ___) =>
                                          _logo(ch, h),
                                    )
                                  : _logo(ch, h),
                            ),
                          ),
                  ),
                ),
                const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        Color(0xff090b11),
                        Color(0xe5090b11),
                        Colors.transparent,
                      ],
                      stops: [0, .29, .88],
                    ),
                  ),
                ),
                const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Color(0x99090b11),
                        Colors.transparent,
                        Color(0xff090b11),
                      ],
                      stops: [0, .28, .78],
                    ),
                  ),
                ),
                Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: w * .047,
                    vertical: h * .025,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      nav,
                      Expanded(
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: SizedBox(
                              width: (w * .43).clamp(310.0, 560.0),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    '●  LIVE     ${ch.channelNo}   /   ${ch.channelName}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: Color(0xffadc4ff),
                                      fontSize: 13,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    program.programId.startsWith('live_')
                                        ? ch.channelName
                                        : program.title,
                                    key: const ValueKey('billboard-title'),
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w800,
                                      fontSize: (w * .024).clamp(21.0, 34.0),
                                      height: 1.06,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    [
                                      ch.category,
                                      ch.language,
                                      if (ch.isHd) 'HD',
                                    ].join('    •    '),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  if (program.synopsis.isNotEmpty &&
                                      !program.programId.startsWith('live_'))
                                    Padding(
                                      padding: const EdgeInsets.only(top: 8),
                                      child: Text(
                                        program.synopsis,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          color: Colors.white70,
                                          fontSize: 13,
                                        ),
                                      ),
                                    ),
                                  const SizedBox(height: 14),
                                  Focus(
                                    canRequestFocus: false,
                                    onKeyEvent: (_, e) {
                                      if (e is KeyDownEvent &&
                                          [
                                            LogicalKeyboardKey.arrowUp,
                                            LogicalKeyboardKey.arrowDown,
                                          ].contains(e.logicalKey)) {
                                        (e.logicalKey ==
                                                    LogicalKeyboardKey.arrowUp
                                                ? _nav
                                                : _row)
                                            .requestFocus();
                                        return KeyEventResult.handled;
                                      }
                                      return KeyEventResult.ignored;
                                    },
                                    child: FittedBox(
                                      fit: BoxFit.scaleDown,
                                      child: Row(
                                        children: [
                                          action(
                                            _heroWatchLiveFocusNode,
                                            Icons.play_arrow_rounded,
                                            'Watch Live',
                                            () => widget.onOpenPlayer(ch),
                                          ),
                                          const SizedBox(width: 10),
                                          action(
                                            _heroFavoriteFocusNode,
                                            ch.isFavorite
                                                ? Icons.favorite
                                                : Icons.favorite_border,
                                            ch.isFavorite
                                                ? 'Remove Favorite'
                                                : 'Add to Favorites',
                                            () => widget.channelService
                                                .toggleFavorite(ch),
                                          ),
                                          const SizedBox(width: 10),
                                          action(
                                            _heroInfoFocusNode,
                                            Icons.info_outline,
                                            'More Info',
                                            () => _showChannelInfoDialog(
                                              context,
                                              ch,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              row.key,
                              style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                                fontSize: (h * .034).clamp(16, 28),
                              ),
                            ),
                          ),
                          Text(
                            '${_currentChannelIndex + 1}  /  ${row.value.length}',
                            style: const TextStyle(color: Colors.white70),
                          ),
                        ],
                      ),
                      const SizedBox(height: 9),
                      SizedBox(
                        height: h * .193,
                        child: TvFocusable(
                          focusNode: _row,
                          autofocus: true,
                          autoEnsureVisible: false,
                          scale: 1,
                          showFocusRing: false,
                          onFocusChange: (v) => setState(() => _inRow = v),
                          onKeyEvent: _move,
                          onPressed: () => widget.onOpenPlayer(_activeChannel!),
                          child: Row(
                            children: [
                              for (int i = start; i < start + 5; i++)
                                Expanded(
                                  child: i >= row.value.length
                                      ? const SizedBox()
                                      : _tile(
                                          row.value[i],
                                          i == _currentChannelIndex,
                                        ),
                                ),
                            ],
                          ),
                        ),
                      ),
                      SizedBox(
                        height: h * .055,
                        child: Align(
                          alignment: Alignment.bottomLeft,
                          child: Text(
                            _currentCategoryIndex + 1 < rows.length
                                ? '↓   ${rows[_currentCategoryIndex + 1].key}'
                                : '↑   Browse categories',
                            style: const TextStyle(
                              color: Colors.white60,
                              fontSize: 14,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _logo(Channel ch, double h) => Align(
    alignment: const Alignment(.48, 0),
    child: TvChannelLogo(channel: ch, height: h * .22),
  );
  Widget _tile(Channel ch, bool selected) => GestureDetector(
    onTap: () => widget.onOpenPlayer(ch),
    child: AnimatedContainer(
      duration: const Duration(milliseconds: 120),
      margin: const EdgeInsets.only(right: 10),
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: selected && _inRow
            ? const Color(0xff304f9c)
            : const Color(0xff1b212c),
        borderRadius: BorderRadius.circular(15),
        border: Border.all(
          color: selected
              ? (_inRow ? Colors.white : Colors.white38)
              : Colors.transparent,
          width: 3,
        ),
      ),
      child: Column(
        children: [
          Expanded(
            child: Center(child: TvChannelLogo(channel: ch, height: 60)),
          ),
          Text(
            ch.channelName,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    ),
  );
}
