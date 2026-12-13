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
        // Its own field, so the idle game behind it never shows through.
        child: GameBackground(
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
                    HomeTab.deck => DeckTab(game: game),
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
  HomeTab.deck => 'Deck',
  HomeTab.companions => 'Companions',
  HomeTab.skills => 'Heroes',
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
      padding: const EdgeInsets.fromLTRB(16, 12, 12, 10),
      child: ValueListenableBuilder(
        valueListenable: game.metaChanged,
        builder: (context, _, _) => Row(
          children: [
            Expanded(
              child: OutlinedText(_tabTitle(tab), size: 26, maxLines: 1),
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

/// A currency pill in the top bar: a coloured badge icon and the amount.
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
        height: 36,
        padding: const EdgeInsets.fromLTRB(3, 0, 14, 0),
        decoration: pillDecoration(),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 26,
              height: 26,
              decoration: BoxDecoration(
                color: color,
                shape: BoxShape.circle,
                border: Border.all(color: Palette.ink, width: 2),
              ),
              child: Icon(icon, color: Colors.white, size: 15),
            ),
            const SizedBox(width: 8),
            Text(text, style: displayStyle(18, outline: 1.4, drop: 1.5)),
          ],
        ),
      ),
    );
  }
}

/// The bottom bar: chunky blue tiles, with Play raised in the middle and
/// red dots where something can be bought.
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
        final deckDot = !meta.deckReady || CardPack.all.any(meta.canBuyPack);
        final skillDot = meta.hero.nodes.any(
          (n) => meta.skillState(n) == SkillState.available,
        );
        // The Road is part of Play.
        final selected = tab == HomeTab.road ? HomeTab.play : tab;
        Widget item(HomeTab t, IconData icon, String label, bool dot) =>
            Expanded(
              flex: t == HomeTab.play ? 5 : 4,
              child: _NavTile(
                icon: icon,
                label: label,
                dot: dot,
                selected: selected == t,
                center: t == HomeTab.play,
                onTap: () => game.openTab(t),
              ),
            );
        // Play is taller than the bar, so it pokes up above it.
        return Stack(
          children: [
            const Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              top: 14,
              child: ColoredBox(color: Palette.panel),
            ),
            SafeArea(
              top: false,
              child: SizedBox(
                height: 88,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    item(HomeTab.armory, Icons.shield, 'Armory', armoryDot),
                    item(HomeTab.inventory, Icons.backpack, 'Items', false),
                    item(HomeTab.play, Icons.play_arrow_rounded, 'Play', false),
                    item(HomeTab.deck, Icons.style_rounded, 'Deck', deckDot),
                    item(
                      HomeTab.companions,
                      Icons.pets,
                      'Allies',
                      companionDot,
                    ),
                    item(
                      HomeTab.skills,
                      Icons.account_tree,
                      'Heroes',
                      skillDot,
                    ),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

/// One tab in the bottom bar.
class _NavTile extends StatelessWidget {
  const _NavTile({
    required this.icon,
    required this.label,
    required this.dot,
    required this.selected,
    required this.center,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool dot;
  final bool selected;

  /// Play: taller, with a round yellow icon.
  final bool center;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final lit = selected;
    final colors = lit
        ? const [Color(0xFF7AD0FF), Color(0xFF3D93F5)]
        : const [Color(0xFF2F5FD8), Color(0xFF2149B4)];
    final iconWidget = center
        ? Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0xFFFFE766), Color(0xFFFFB300)],
              ),
              border: Border.all(color: Palette.ink, width: 3),
            ),
            child: Icon(icon, color: Palette.ink, size: 28),
          )
        : Icon(
            icon,
            size: lit ? 30 : 26,
            color: lit ? Colors.white : const Color(0xFFBFD3FF),
            shadows: outlineShadows(width: 1.6, drop: 2),
          );
    return Semantics(
      button: true,
      selected: selected,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          height: center ? 86 : (lit ? 74 : 70),
          margin: const EdgeInsets.symmetric(horizontal: 1.5),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: center && !lit
                  ? const [Color(0xFF6FC8FF), Color(0xFF2A86F0)]
                  : colors,
            ),
            borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
            border: const Border(
              top: BorderSide(color: Palette.ink, width: 3),
              left: BorderSide(color: Palette.ink, width: 3),
              right: BorderSide(color: Palette.ink, width: 3),
            ),
          ),
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.center,
            children: [
              Column(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  iconWidget,
                  const SizedBox(height: 2),
                  Text(
                    label,
                    maxLines: 1,
                    style: displayStyle(
                      center ? 16 : 13,
                      outline: 1.4,
                      drop: 1.5,
                    ),
                  ),
                  const SizedBox(height: 6),
                ],
              ),
              if (dot)
                const Positioned(top: 4, right: 6, child: CountBadge('')),
            ],
          ),
        ),
      ),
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
        style: TextStyle(fontSize: 14, height: 1.35, color: Palette.textSoft),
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
    return ChunkyButton(
      label: label,
      icon: Icons.home_rounded,
      color: ChunkyColor.blue,
      onPressed: game.goHome,
      height: 52,
      fontSize: 20,
    );
  }
}

