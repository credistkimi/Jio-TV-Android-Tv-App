import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import '../models/channel.dart';
import '../models/program.dart';
import '../services/channel_service.dart';
import '../widgets/tv_channel_logo.dart';
import '../widgets/tv_focusable.dart';
import '../widgets/tv_nav_bar.dart';

class EpgScreen extends StatefulWidget {
  final ChannelService channelService;
  final void Function(Channel channel, Program program) onPlayProgram;
  final VoidCallback onBack;
  final ValueChanged<TvNavDestination>? onNavigate;
  const EpgScreen({
    super.key,
    required this.channelService,
    required this.onPlayProgram,
    required this.onBack,
    this.onNavigate,
  });
  @override
  State<EpgScreen> createState() => _EpgScreenState();
}

class _EpgScreenState extends State<EpgScreen> {
  static const _rows = 7;
  static const _span = 120;
  static const _ink = Color(0xfff4f0ff),
      _muted = Color(0xffbcb4d4),
      _accent = Color(0xffd3c0ff),
      _tile = Color(0xff29223e);
  final _grid = FocusNode(debugLabel: 'GuideGrid'),
      _nav = FocusNode(debugLabel: 'GuideTab');
  final _schedules = <String, List<Program>>{};
  final _pending = <String>{};
  late List<Channel> _channels;
  final _time = DateFormat('h:mm a');
  late final Timer _clock;
  DateTime _now = DateTime.now();
  late DateTime _cursor, _start;
  int _row = 0, _top = 0, _rail = 0;
  bool _inRail = false;
  String _language = 'ALL', _category = 'ALL';
  ChannelService get _service => widget.channelService;
  Channel? get _channel => _channels.isEmpty ? null : _channels[_row];
  DateTime get _midnight => DateTime(_now.year, _now.month, _now.day);
  bool get _following => _cursor == _now;
  late final List<String> _shortcuts = [
    'ALL',
    'Favorites',
    'HD Channels',
    'SD Channels',
    ..._service.categories
        .where((s) => !['ALL', 'Favorites', 'Free', 'Premium'].contains(s))
        .take(3),
  ];

  @override
  void initState() {
    super.initState();
    _cursor = _now;
    _align();
    _filter();
    _clock = Timer.periodic(const Duration(seconds: 30), (_) {
      final follow = _following;
      final today = _midnight;
      setState(() {
        _now = DateTime.now();
        if (today != _midnight) {
          _schedules.clear();
          _load();
        }
        if (follow || today != _midnight) {
          _cursor = _now;
          _align();
        }
      });
    });
  }

  @override
  void dispose() {
    _clock.cancel();
    _grid.dispose();
    _nav.dispose();
    super.dispose();
  }

  void _filter() {
    final source = _category == 'Premium'
        ? _service.rawChannels
        : _service.allChannels;
    _channels = source.where((c) {
      if (_language != 'ALL' &&
          c.language.toLowerCase() != _language.toLowerCase()) {
        return false;
      }
      return switch (_category) {
        'ALL' => true,
        'Favorites' => c.isFavorite,
        'HD Channels' => c.isHd,
        'SD Channels' => !c.isHd,
        'Free' => !c.isPremium,
        'Premium' => c.isPremium,
        _ => _category.toLowerCase() == c.category.toLowerCase(),
      };
    }).toList();
    _row = _top = 0;
    _inRail = _channels.isEmpty;
    _cursor = _now;
    _align();
    _load();
  }

  // Fetch only the visible window. A slow channel never holds up its neighbours.
  void _load() {
    final day = _midnight;
    for (final ch in _channels.skip(_top).take(_rows)) {
      final id = ch.channelId;
      if (_schedules.containsKey(id) || !_pending.add(id)) continue;
      unawaited(_fetch(id, day));
    }
  }

