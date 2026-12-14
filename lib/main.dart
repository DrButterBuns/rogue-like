import 'package:flame/game.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'game/tapper_game.dart';
import 'ui/overlays.dart';
import 'ui/style.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  runApp(const RogueLikeApp());
}

class RogueLikeApp extends StatefulWidget {
  const RogueLikeApp({super.key});

  @override
  State<RogueLikeApp> createState() => RogueLikeAppState();
}

class RogueLikeAppState extends State<RogueLikeApp> {
  final game = TapperGame();

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Roguelike Tapper',
      debugShowCheckedModeBanner: false,
      theme: gameTheme(),
      // The blue field sits behind the (transparent) game and every menu.
      home: Scaffold(body: GameBackground(child: _game())),
    );
  }

  Widget _game() {
    return GameWidget<TapperGame>(
      game: game,
      initialActiveOverlays: const [TapperGame.homeOverlay],
      overlayBuilderMap: {
        TapperGame.homeOverlay: (context, game) => HomeOverlay(game: game),
        TapperGame.runOverOverlay: (context, game) =>
            RunOverOverlay(game: game),
        TapperGame.shopOverlay: (context, game) => ShopOverlay(game: game),
        TapperGame.runControlsOverlay: (context, game) =>
            RunControlsOverlay(game: game),
        TapperGame.pauseOverlay: (context, game) => PauseOverlay(game: game),
        TapperGame.stageClearOverlay: (context, game) =>
            StageClearOverlay(game: game),
        TapperGame.challengeOverOverlay: (context, game) =>
            ChallengeOverOverlay(game: game),
        TapperGame.eggOverlay: (context, game) => EggHatchOverlay(game: game),
      },
    );
  }
}