/// Picks the way to play at the top of the Play tab: Endless or the
/// Challenge Road. The picked side is a yellow 3D key.
class _ModeSwitch extends StatelessWidget {
  const _ModeSwitch({required this.game, required this.road});

  final TapperGame game;
  final bool road;

  @override
  Widget build(BuildContext context) {
    Widget side(String label, IconData icon, bool picked, HomeTab target) =>
        Expanded(
          child: Semantics(
            button: true,
            selected: picked,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => game.openTab(target),
              child: Container(
                height: 42,
                decoration: picked
                    ? BoxDecoration(
                        borderRadius: BorderRadius.circular(13),
                        border: Border.all(color: Palette.ink, width: 3),
                        gradient: const LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [Color(0xFFFFE766), Color(0xFFFFB300)],
                        ),
                        boxShadow: const [
                          BoxShadow(
                            color: Color(0xFFE58A00),
                            offset: Offset(0, -4),
                            spreadRadius: -3,
                          ),
                        ],
                      )
                    : null,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      icon,
                      size: 20,
                      color: picked
                          ? const Color(0xFF3B1F00)
                          : Palette.textMuted,
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: Fonts.display,
                          fontSize: 17,
                          color: picked
                              ? const Color(0xFF3B1F00)
                              : Palette.textMuted,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
    return Container(
      constraints: const BoxConstraints(maxWidth: 420),
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      padding: const EdgeInsets.all(4),
      decoration: insetDecoration(radius: 18),
      child: Row(
        children: [
          side('Endless', Icons.all_inclusive, !road, HomeTab.play),
          const SizedBox(width: 4),
          side('Challenge Road', Icons.flag, road, HomeTab.road),
        ],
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
              if (meta.engineRefund > 0) ...[
                _RefundNote(
                  meta.engineRefund,
                  text:
                      'Builds now do the fighting: auto attacks, companions, '
                      'Shards and cards are engines, and taps fill Rally. The '
                      'skill trees changed, so you got back '
                      '${meta.engineRefund} Shards for every node you had.',
                ),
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
                          ? Palette.textMuted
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
              const SizedBox(height: 12),
              _LoadoutTile(
                icon: Icons.style_rounded,
                color: const Color(0xFFFF9800),
                title: 'Deck ${meta.deck.length} / ${DeckRules.deckSize}',
                subtitle: meta.deckReady
                    ? '+ ${meta.hero.signature.name} · '
                          '${meta.collection.length} cards collected'
                    : 'Add cards to start a run',
                onTap: () => game.openTab(HomeTab.deck),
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

/// The hero, best stage, runs played, and the big Start run button.
class _RunCard extends StatelessWidget {
  const _RunCard({required this.game});

  final TapperGame game;

  @override
  Widget build(BuildContext context) {
    final meta = game.meta;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        OutlinedText(
          'World ${meta.world}',
          key: const Key('worldTitle'),
          size: 30,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 4),
        Text(
          meta.checkpoint == 0
              ? 'Beat the boss every 20 stages to save a checkpoint.'
              : 'Checkpoint saved at stage ${meta.checkpoint}.',
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 14, color: Palette.textSoft),
        ),
        const SizedBox(height: 6),
        // A smaller hero on short screens keeps Start run in view.
        HeroPortrait(
          hero: meta.hero,
          height: MediaQuery.sizeOf(context).height < 720 ? 110 : 200,
        ),
        const SizedBox(height: 10),
        WorldTrack(meta: meta),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(child: _BigStat('Best stage', '${meta.bestStage}')),
            const SizedBox(width: 10),
            Expanded(child: _BigStat('Runs', '${meta.runs}')),
          ],
        ),
        const SizedBox(height: 16),
        ChunkyButton(
          key: const Key('startRun'),
          label: !meta.deckReady
              ? 'Build your deck'
              : meta.startStage > 1
              ? 'Start at stage ${meta.startStage}'
              : 'Start run',
          icon: meta.deckReady ? Icons.play_arrow_rounded : Icons.style_rounded,
          onPressed: game.startRun,
          height: 70,
          fontSize: meta.deckReady ? 32 : 26,
          radius: 22,
        ),
      ],
    );
  }
}

/// The current World as a 100-stage bar: how far the checkpoint is, the
/// five boss markers, and what the next boss drops (0.27.0).
class WorldTrack extends StatelessWidget {
  const WorldTrack({super.key, required this.meta});

  final MetaProgress meta;

  @override
  Widget build(BuildContext context) {
    const b = Balance.standard;
    final start = b.worldStart(meta.startStage);
    final length = b.worldLength;
    final done = (meta.checkpoint - start + 1).clamp(0, length);
    final nextBoss = start - 1 + ((done ~/ b.bossEvery) + 1) * b.bossEvery;
    final drop = BossDrop.forStage(nextBoss);
    final prize = drop.prizeName;
    return Container(
      key: const Key('worldTrack'),
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
      decoration: cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Text(
                'Stages $start-${start + length - 1}',
                style: const TextStyle(fontSize: 13, color: Palette.textSoft),
              ),
              const Spacer(),
              Text(
                '$done / $length',
                style: const TextStyle(fontSize: 13, color: Palette.textSoft),
              ),
            ],
          ),
          const SizedBox(height: 6),
          SizedBox(
            height: 22,
            child: LayoutBuilder(
              builder: (context, box) {
                final w = box.maxWidth;
                return Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Positioned(
                      left: 0,
                      right: 0,
                      top: 7,
                      height: 8,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(
                          value: done / length,
                          minHeight: 8,
                          color: const Color(0xFF7FE3FF),
                          backgroundColor: Colors.black26,
                        ),
                      ),
                    ),
                    for (var i = 1; i <= length ~/ b.bossEvery; i++)
                      Positioned(
                        left: w * i * b.bossEvery / length - 11,
                        top: 0,
                        child: Icon(
                          i * b.bossEvery <= done
                              ? Icons.flag_rounded
                              : Icons.whatshot_rounded,
                          size: 22,
                          color: i * b.bossEvery <= done
                              ? const Color(0xFF7FE3FF)
                              : const Color(0xFFFF8A65),
                          shadows: kOutline,
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Next boss: stage $nextBoss drops ${drop.shards} Shards'
            '${prize == null ? '' : ' + $prize'}',
            key: const Key('nextDrop'),
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 13),
          ),
        ],
      ),
    );
  }
}

/// The picked hero standing on a soft glow.
class HeroPortrait extends StatelessWidget {
  const HeroPortrait({super.key, required this.hero, this.height = 200});