  Future<void> _fetch(String id, DateTime day) async {
    List<Program> items = [];
    try {
      items = [...await _service.getEpgForChannel(id)]
        ..sort((a, b) => a.startTime.compareTo(b.startTime));
    } catch (_) {
      /* A channel can still be tuned without listings. */
    }
    _pending.remove(id);
    if (!mounted) return;
    if (day != _midnight) {
      _load();
      return;
    }
    setState(() => _schedules[id] = items);
  }

  List<Program> _shows(Channel ch) => _schedules[ch.channelId] ?? const [];
  Program? _at(Channel ch) => _shows(ch)
      .where(
        (p) => !_cursor.isBefore(p.startTime) && _cursor.isBefore(p.endTime),
      )
      .firstOrNull;
  void _align() {
    final minute = _cursor.difference(_midnight).inMinutes;
    _start = _midnight.add(
      Duration(minutes: (minute ~/ 30 * 30).clamp(0, 1440 - _span)),
    );
  }

  void _vertical(int step) {
    if (_channels.isEmpty) return;
    _row = (_row + step).clamp(0, _channels.length - 1);
    _top = _top.clamp(math.max(0, _row - _rows + 1), _row);
    _load();
  }

  void _horizontal(bool right) {
    final ch = _channel;
    if (ch == null) return;
    final list = _shows(ch);
    final current = _at(ch);
    final next = right
        ? list.where((p) => p.startTime.isAfter(_cursor)).firstOrNull
        : list.reversed.where((p) => !p.endTime.isAfter(_cursor)).firstOrNull;
    if (!right &&
        (next == null ||
            current == null ||
            !current.startTime.isAfter(_start))) {
      _inRail = true;
      _rail = 0;
      return;
    }
    if (next == null) return;
    _cursor = next.isLive ? _now : next.startTime;
    if (_cursor.isBefore(_start) ||
        _cursor.difference(_start).inMinutes >= _span - 5) {
      _align();
    }
  }

