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
            color: i < filled ? _starColor : Colors.grey[600],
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

class _ChallengeRoadButton extends StatelessWidget {
  const _ChallengeRoadButton({required this.game});

  final TapperGame game;

  @override
  Widget build(BuildContext context) {
    return FilledButton.tonalIcon(
      onPressed: game.openChallengeRoad,
      icon: const Icon(Icons.flag, color: _roadColor),
      style: FilledButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 14),
      ),
      label: ValueListenableBuilder(
        valueListenable: game.metaChanged,
        builder: (context, _, _) => Text(
          'Challenge Road  ★ ${game.meta.totalStars}',
          style: const TextStyle(fontSize: 18),
        ),
      ),
    );
  }
}

/// The list of challenges: stars, modifiers, prizes, and Play.
class ChallengeRoadOverlay extends StatefulWidget {
  const ChallengeRoadOverlay({super.key, required this.game});

  final TapperGame game;

  @override
  State<ChallengeRoadOverlay> createState() => _ChallengeRoadOverlayState();
}

class _ChallengeRoadOverlayState extends State<ChallengeRoadOverlay> {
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
    return ColoredBox(
      color: const Color(0xF2000000),
      child: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 24, 16, 40),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Challenge Road',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 34, fontWeight: FontWeight.w900),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${ChallengeDef.levels} levels each, boss on the last. '
                    'Beat one to open the next. Each is much harder than the '
                    'one before, so gear up between them.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 14, color: Colors.grey[400]),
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
                          fontWeight: FontWeight.w900,
                          color: _starColor,
                        ),
                      ),
                    ],
                  ),
                  Text(
                    next == null
                        ? 'Every star prize claimed!'
                        : 'At ${next.stars} stars: free '
                              '${_chestList(next.chests)}',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 13, color: Colors.grey[400]),
                  ),
                  const SizedBox(height: 8),
                  Center(child: _ShardCount(meta.shards)),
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
                  const SizedBox(height: 8),
                  OutlinedButton(
                    onPressed: game.closeChallengeRoad,
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                    child: const Text('Back', style: TextStyle(fontSize: 16)),
                  ),
                ],
              ),
            ),
          ),
        ),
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
        color: const Color(0xFF263238),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          rule(1, 'Beat the boss on level ${ChallengeDef.levels}.'),
          rule(
            2,
            '...and finish with at least '
            '${(ChallengeDef.hpStarShare * 100).round()}% HP.',
          ),
          rule(
            3,
            '...and fight for ${_clockText(ChallengeDef.parSeconds)} or '
            'less (shop time is free).',
          ),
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
        ? const Color(0xFF546E7A)
        : stars == 3
        ? _starColor
        : c.isGate
        ? _roadColor
        : const Color(0xFF78909C);
    final cleared = stars > 0;
    final threeStars = stars == 3;
    final from = c.stageOffset + 1;
    return Opacity(
      opacity: unlocked ? 1 : 0.5,
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: const Color(0xFF37474F),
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
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      _Stars(stars, size: 18),
                    ],
                  ),
                  Text(
                    'Monsters like stages $from-${from + ChallengeDef.levels - 1}'
                    '${c.isGate ? ' · Gate' : ''}',
                    style: TextStyle(fontSize: 12, color: Colors.grey[400]),
                  ),
                  for (final m in c.modifiers)
                    Text(
                      '${m.label}: ${m.description}',
                      style: const TextStyle(fontSize: 12, color: _roadColor),
                    ),
                  const SizedBox(height: 4),
                  Text(
                    'First clear: ${_chestList(c.firstClearChests)} + '
                    '${c.firstClearShards} Shards${cleared ? ' (claimed)' : ''}',
                    style: TextStyle(
                      fontSize: 12,
                      color: cleared ? Colors.grey[500] : _shardColor,
                      decoration: cleared ? TextDecoration.lineThrough : null,
                    ),
                  ),
                  Text(
                    '3 stars: ${c.threeStarShards} Shards'
                    '${threeStars ? ' (claimed)' : ''}',
                    style: TextStyle(
                      fontSize: 12,
                      color: threeStars ? Colors.grey[500] : _shardColor,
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
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
          ),
        ],
      ),
    );
    return _Panel(
      children: [
        Text(
          outcome.won ? 'Challenge cleared!' : 'Challenge failed',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 30,
            fontWeight: FontWeight.w900,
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
              style: TextStyle(fontSize: 13, color: Colors.grey[400]),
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
            fontWeight: FontWeight.w900,
            color: _shardColor,
          ),
        ),
        if (outcome.firstClear)
          _Stat('First clear prize', '+${c.firstClearShards}'),
        if (outcome.firstThreeStars)
          _Stat('3-star prize', '+${c.threeStarShards}'),
        _Stat('Run payout', '+${outcome.runShards}'),
        for (final m in outcome.milestones)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              '${m.stars} stars reached: ${_chestList(m.chests)}!',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w800,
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
                fontWeight: FontWeight.w800,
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
              padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 16),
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
              padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 14),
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
              padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 16),
            ),
            child: const Text('Try again', style: TextStyle(fontSize: 20)),
          ),
        const SizedBox(height: 12),
        _ChallengeRoadButton(game: game),
        const SizedBox(height: 12),
        _ArmoryButton(game: game),
        const SizedBox(height: 12),
        _CompanionsButton(game: game),
        const SizedBox(height: 12),
        _SkillTreeButton(game: game),
      ],
    );
  }
}