  final HeroDef hero;
  final double height;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      child: Stack(
        alignment: Alignment.bottomCenter,
        children: [
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  colors: [
                    const Color(0xFF8CDCFF).withValues(alpha: 0.5),
                    const Color(0x008CDCFF),
                  ],
                  radius: 0.6,
                ),
              ),
            ),
          ),
          Positioned(
            bottom: 2,
            child: Container(
              width: height * 0.6,
              height: 14,
              decoration: BoxDecoration(
                color: const Color(0x590E1A5C),
                borderRadius: BorderRadius.circular(height),
              ),
            ),
          ),
          HeroImage(hero: hero, height: height - 6),
        ],
      ),
    );
  }
}

/// A hero's art, cut out on a transparent background. Heroes without their
/// own art yet borrow the knight's, tinted in their color.
class HeroImage extends StatelessWidget {
  const HeroImage({super.key, required this.hero, required this.height});

  final HeroDef hero;
  final double height;

  @override
  Widget build(BuildContext context) {
    final image = Image.asset(
      hero.image,
      height: height,
      fit: BoxFit.contain,
      semanticLabel: 'Your ${hero.name.toLowerCase()}',
    );
    if (!hero.tinted) return image;
    return ColorFiltered(
      colorFilter: ColorFilter.mode(
        Color(hero.color).withValues(alpha: 0.55),
        BlendMode.srcATop,
      ),
      child: image,
    );
  }
}

