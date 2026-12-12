part of 'overlays.dart';

/// The main menu: a top bar with the tab's name and the Shards balance,
/// the tab's page, and a bottom navigation bar.
///
/// Play sits in the middle of the bar (the thumb's resting spot), with
/// the gear tabs (Armory, Inventory) on the left and Companions and Skills
/// on the right. Challenge Road is a mode inside Play (0.16.0), so it has
/// no button of its own.
class HomeOverlay extends StatelessWidget {
  const HomeOverlay({super.key, required this.game});

  final TapperGame game;

  static const background = Color(0xFF1B2328);

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder(
      valueListenable: game.homeTab,
      builder: (context, tab, _) => PopScope(
        // System back on another tab goes to Play before leaving the app.
        canPop: tab == HomeTab.play,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) game.openTab(HomeTab.play);
        },
        child: ColoredBox(
          color: background,
          child: Column(
            children: [
              SafeArea(
                bottom: false,
                child: _TopBar(game: game, tab: tab),
              ),
              // Endless or Road: pinned, so it stays put while the page
              // scrolls.
              if (tab == HomeTab.play || tab == HomeTab.road)
                _ModeSwitch(game: game, road: tab == HomeTab.road),
              Expanded(
                child: KeyedSubtree(
                  key: ValueKey(tab),
                  child: switch (tab) {
                    HomeTab.play => PlayTab(game: game),
                    HomeTab.armory => ArmoryTab(game: game),
                    HomeTab.inventory => InventoryTab(game: game),
                    HomeTab.companions => CompanionsTab(game: game),
                    HomeTab.skills => SkillsTab(game: game),
                    HomeTab.road => RoadTab(game: game),
                  },
                ),
              ),
              _BottomNav(game: game, tab: tab),
            ],
          ),
        ),
      ),
    );
  }
}

String _tabTitle(HomeTab tab) => switch (tab) {
  HomeTab.play => 'Roguelike Tapper',
  HomeTab.armory => 'Armory',
  HomeTab.inventory => 'Inventory',
  HomeTab.companions => 'Companions',
  HomeTab.skills => 'Skill Tree',
  HomeTab.road => 'Challenge Road',
};

/// Tab title on the left, currencies on the right. Always visible, so
/// the Shards balance never has to be repeated inside a page.
class _TopBar extends StatelessWidget {
  const _TopBar({required this.game, required this.tab});

  final TapperGame game;
  final HomeTab tab;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 12, 8),
      child: ValueListenableBuilder(
        valueListenable: game.metaChanged,
        builder: (context, _, _) => Row(
          children: [
            Expanded(
              child: Text(
                _tabTitle(tab),
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
            if (tab == HomeTab.road) ...[
              _Chip(
                icon: Icons.star,
                color: _starColor,
                text: '${game.meta.totalStars}',
                semantics: '${game.meta.totalStars} stars',
              ),
              const SizedBox(width: 8),
            ],
            _Chip(
              key: const Key('shards'),
              icon: Icons.diamond,
              color: _shardColor,
              text: '${game.meta.shards}',
              semantics: '${game.meta.shards} Shards',
            ),
          ],
        ),
      ),
    );
  }
}

/// A currency pill in the top bar.
class _Chip extends StatelessWidget {
  const _Chip({
    super.key,
    required this.icon,
    required this.color,
    required this.text,
    required this.semantics,
  });

  final IconData icon;
  final Color color;
  final String text;
  final String semantics;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: semantics,
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.fromLTRB(10, 6, 14, 6),
        decoration: BoxDecoration(
          color: const Color(0xFF263238),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: color.withValues(alpha: 0.35)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: color, size: 18),
            const SizedBox(width: 6),
            Text(
              text,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The tabs in the bottom bar, left to right.
const _navTabs = [
  HomeTab.armory,
  HomeTab.inventory,
  HomeTab.play,
  HomeTab.companions,
  HomeTab.skills,
];

class _BottomNav extends StatelessWidget {
  const _BottomNav({required this.game, required this.tab});

  final TapperGame game;
  final HomeTab tab;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder(
      valueListenable: game.metaChanged,
      builder: (context, _, _) {
        final meta = game.meta;
        // A dot means "you can afford something here".
        final armoryDot = ChestCatalog.all.any(meta.canBuyChest);
        final companionDot = CompanionCatalog.all.any(meta.canBuyCompanion);
        final skillDot = SkillCatalog.all.any(
          (n) => meta.skillState(n) == SkillState.available,
        );
        Widget icon(IconData data, bool dot) =>
            Badge(isLabelVisible: dot, smallSize: 8, child: Icon(data));
        return NavigationBar(
          // The Road is part of Play.
          selectedIndex: _navTabs.indexOf(
            tab == HomeTab.road ? HomeTab.play : tab,
          ),
          onDestinationSelected: (i) => game.openTab(_navTabs[i]),
          height: 68,
          backgroundColor: const Color(0xFF232D33),
          labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
          destinations: [
            NavigationDestination(
              icon: icon(Icons.shield_outlined, armoryDot),
              selectedIcon: icon(Icons.shield, armoryDot),
              label: 'Armory',
            ),
            const NavigationDestination(
              icon: Icon(Icons.backpack_outlined),
              selectedIcon: Icon(Icons.backpack),
              label: 'Inventory',
            ),
            const NavigationDestination(
              icon: Icon(Icons.play_circle_outline, size: 30),
              selectedIcon: Icon(Icons.play_circle, size: 30),
              label: 'Play',
            ),
            NavigationDestination(
              icon: icon(Icons.pets_outlined, companionDot),
              selectedIcon: icon(Icons.pets, companionDot),
              label: 'Allies',
              tooltip: 'Companions',
            ),
            NavigationDestination(
              icon: icon(Icons.account_tree_outlined, skillDot),
              selectedIcon: icon(Icons.account_tree, skillDot),
              label: 'Skills',
            ),
          ],
        );
      },
    );
  }
}

/// A tab's scrolling page: pinned to the top, at most 420 wide.
class _TabPage extends StatelessWidget {
  const _TabPage({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.topCenter,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: child,
        ),
      ),
    );
  }
}

