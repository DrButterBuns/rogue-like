import 'package:flame/game.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'game/tapper_game.dart';
import 'ui/overlays.dart';
import 'version.dart';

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
      theme: ThemeData(
        brightness: Brightness.dark,
        colorSchemeSeed: const Color(0xFF7E57C2),
      ),
      home: Scaffold(
        body: Stack(
          children: [
            Positioned.fill(child: _game()),
            // Build label, bottom left, above every screen.
            Positioned(
              left: 0,
              bottom: 0,
              child: SafeArea(
                child: IgnorePointer(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(8, 0, 8, 6),
                    child: Text(
                      versionLabel,
                      style: const TextStyle(
                        fontSize: 11,
                        color: Color(0x99FFFFFF),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _game() {
    return GameWidget<TapperGame>(
      game: game,
      initialActiveOverlays: const [TapperGame.startOverlay],
      overlayBuilderMap: {
        TapperGame.startOverlay: (context, game) => StartOverlay(game: game),
        TapperGame.runOverOverlay: (context, game) =>
            RunOverOverlay(game: game),
        TapperGame.shopOverlay: (context, game) => ShopOverlay(game: game),
        TapperGame.armoryOverlay: (context, game) => ArmoryOverlay(game: game),
        TapperGame.companionsOverlay: (context, game) =>
            CompanionsOverlay(game: game),
        TapperGame.skillTreeOverlay: (context, game) =>
            SkillTreeOverlay(game: game),
        TapperGame.challengeRoadOverlay: (context, game) =>
            ChallengeRoadOverlay(game: game),
        TapperGame.challengeOverOverlay: (context, game) =>
            ChallengeOverOverlay(game: game),
      },
    );
  }
}