class _BigStat extends StatelessWidget {
  const _BigStat(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 6),
      decoration: insetDecoration(),
      child: Column(
        children: [
          OutlinedText(value, size: 26),
          Text(
            label,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: Palette.textMuted,
            ),
          ),
        ],
      ),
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
      child: OutlinedText(text, size: 17),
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
    return Container(
      decoration: cardDecoration(),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: color,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Palette.ink, width: 2.5),
                  ),
                  child: Icon(
                    icon,
                    color: Colors.white,
                    size: 22,
                    shadows: outlineShadows(width: 1.2, drop: 1.5),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: displayStyle(16, outline: 1.4, drop: 1.5),
                      ),
                      Text(
                        subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: Palette.textSoft,
                        ),
                      ),
                    ],
                  ),
                ),
                ?trailing,
                const Icon(Icons.chevron_right, color: Palette.textSoft),
              ],
            ),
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
    return Container(
      decoration: cardDecoration(),
      clipBehavior: Clip.antiAlias,
      child: Material(
        type: MaterialType.transparency,
        child: ExpansionTile(
          leading: const Icon(Icons.help_outline, color: Colors.white),
          iconColor: Colors.white,
          collapsedIconColor: Colors.white,
          title: Text(
            'How to play',
            style: displayStyle(18, outline: 1.4, drop: 1.5),
          ),
          shape: const Border(),
          collapsedShape: const Border(),
          childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          expandedCrossAxisAlignment: CrossAxisAlignment.start,
          children: const [
            Text(
              '• Your build fights for you: auto attacks, companions, '
              'coins and cards. Run ends at 0 HP.\n'
              '• Tapping is a bonus: taps fill Rally, which speeds up your '
              'whole build for a few seconds.\n'
              '• Tap goblins, stars and orbs when they pop up.\n'
              '• Cards: tap a glowing one, or switch on AUTO.\n'
              '• A boss waits every 20 stages. Beat it to save a checkpoint: '
              'your next run starts right after it.\n'
              '• After each boss, pick 1 free upgrade. A World is 100 '
              'stages; upgrades reset when a new World begins.\n'
              '• Rest stops (stages 10, 30, 50...) heal you.\n'
              '• Kills bank Shards. Spend them on armor, allies and skills.',
              style: TextStyle(fontSize: 14, height: 1.5),
            ),
          ],
        ),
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
          padding: const EdgeInsets.all(10),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ChunkyIconButton(
                onPressed: game.pauseRun,
                tooltip: 'Pause',
                icon: Icons.pause_rounded,
              ),
              const SizedBox(height: 10),
              // Card auto-play (0.25.0): cards play themselves, so the
              // build can fight hands-free.
              ValueListenableBuilder<int>(
                valueListenable: game.metaChanged,
                builder: (context, _, _) {
                  final on = game.meta.autoPlayCards;
                  return Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      ChunkyIconButton(
                        key: const Key('autoPlayToggle'),
                        onPressed: () => game.setAutoPlayCards(!on),
                        tooltip: on
                            ? 'Cards play themselves (tap to play by hand)'
                            : 'Play cards by hand (tap for auto-play)',
                        icon: on
                            ? Icons.smart_toy_rounded
                            : Icons.back_hand_rounded,
                        color: on ? ChunkyColor.green : ChunkyColor.blue,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        on ? 'AUTO' : 'HAND',
                        style: const TextStyle(
                          fontSize: 12,
                          fontFamily: Fonts.display,
                          shadows: kOutline,
                        ),
                      ),
                    ],
                  );
                },
              ),
            ],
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
            style: TextStyle(
              fontSize: 34,
              fontFamily: Fonts.display,
              shadows: kOutline,
            ),
          ),
          const SizedBox(height: 6),
          if (run != null)
            Text(
              challenge == null
                  ? 'Stage ${run.stage}'
                  : '${challenge.name}, level ${run.stage}',
              style: TextStyle(fontSize: 16, color: Palette.textSoft),
            ),
          const SizedBox(height: 24),
          ChunkyButton(
            label: 'Resume',
            icon: Icons.play_arrow_rounded,
            onPressed: game.resumeRun,
            height: 58,
            fontSize: 24,
          ),
          const SizedBox(height: 12),
          ChunkyButton(
            label: 'Give up',
            icon: Icons.flag_rounded,
            color: ChunkyColor.red,
            onPressed: game.giveUpRun,
            height: 50,
            fontSize: 20,
          ),
          const SizedBox(height: 10),
          Text(
            challenge == null
                ? 'You keep the Shards you earned.'
                : 'Giving up counts as a failed attempt.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13, color: Palette.textSoft),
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

/// Ignores taps for [delay] after it first shows, and fades in over that
/// time (0.23.0). Wraps screens that pop up while the player is tapping
/// the monster (Next stage, shop, run over), so a stray tap can't press a
/// button the player never saw.
class TapGuard extends StatefulWidget {
  const TapGuard({
    super.key,
    required this.child,
    this.delay = const Duration(milliseconds: 600),
  });

  final Widget child;
  final Duration delay;

  @override
  State<TapGuard> createState() => _TapGuardState();
}

class _TapGuardState extends State<TapGuard> {
  bool _armed = false;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer(widget.delay, () {
      if (mounted) setState(() => _armed = true);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      ignoring: !_armed,
      child: AnimatedOpacity(
        opacity: _armed ? 1 : 0.45,
        duration: const Duration(milliseconds: 150),
        child: widget.child,
      ),
    );
  }
}

/// After a kill: the stage is cleared and nothing happens until the
/// player presses Next (0.23.0, replaces moving on by itself).
class StageClearOverlay extends StatelessWidget {
  const StageClearOverlay({super.key, required this.game});

  final TapperGame game;

  @override
  Widget build(BuildContext context) {
    final run = game.run;
    if (run == null) return const SizedBox.shrink();
    final word = game.challenge == null ? 'Stage' : 'Level';
    final next = run.stage + 1;
    final shop = run.nextOpensShop;
    final bossNext = run.balance.isBossStage(next);
    final reward = game.challenge == null ? game.lastBossReward : null;
    final label = shop
        ? 'Pick an upgrade'
        : run.nextIsRestStop
        ? 'Rest stop'
        : bossNext
        ? 'Fight the boss'
        : 'Next ${word.toLowerCase()}';
    // The title sits where the monster was; the button sits below it,
    // away from where the player was tapping, and wakes up after a beat.
    return SafeArea(
      child: Stack(
        children: [
          Align(
            alignment: const Alignment(0, -0.1),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '$word ${run.stage} cleared!',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 30,
                    fontFamily: Fonts.display,
                    shadows: kOutline,
                  ),
                ),
                if (run.clearedWorld)
                  Text(
                    'World cleared! Upgrades reset for the next World.',
                    key: const Key('worldCleared'),
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 16, shadows: kOutline),
                  ),
                if (reward != null) ...[
                  const SizedBox(height: 6),
                  _BossRewardCard(reward),
                ],
                if (run.nextHealsAfterBoss)
                  Text(
                    'Boss down! You rest and heal '
                    '${(run.balance.bossHealFraction * 100).round()}%.',
                    key: const Key('bossHeal'),
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 16, shadows: kOutline),
                  ),
              ],
            ),
          ),
          Align(
            alignment: const Alignment(0, 0.48),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 40),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 320),
                child: TapGuard(
                  delay: const Duration(milliseconds: 700),
                  child: ChunkyButton(
                    key: const Key('nextStage'),
                    label: label,
                    icon: shop
                        ? Icons.auto_awesome_rounded
                        : Icons.arrow_forward_rounded,
                    color: bossNext && !shop
                        ? ChunkyColor.red
                        : ChunkyColor.green,
                    onPressed: game.nextStage,
                    height: 62,
                    fontSize: 24,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// "Checkpoint saved!" and what the boss dropped, opened on the spot.
class _BossRewardCard extends StatelessWidget {
  const _BossRewardCard(this.reward);

  final BossReward reward;

  @override
  Widget build(BuildContext context) {
    final items = [
      for (final d in reward.chest?.drops ?? const <ChestDrop>[])
        d.isNew ? d.armor.name : '${d.armor.name} (+${d.salvage} Shards)',
      for (final p in reward.packs)
        for (final d in p.drops)
          d.isNew ? d.card.name : '${d.card.name} (+${d.salvage} Shards)',
    ];
    final prize = reward.drop.prizeName;
    return Container(
      key: const Key('bossReward'),
      constraints: const BoxConstraints(maxWidth: 320),
      padding: const EdgeInsets.all(12),
      decoration: cardDecoration(),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'Checkpoint saved at stage ${reward.drop.stage}!',
            textAlign: TextAlign.center,
            style: displayStyle(18, outline: 1.4, drop: 1.5),
          ),
          const SizedBox(height: 4),
          Text(
            '+${reward.drop.shards} Shards'
            '${prize == null ? '' : ' and a $prize'}',
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 15, color: Color(0xFF7FE3FF)),
          ),
          if (items.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              items.join(' · '),
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 13, color: Palette.textSoft),
            ),
          ],
        ],
      ),
    );
  }
}
