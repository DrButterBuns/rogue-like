import 'package:material_ui/material_ui.dart';

import '../game/tapper_game.dart';

/// Shown when the app opens.
class StartOverlay extends StatelessWidget {
  const StartOverlay({super.key, required this.game});

  final TapperGame game;

  @override
  Widget build(BuildContext context) {
    return _Panel(
      children: [
        const Text(
          'Roguelike Tapper',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 34, fontWeight: FontWeight.w900),
        ),
        const SizedBox(height: 12),
        const Text(
          'Tap the monster as fast as you can.\n'
          'Kill it before the timer runs out.\n'
          'Every 5th stage is a boss.',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 16, height: 1.4),
        ),
        const SizedBox(height: 28),
        FilledButton(
          onPressed: game.startRun,
          style: FilledButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 16),
          ),
          child: const Text('Start run', style: TextStyle(fontSize: 20)),
        ),
      ],
    );
  }
}

/// Shown when the timer beats the player.
class RunOverOverlay extends StatelessWidget {
  const RunOverOverlay({super.key, required this.game});

  final TapperGame game;

  @override
  Widget build(BuildContext context) {
    final run = game.run!;
    final newBest = run.stage >= game.bestStage;
    return _Panel(
      children: [
        const Text(
          'Run over',
          style: TextStyle(fontSize: 36, fontWeight: FontWeight.w900),
        ),
        const SizedBox(height: 8),
        Text(
          'You reached stage ${run.stage}',
          style: const TextStyle(fontSize: 20),
        ),
        if (newBest && run.stage > 1)
          const Padding(
            padding: EdgeInsets.only(top: 6),
            child: Text(
              'New best!',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: Color(0xFFFFD54F),
              ),
            ),
          ),
        const SizedBox(height: 20),
        _Stat('Monsters killed', '${run.kills}'),
        _Stat('Taps', '${run.taps}'),
        _Stat('Damage dealt', '${run.totalDamage}'),
        _Stat('Best stage', '${game.bestStage}'),
        const SizedBox(height: 28),
        FilledButton(
          onPressed: game.startRun,
          style: FilledButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 16),
          ),
          child: const Text('Try again', style: TextStyle(fontSize: 20)),
        ),
      ],
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(fontSize: 16)),
          Text(
            value,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
          ),
        ],
      ),
    );
  }
}

class _Panel extends StatelessWidget {
  const _Panel({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: const Color(0xCC000000),
      child: Center(
        child: Container(
          margin: const EdgeInsets.all(24),
          padding: const EdgeInsets.all(28),
          constraints: const BoxConstraints(maxWidth: 360),
          decoration: BoxDecoration(
            color: const Color(0xFF37474F),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Column(mainAxisSize: MainAxisSize.min, children: children),
        ),
      ),
    );
  }
}
