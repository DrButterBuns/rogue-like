part of 'overlays.dart';

const _starColor = Color(0xFFFFD54F);
const _roadColor = Color(0xFFFF8A65);

/// Three stars, [filled] of them lit.
class _Stars extends StatelessWidget {
  const _Stars(this.filled, {this.size = 22});

  final int filled;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < 3; i++)
          Icon(
            i < filled ? Icons.star : Icons.star_border,
            color: i < filled ? _starColor : Palette.textMuted,
            size: size,
          ),
      ],
    );
  }
}

String _clockText(num seconds) {
  final s = seconds.floor();
  return '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';
}

String _chestList(List<ChestDef> chests) {
  final counts = <ChestDef, int>{};
  for (final c in chests) {
    counts[c] = (counts[c] ?? 0) + 1;
  }
  return [
    for (final e in counts.entries)
      e.value > 1 ? '${e.value} ${e.key.name}s' : e.key.name,
  ].join(' + ');
}

/// The list of challenges: stars, modifiers, prizes, and Play.
class RoadTab extends StatefulWidget {
  const RoadTab({super.key, required this.game});

  final TapperGame game;

  @override
  State<RoadTab> createState() => _RoadTabState();
}

class _RoadTabState extends State<RoadTab> {
  /// The furthest open challenge, scrolled into view on open.
  final _current = GlobalKey();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ctx = _current.currentContext;
      if (ctx != null && ctx.mounted) {
        Scrollable.ensureVisible(ctx, alignment: 0.3);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final game = widget.game;
    final meta = game.meta;
    final total = meta.totalStars;
    final next = ChallengeCatalog.nextMilestone(total);
    final current = ChallengeCatalog.all.lastWhere(meta.challengeUnlocked);
    return _TabPage(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 4),
          Text(
            '${ChallengeDef.levels} monsters each. Beat one to open the '
            'next. Shards only for a first clear and first 3 stars.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 14, color: Palette.textSoft),
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.star, color: _starColor, size: 26),
              const SizedBox(width: 4),
              Text(
                '$total / ${ChallengeCatalog.maxStars} stars',
                style: const TextStyle(
                  fontSize: 22,
                  fontFamily: Fonts.display,
                  shadows: kOutline,
                  color: _starColor,
                ),
              ),
            ],
          ),
          Text(
            next == null
                ? 'Every star prize claimed!'
                : 'At ${next.stars} stars: free '
                      '${_chestList(next.chests)}'
                      '${next.potions > 0 ? ' + Energy Potion' : ''}',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13, color: Palette.textSoft),
          ),
          const SizedBox(height: 12),
          const _StarRules(),
          const SizedBox(height: 12),
          for (final c in ChallengeCatalog.all)
            _ChallengeTile(
              key: c == current ? _current : null,
              challenge: c,
              stars: meta.challengeStars(c),
              unlocked: meta.challengeUnlocked(c),
              onPlay: () => game.startChallenge(c),
            ),
        ],
      ),
    );
  }
}

class _StarRules extends StatelessWidget {
  const _StarRules();

  @override
  Widget build(BuildContext context) {
    Widget rule(int n, String text) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          _Stars(n, size: 16),
          const SizedBox(width: 8),
          Expanded(child: Text(text, style: const TextStyle(fontSize: 13))),
        ],
      ),
    );
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFF1E3A9E),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          rule(1, 'Beat all ${ChallengeDef.levels} monsters.'),
          rule(
            2,
            '...and finish with at least '
            '${(ChallengeDef.hpStarShare * 100).round()}% HP.',
          ),
          rule(3, '...in ${_clockText(ChallengeDef.parSeconds)} or less.'),
        ],
      ),
    );
  }
}

class _ChallengeTile extends StatelessWidget {
  const _ChallengeTile({
    super.key,
    required this.challenge,
    required this.stars,
    required this.unlocked,
    required this.onPlay,
  });