/// The one-line explainer at the top of a tab.
class _TabIntro extends StatelessWidget {
  const _TabIntro(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Text(
        text,
        style: TextStyle(fontSize: 14, height: 1.35, color: Colors.grey[400]),
      ),
    );
  }
}

/// Leaves a result screen for the main menu.
class _HomeButton extends StatelessWidget {
  const _HomeButton({required this.game, this.label = 'Home'});

  final TapperGame game;
  final String label;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton.icon(
      onPressed: game.goHome,
      icon: const Icon(Icons.home_outlined),
      style: OutlinedButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 14),
      ),
      label: Text(label, style: const TextStyle(fontSize: 18)),
    );
  }
}

/// Picks the way to play at the top of the Play tab: Endless or the
/// Challenge Road.
class _ModeSwitch extends StatelessWidget {
  const _ModeSwitch({required this.game, required this.road});

  final TapperGame game;
  final bool road;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(maxWidth: 420),
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: SegmentedButton<bool>(
        segments: const [
          ButtonSegment(
            value: false,
            icon: Icon(Icons.all_inclusive),
            label: Text('Endless'),
          ),
          ButtonSegment(
            value: true,
            icon: Icon(Icons.flag),
            label: Text('Challenge Road'),
          ),
        ],
        selected: {road},
        showSelectedIcon: false,
        onSelectionChanged: (s) =>
            game.openTab(s.first ? HomeTab.road : HomeTab.play),
      ),
    );
  }
}

/// The Play tab: start a run, see your loadout, jump to the road.
class PlayTab extends StatelessWidget {
  const PlayTab({super.key, required this.game});

  final TapperGame game;

  @override
  Widget build(BuildContext context) {
    return _TabPage(
      child: ValueListenableBuilder(
        valueListenable: game.metaChanged,
        builder: (context, _, _) {
          final meta = game.meta;
          final active = meta.activeCompanion;
          final worn = ArmorSlot.values
              .where((s) => meta.equippedIn(s) != null)
              .length;
          final nextChallenge = ChallengeCatalog.all.lastWhere(
            meta.challengeUnlocked,
          );
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (meta.upgradeRefund > 0) ...[
                _RefundNote(meta.upgradeRefund),
                const SizedBox(height: 12),
              ],
              _RunCard(game: game),
              const SizedBox(height: 20),
              const _SmallHeading('Loadout'),
              Row(
                children: [
                  Expanded(
                    child: _LoadoutTile(
                      icon: Icons.pets,
                      color: active == null
                          ? Colors.grey[500]!
                          : companionColor(active.role),
                      title: active?.name ?? 'No companion',
                      subtitle: active == null
                          ? 'Pick one'
                          : 'Level ${meta.companionLevel(active)}',
                      onTap: () => game.openTab(HomeTab.companions),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _LoadoutTile(
                      icon: Icons.shield,
                      color: _shardColor,
                      title: 'Armor',
                      subtitle: '$worn / ${ArmorSlot.values.length} worn',
                      onTap: () => game.openTab(HomeTab.inventory),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              const _SmallHeading('Or try the Challenge Road'),
              _LoadoutTile(
                icon: Icons.flag,
                color: _roadColor,
                title: '${nextChallenge.number}. ${nextChallenge.name}',
                subtitle:
                    '${ChallengeDef.levels} monsters · ${meta.totalStars} / '
                    '${ChallengeCatalog.maxStars} stars',
                trailing: _Stars(meta.challengeStars(nextChallenge)),
                onTap: () => game.openTab(HomeTab.road),
              ),
              const SizedBox(height: 20),
              const _HowToPlay(),
              const SizedBox(height: 16),
              Text(
                versionLabel,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 11, color: Color(0x80FFFFFF)),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Best stage, runs played, and the big Start run button.
class _RunCard extends StatelessWidget {
  const _RunCard({required this.game});

  final TapperGame game;

  @override
  Widget build(BuildContext context) {
    final meta = game.meta;
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: const Color(0xFF2C3A42),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFF3D4F59)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Endless run',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 4),
          Text(
            'Fight as deep as you can. Every run earns Shards.',
            style: TextStyle(fontSize: 14, color: Colors.grey[400]),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(child: _BigStat('Best stage', '${meta.bestStage}')),
              Expanded(child: _BigStat('Runs', '${meta.runs}')),
            ],
          ),
          const SizedBox(height: 18),
          FilledButton.icon(
            onPressed: game.startRun,
            icon: const Icon(Icons.play_arrow, size: 28),
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(60),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
            label: const Text(
              'Start run',
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
            ),
          ),
        ],
      ),
    );
  }
}

class _BigStat extends StatelessWidget {
  const _BigStat(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          value,
          style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w900),
        ),
        Text(label, style: TextStyle(fontSize: 13, color: Colors.grey[400])),
      ],
    );
  }
}

class _SmallHeading extends StatelessWidget {
  const _SmallHeading(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 8),
      child: Text(
        text.toUpperCase(),
        style: TextStyle(
          fontSize: 12,
          letterSpacing: 1.2,
          fontWeight: FontWeight.w800,
          color: Colors.grey[500],
        ),
      ),
    );
  }
}