  void _tune(Channel ch, Program? p) {
    if (p != null &&
        (p.isFuture || p.isPast && (!ch.isCatchup || !p.hasCatchup))) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              p.isFuture
                  ? 'Starts at ${_time.format(p.startTime)}'
                  : 'Catch up is unavailable on this programme.',
            ),
          ),
        );
      return;
    }
    widget.onPlayProgram(ch, p ?? ch.activeProgram);
  }

  Future<void> _pick(bool language) async {
    final choices = language
        ? _service.languages
        : [
            'ALL',
            'HD Channels',
            'SD Channels',
            ..._service.categories.where((s) => s != 'ALL'),
          ];
    final selected = language ? _language : _category;
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: const Color(0xff1d192c),
        child: SizedBox(
          width: 390,
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  language ? 'Language' : 'Category',
                  style: const TextStyle(
                    color: _ink,
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 12),
                Flexible(
                  child: SingleChildScrollView(
                    child: Column(
                      children: [
                        for (final option in choices)
                          TvFocusable(
                            autofocus: option == selected,
                            autoEnsureVisible: true,
                            onPressed: () => Navigator.pop(ctx, option),
                            focusedBackgroundColor: const Color(0xff604694),
                            padding: const EdgeInsets.symmetric(
                              vertical: 11,
                              horizontal: 14,
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    option == 'ALL'
                                        ? (language
                                              ? 'All languages'
                                              : 'All channels')
                                        : option,
                                    style: const TextStyle(
                                      color: _ink,
                                      fontSize: 16,
                                    ),
                                  ),
                                ),
                                if (selected == option)
                                  const Icon(Icons.check, color: _accent),
                              ],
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
    );
    if (!mounted) return;
    if (result != null) {
      setState(() {
        if (language) {
          _language = result;
        } else {
          _category = result;
        }
        _filter();
      });
    }
    _grid.requestFocus();
  }

  void _railAction(int i) {
    if (i < 2) {
      _pick(i == 0);
      return;
    }
    setState(() {
      if (i == 2) {
        _cursor = _now;
        _align();
        _inRail = _channels.isEmpty;
      } else if (i == 3) {
        _cursor = _start.subtract(const Duration(minutes: 30));
        if (_cursor.isBefore(_midnight)) _cursor = _midnight;
        _align();
        _inRail = _channels.isEmpty;
      } else {
        _category = _shortcuts[i - 4];
        _filter();
      }
    });
  }

  KeyEventResult _handle(FocusNode _, KeyEvent e) {
    if (e is KeyUpEvent) return KeyEventResult.ignored;
    final k = e.logicalKey;
    if ([
      LogicalKeyboardKey.select,
      LogicalKeyboardKey.enter,
      LogicalKeyboardKey.numpadEnter,
      LogicalKeyboardKey.gameButtonA,
      LogicalKeyboardKey.space,
    ].contains(k)) {
      if (e is KeyDownEvent) {
        if (_inRail) {
          _railAction(_rail);
        } else if (_channel != null) {
          _tune(_channel!, _at(_channel!));
        }
      }
      return KeyEventResult.handled;
    }
    if (k == LogicalKeyboardKey.arrowUp || k == LogicalKeyboardKey.arrowDown) {
      final d = k == LogicalKeyboardKey.arrowDown ? 1 : -1;
      if (d < 0 && (_inRail ? _rail : _row) == 0) {
        _nav.requestFocus();
      } else {
        setState(() {
          if (_inRail) {
            _rail = (_rail + d).clamp(0, _shortcuts.length + 3);
          } else {
            _vertical(d);
          }
        });
      }
    } else if (k == LogicalKeyboardKey.arrowLeft ||
        k == LogicalKeyboardKey.arrowRight) {
      final right = k == LogicalKeyboardKey.arrowRight;
      setState(() {
        if (_inRail) {
          if (right && _channels.isNotEmpty) _inRail = false;
        } else {
          _horizontal(right);
        }
      });
    } else if (k == LogicalKeyboardKey.pageDown ||
        k == LogicalKeyboardKey.pageUp) {
      setState(
        () => _vertical(k == LogicalKeyboardKey.pageDown ? _rows : -_rows),
      );
    } else {
      return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xff110f1d),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, box) {
            final width = (720 * box.maxWidth / box.maxHeight).clamp(
              1100.0,
              1600.0,
            );
            return Center(
              child: FittedBox(
                child: SizedBox(
                  width: width,
                  height: 720,
                  child: DecoratedBox(
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [Color(0xff211933), Color(0xff110f1d)],
                        stops: [0, .75],
                      ),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(32, 10, 32, 18),
                      child: Column(
                        children: [
                          TvNavBar(
                            currentDestination: TvNavDestination.epgGrid,
                            activeNode: _nav,
                            onDown: () => _grid.requestFocus(),
                            onDestinationSelected: (d) {
                              if (d == TvNavDestination.liveGuide) {
                                widget.onBack();
                              } else if (d == TvNavDestination.epgGrid) {
                                _grid.requestFocus();
                              } else {
                                widget.onNavigate?.call(d);
                              }
                            },
                          ),
                          SizedBox(height: 152, child: _details()),
                          Expanded(
                            child: Focus(
                              focusNode: _grid,
                              autofocus: true,
                              onKeyEvent: _handle,
                              onFocusChange: (_) {
                                if (mounted) setState(() {});
                              },
                              child: Row(
                                children: [
                                  SizedBox(width: 174, child: _filters()),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      children: [
                                        SizedBox(
                                          height: 34,
                                          child: Row(
                                            children: [
                                              SizedBox(
                                                width: 180,
                                                child: Text(
                                                  '${_channels.length} channels',
                                                  style: const TextStyle(
                                                    color: _muted,
                                                    fontWeight: FontWeight.w600,
                                                  ),
                                                ),
                                              ),
                                              Expanded(
                                                child: Row(
                                                  children: [
                                                    for (int i = 0; i < 4; i++)
                                                      Expanded(
                                                        child: Text(
                                                          _time.format(
                                                            _start.add(
                                                              Duration(
                                                                minutes: i * 30,
                                                              ),
                                                            ),
                                                          ),
                                                          style:
                                                              const TextStyle(
                                                                fontSize: 16,
                                                                color: _muted,
                                                                fontWeight:
                                                                    FontWeight
                                                                        .w600,
                                                              ),
                                                        ),
                                                      ),
                                                  ],
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        if (_channels.isEmpty)
                                          const Expanded(
                                            child: Center(
                                              child: Text(
                                                'No channels match these filters',
                                                style: TextStyle(
                                                  color: _muted,
                                                  fontSize: 20,
                                                ),
                                              ),
                                            ),
                                          )
                                        else
                                          for (int i = 0; i < _rows; i++)
                                            Expanded(
                                              child: i + _top < _channels.length
                                                  ? _line(i + _top)
                                                  : const SizedBox(),
                                            ),
                                      ],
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
            );
          },
        ),
      ),
    );
  }

  Widget _details() {
    final ch = _channel;
    if (ch == null) {
      return const Center(
        child: Text(
          'Choose another language or category',
          style: TextStyle(color: _ink, fontSize: 22),
        ),
      );
    }
    final p = _at(ch);
    final art = p?.thumbnailUrl;
    final logo = Center(
      child: TvChannelLogo(channel: ch, height: 68, width: 140),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        children: [
          Container(
            width: 218,
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: _tile,
              borderRadius: BorderRadius.circular(12),
            ),
            child: art == null || art.isEmpty
                ? logo
                : Image.network(
                    art,
                    fit: BoxFit.cover,
                    height: 128,
                    errorBuilder: (_, __, ___) => logo,
                  ),
          ),
          const SizedBox(width: 22),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        p?.title ?? ch.channelName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 27,
                          color: _ink,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    Text(
                      _time.format(_now),
                      style: const TextStyle(fontSize: 18, color: _accent),
                    ),
                  ],
                ),
                const SizedBox(height: 5),
                Text(
                  [
                    ch.channelName,
                    if (p != null)
                      '${_time.format(p.startTime)} – ${_time.format(p.endTime)}',
                    if (p?.episode.isNotEmpty == true) p!.episode,
                  ].join('    •    '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 16, color: _muted),
                ),
                const SizedBox(height: 7),
                Row(
                  children: [
                    for (final tag in [
                      if (p?.isLive == true) 'LIVE',
                      ch.language,
                      ch.category,
                      ch.isHd ? 'HD' : 'SD',
                      if (ch.isFavorite) 'Favorite',
                    ].where((s) => s.isNotEmpty))
                      Container(
                        margin: const EdgeInsets.only(right: 7),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: tag == 'LIVE'
                              ? const Color(0xffa02e55)
                              : const Color(0xff463464),
                          borderRadius: BorderRadius.circular(5),
                        ),
                        child: Text(
                          tag,
                          style: const TextStyle(
                            color: _ink,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                  ],
                ),
                if (p?.synopsis.isNotEmpty == true)
                  Padding(
                    padding: const EdgeInsets.only(top: 7),
                    child: Text(
                      p!.synopsis,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 15, color: _muted),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _filters() {
    final labels = [
      _language == 'ALL' ? 'Language' : _language,
      _category == 'ALL' ? 'Category' : _category,
      'On now',
      'Earlier',
      ..._shortcuts.map((s) => s == 'ALL' ? 'All Channels' : s),
    ];
    return Column(
      children: [
        for (int i = 0; i < labels.length; i++)
          Expanded(
            child: GestureDetector(
              onTap: () => _railAction(i),
              child: Container(
                margin: EdgeInsets.only(bottom: i == 3 ? 9 : 4),
                padding: const EdgeInsets.symmetric(horizontal: 10),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(9),
                  color: _grid.hasFocus && _inRail && _rail == i
                      ? const Color(0xff7456ae)
                      : i >= 4 && _shortcuts[i - 4] == _category
                      ? const Color(0xff403058)
                      : i < 2
                      ? _tile
                      : Colors.transparent,
                ),
                child: Row(
                  children: [
                    if (i == 2 || i == 3)
                      Icon(
                        i == 2 ? Icons.live_tv_rounded : Icons.history,
                        color: _accent,
                        size: 16,
                      ),
                    if (i == 2 || i == 3) const SizedBox(width: 7),
                    Expanded(
                      child: Text(
                        labels[i],
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 15,
                          color:
                              i < 4 ||
                                  _rail == i ||
                                  _shortcuts[i - 4] == _category
                              ? _ink
                              : _muted,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    if (i < 2)
                      const Icon(Icons.expand_more, color: _accent, size: 18),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _line(int index) {
    final ch = _channels[index];
    final focused = index == _row && _grid.hasFocus && !_inRail;
    final shows = _shows(ch);
    return Padding(
      key: ValueKey('guide-row-${ch.channelId}'),
      padding: const EdgeInsets.only(bottom: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          GestureDetector(
            onTap: () => _tune(ch, null),
            child: Container(
              width: 174,
              margin: const EdgeInsets.only(right: 6),
              padding: const EdgeInsets.symmetric(horizontal: 9),
              decoration: BoxDecoration(
                color: focused
                    ? const Color(0xff735b9f)
                    : const Color(0xff3c3353),
                borderRadius: BorderRadius.circular(7),
              ),
              child: Row(
                children: [
                  Expanded(child: TvChannelLogo(channel: ch, height: 35)),
                  const SizedBox(width: 6),
                  Text(
                    '${ch.channelNo}',
                    style: const TextStyle(
                      color: _ink,
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                    ),
                  ),
                ],
              ),
            ),
          ),
          Expanded(
            child: LayoutBuilder(
              builder: (ctx, b) {
                double x(DateTime time) =>
                    time.difference(_start).inSeconds /
                    (_span * 60) *
                    b.maxWidth;
                final visible = shows.where(
                  (p) => x(p.endTime) > 0 && x(p.startTime) < b.maxWidth,
                );
                final marker = x(_now);
                return Stack(
                  fit: StackFit.expand,
                  children: [
                    if (visible.isEmpty)
                      _cell(ch, null, focused)
                    else
                      for (final p in visible)
                        Positioned(
                          left: math.max(0.0, x(p.startTime)),
                          right: math.max(0.0, b.maxWidth - x(p.endTime)),
                          top: 0,
                          bottom: 0,
                          child: _cell(ch, p, focused && p == _at(ch)),
                        ),
                    if (marker >= 0 && marker < b.maxWidth)
                      Positioned(
                        left: marker,
                        top: 0,
                        bottom: 0,
                        width: 1.5,
                        child: const IgnorePointer(
                          child: ColoredBox(color: Color(0xafff658c)),
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _cell(Channel ch, Program? p, bool selected) {
    final title =
        p?.title ??
        (_pending.contains(ch.channelId) ? 'Loading…' : ch.channelName);
    return GestureDetector(
      onTap: () => _tune(ch, p),
      child: Container(
        key: selected ? const ValueKey('guide-selection') : null,
        margin: const EdgeInsets.only(right: 5),
        decoration: BoxDecoration(
          color: selected
              ? _accent
              : p?.isLive == true
              ? const Color(0xff432f65)
              : _tile,
          borderRadius: BorderRadius.circular(7),
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          children: [
            Positioned.fill(
              child: Align(
                alignment: Alignment.centerLeft,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 11),
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 16,
                      color: selected ? const Color(0xff231637) : _ink,
                      fontWeight: selected ? FontWeight.bold : FontWeight.w500,
                    ),
                  ),
                ),
              ),
            ),
            if (p != null && p.isLive)
              Positioned(
                bottom: 0,
                left: 0,
                right: 0,
                child: LinearProgressIndicator(
                  value: p.progressFraction,
                  minHeight: 3,
                  backgroundColor: Colors.transparent,
                  color: const Color(0xffb582ff),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