  final ChallengeDef challenge;
  final int stars;
  final bool unlocked;
  final VoidCallback onPlay;

  @override
  Widget build(BuildContext context) {
    final c = challenge;
    final border = !unlocked
        ? const Color(0xFF1B2560)
        : stars == 3
        ? _starColor
        : c.isGate
        ? _roadColor
        : const Color(0xFF1B2560);
    final cleared = stars > 0;
    final threeStars = stars == 3;
    final from = c.stageOffset + 1;
    final potionText = c.firstClearPotions > 0
        ? ' + ${c.firstClearPotions} Energy Potion'
        : '';
    return Opacity(
      opacity: unlocked ? 1 : 0.5,
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: const Color(0xFF2A4BC4),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: border, width: 2),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${c.number}. ${c.name}',
                          style: const TextStyle(
                            fontSize: 18,
                            fontFamily: Fonts.display,
                          ),
                        ),
                      ),
                      _Stars(stars, size: 18),
                    ],
                  ),
                  Text(
                    '${ChallengeDef.levels} monsters like stages '
                    '$from-${c.toughestStage}${c.isGate ? ' · Gate' : ''}',
                    style: TextStyle(fontSize: 12, color: Palette.textSoft),
                  ),
                  for (final m in c.modifiers)
                    Text(
                      '${m.label}: ${m.description}',
                      style: const TextStyle(fontSize: 12, color: _roadColor),
                    ),
                  const SizedBox(height: 4),
                  Text(
                    'First clear: ${_chestList(c.firstClearChests)} + '
                    '${c.firstClearShards} Shards$potionText + a new card'
                    '${cleared ? ' (claimed)' : ''}',
                    style: TextStyle(
                      fontSize: 12,
                      color: cleared ? Palette.textMuted : _shardColor,
                      decoration: cleared ? TextDecoration.lineThrough : null,
                    ),
                  ),
                  Text(
                    '3 stars: ${c.threeStarShards} Shards'
                    '${threeStars ? ' (claimed)' : ''}',
                    style: TextStyle(
                      fontSize: 12,
                      color: threeStars ? Palette.textMuted : _shardColor,
                      decoration: threeStars
                          ? TextDecoration.lineThrough
                          : null,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            SizedBox(
              width: 72,
              height: 48,
              child: unlocked
                  ? FilledButton(
                      onPressed: onPlay,
                      style: FilledButton.styleFrom(padding: EdgeInsets.zero),
                      child: Text(
                        cleared ? 'Replay' : 'Play',
                        style: const TextStyle(fontSize: 15),
                      ),
                    )
                  : const Icon(Icons.lock, color: Color(0xFF90A4AE)),
            ),
          ],
        ),
      ),
    );
  }
}

/// Shown when a challenge attempt ends, won or lost.
class ChallengeOverOverlay extends StatelessWidget {
  const ChallengeOverOverlay({super.key, required this.game});

  final TapperGame game;