/// A tappable summary card that jumps to another tab.
class _LoadoutTile extends StatelessWidget {
  const _LoadoutTile({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.trailing,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: const Color(0xFF263238),
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Icon(icon, color: color, size: 26),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 13, color: Colors.grey[400]),
                    ),
                  ],
                ),
              ),
              ?trailing,
              Icon(Icons.chevron_right, color: Colors.grey[600]),
            ],
          ),
        ),
      ),
    );
  }
}

/// The rules, folded away once you know them.
class _HowToPlay extends StatelessWidget {
  const _HowToPlay();

  @override
  Widget build(BuildContext context) {
    return Material(
      color: const Color(0xFF263238),
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: ExpansionTile(
        leading: const Icon(Icons.help_outline),
        title: const Text(
          'How to play',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        shape: const Border(),
        collapsedShape: const Border(),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        expandedCrossAxisAlignment: CrossAxisAlignment.start,
        children: const [
          Text(
            '• Tap the monster as fast as you can. It hits back, and the '
            'run ends when your HP runs out.\n'
            '• Stages ending in 5 are rest stops. Every 10th stage is a '
            'boss. A shop opens after both.\n'
            '• Monsters have tricks (shells, stings, healing, splitting, '
            'stealing): the line under the stage name says what.\n'
            '• Bosses use special attacks. Read the yellow prompt: stop '
            'tapping, tap fast, tap the weak spot or break the shield.\n'
            '• Build a deck of 6 cards in the shop (choose well).\n'
            '• Shops also sell one special ability. Tapping charges it; '
            'tap its button (bottom right) when it says TAP!\n'
            '• Every run earns Shards. Spend them on armor, companions '
            'and skills to go deeper next time.\n'
            '• Pause any time with the button at the top right.',
            style: TextStyle(fontSize: 14, height: 1.5),
          ),
        ],
      ),
    );
  }
}

/// The pause button, top right over the fight.
class RunControlsOverlay extends StatelessWidget {
  const RunControlsOverlay({super.key, required this.game});

  final TapperGame game;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Align(
        alignment: Alignment.topRight,
        child: Padding(
          padding: const EdgeInsets.all(6),
          child: IconButton.filledTonal(
            onPressed: game.pauseRun,
            tooltip: 'Pause',
            icon: const Icon(Icons.pause),
          ),
        ),
      ),
    );
  }
}

/// The pause menu: carry on, or give up and bank the Shards.
class PauseOverlay extends StatelessWidget {
  const PauseOverlay({super.key, required this.game});

  final TapperGame game;

  @override
  Widget build(BuildContext context) {
    final run = game.run;
    final challenge = game.challenge;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) game.resumeRun();
      },
      child: _Panel(
        children: [
          const Text(
            'Paused',
            style: TextStyle(fontSize: 34, fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 6),
          if (run != null)
            Text(
              challenge == null
                  ? 'Stage ${run.stage}'
                  : '${challenge.name}, level ${run.stage}',
              style: TextStyle(fontSize: 16, color: Colors.grey[400]),
            ),
          const SizedBox(height: 24),
          FilledButton.icon(
            onPressed: game.resumeRun,
            icon: const Icon(Icons.play_arrow),
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(56),
            ),
            label: const Text('Resume', style: TextStyle(fontSize: 20)),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: game.giveUpRun,
            icon: const Icon(Icons.flag_outlined),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(52),
              foregroundColor: const Color(0xFFFF8A80),
            ),
            label: const Text('Give up', style: TextStyle(fontSize: 18)),
          ),
          const SizedBox(height: 10),
          Text(
            challenge == null
                ? 'Giving up ends the run. You keep the Shards for the '
                      'stage you reached.'
                : 'Giving up counts as a failed attempt.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13, color: Colors.grey[400]),
          ),
          const SizedBox(height: 16),
          Text(
            versionLabel,
            style: const TextStyle(fontSize: 11, color: Color(0x80FFFFFF)),
          ),
        ],
      ),
    );
  }
}
