import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'tv_focusable.dart';

enum TvNavDestination {
  liveGuide, // For You
  epgGrid, // Digital TV
  catchup, // Catch Up TV
  favorites, // Favorites
  movies, // Retained for category filter navigation
  shows,
  kids,
  music,
  sports,
  search, // Search
  account, // Account & Settings
  auth, // Login
}

class TvNavBar extends StatelessWidget {
  final TvNavDestination currentDestination;
  final ValueChanged<TvNavDestination> onDestinationSelected;
  final VoidCallback? onOpenSearch, onDown;
  final FocusNode? activeNode;
  const TvNavBar({
    super.key,
    required this.currentDestination,
    required this.onDestinationSelected,
    this.onOpenSearch,
    this.activeNode,
    this.onDown,
  });
  static const tabs = {
    TvNavDestination.liveGuide: 'For You',
    TvNavDestination.epgGrid: 'Digital TV',
    TvNavDestination.catchup: 'Catch Up TV',
    TvNavDestination.favorites: 'Favorites',
  };
  @override
  Widget build(BuildContext context) {
    Widget button(TvNavDestination dest, {IconData? icon}) {
      final selected = dest == currentDestination;
      return TvFocusable(
        focusNode: selected ? activeNode : null,
        onPressed: () => dest == TvNavDestination.search && onOpenSearch != null
            ? onOpenSearch!()
            : onDestinationSelected(dest),
        borderRadius: BorderRadius.circular(40),
        focusedBorderColor: Colors.white,
        backgroundColor: selected
            ? Colors.white
            : icon != null
            ? const Color(0xb3303643)
            : Colors.transparent,
        focusedBackgroundColor: selected
            ? Colors.white
            : const Color(0xff4469dd),
        padding: EdgeInsets.symmetric(
          horizontal: icon == null ? 20 : 10,
          vertical: 9,
        ),
        child: icon == null
            ? Text(
                tabs[dest]!,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: selected ? Colors.black : Colors.white,
                ),
              )
            : Icon(icon, color: Colors.white, size: 21),
      );
    }

    return Focus(
      canRequestFocus: false,
      onKeyEvent: (_, e) {
        if (e is KeyDownEvent &&
            e.logicalKey == LogicalKeyboardKey.arrowDown &&
            onDown != null) {
          onDown!();
          return KeyEventResult.handled;
        }
        return KeyEventResult.ignored;
      },
      child: SizedBox(
        height: 58,
        width: double.infinity,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            children: [
              Image.asset(
                'assets/images/jiotv_plus_logo_clean.png',
                height: 40,
              ),
              const SizedBox(width: 42),
              button(TvNavDestination.search, icon: Icons.search_rounded),
              const SizedBox(width: 12),
              Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: const Color(0xc81b1e26),
                  borderRadius: BorderRadius.circular(44),
                ),
                child: Row(children: [for (final t in tabs.keys) button(t)]),
              ),
              const SizedBox(width: 12),
              button(TvNavDestination.account, icon: Icons.settings_outlined),
            ],
          ),
        ),
      ),
    );
  }
}