  @override
  Widget build(BuildContext context) {
    final run = game.run!;
    final outcome = game.lastChallenge!;
    final c = outcome.challenge;
    final hpShare = run.hp / run.playerMaxHp;
    final hpOk = hpShare >= ChallengeDef.hpStarShare;
    final timeOk = run.fightSeconds <= ChallengeDef.parSeconds;
    final next = ChallengeCatalog.byNumber(c.number + 1);
    final canNext =
        outcome.won && next != null && game.meta.challengeUnlocked(next);
    Widget check(String label, String value, bool ok) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Icon(
            ok ? Icons.check_circle : Icons.cancel,
            size: 18,
            color: ok ? const Color(0xFF81C784) : const Color(0xFFFF8A80),
          ),
          const SizedBox(width: 8),
          Expanded(child: Text(label, style: const TextStyle(fontSize: 15))),
          Text(
            value,
            style: const TextStyle(fontSize: 15, fontFamily: Fonts.display),
          ),
        ],
      ),
    );
    return TapGuard(
      child: _Panel(
        children: [
          Text(
            outcome.won ? 'Challenge cleared!' : 'Challenge failed',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 30,
              fontFamily: Fonts.display,
              shadows: kOutline,
              color: outcome.won ? _starColor : const Color(0xFFFF8A80),
            ),
          ),
          Text(
            '${c.number}. ${c.name}',
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 10),
          _Stars(outcome.stars, size: 40),
          if (!outcome.won)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                'You fell on level ${run.stage} of ${ChallengeDef.levels}',
                style: const TextStyle(fontSize: 16),
              ),
            ),
          if (outcome.bestStars > outcome.stars)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                'Your best: ${outcome.bestStars} stars',
                style: TextStyle(fontSize: 13, color: Palette.textSoft),
              ),
            ),
          const SizedBox(height: 12),
          check('Beat the boss', outcome.won ? 'Yes' : 'No', outcome.won),
          check(
            'HP left (${(ChallengeDef.hpStarShare * 100).round()}%+)',
            '${(hpShare * 100).round()}%',
            outcome.won && hpOk,
          ),
          check(
            'Fight time (par ${_clockText(ChallengeDef.parSeconds)})',
            _clockText(run.fightSeconds),
            outcome.won && timeOk,
          ),
          const SizedBox(height: 12),
          Text(
            '+${outcome.totalShards} Shards',
            style: const TextStyle(
              fontSize: 24,
              fontFamily: Fonts.display,
              shadows: kOutline,
              color: _shardColor,
            ),
          ),
          if (outcome.firstClear)
            _Stat('First clear prize', '+${c.firstClearShards}'),
          if (outcome.card case final card?) _Stat('New card', card.name),
          if (outcome.prizePotions > 0)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                '+${outcome.prizePotions} Energy Potion! (in your Inventory)',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 15,
                  fontFamily: Fonts.display,
                  color: armorColor(ItemCatalog.energyPotion.rarity),
                ),
              ),
            ),
          if (outcome.firstThreeStars)
            _Stat('3-star prize', '+${c.threeStarShards}'),
          if (!outcome.firstClear && !outcome.firstThreeStars)
            Text(
              'Replays pay no Shards.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: Palette.textSoft),
            ),
          for (final m in outcome.milestones)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                '${m.stars} stars reached: ${_chestList(m.chests)}'
                '${m.potions > 0 ? ' + Energy Potion' : ''}!',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 15,
                  fontFamily: Fonts.display,
                  color: _starColor,
                ),
              ),
            ),
          for (final f in game.lastRunFound)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                '${f.name} joined you!',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 16,
                  fontFamily: Fonts.display,
                  color: companionColor(f.role),
                ),
              ),
            ),
          if (outcome.openings.isNotEmpty) const SizedBox(height: 10),
          for (final o in outcome.openings) _OpeningCard(o),
          const SizedBox(height: 16),
          if (canNext)
            FilledButton(
              onPressed: () => game.startChallenge(next),
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(
                  horizontal: 28,
                  vertical: 16,
                ),
              ),
              child: Text(
                'Next: ${next.name}',
                style: const TextStyle(fontSize: 18),
              ),
            ),
          if (canNext) const SizedBox(height: 12),
          if (canNext)
            OutlinedButton(
              onPressed: game.retryChallenge,
              style: OutlinedButton.styleFrom(
                padding: const EdgeInsets.symmetric(
                  horizontal: 28,
                  vertical: 14,
                ),
              ),
              child: Text(
                outcome.bestStars < 3 ? 'Replay for stars' : 'Play again',
                style: const TextStyle(fontSize: 18),
              ),
            )
          else
            FilledButton(
              onPressed: game.retryChallenge,
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(
                  horizontal: 28,
                  vertical: 16,
                ),
              ),
              child: const Text('Try again', style: TextStyle(fontSize: 20)),
            ),
          const SizedBox(height: 12),
          _HomeButton(game: game, label: 'Back to the road'),
        ],
      ),
    );
  }
}
