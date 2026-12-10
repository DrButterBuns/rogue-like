# Rogue Like (working title: Roguelike Tapper)

A roguelike tapper for phones, built with Flutter and the Flame game engine.

## Milestone 1: first playable prototype

- Tap the monster to hit it. Every tap shows a floating damage number; about 1 in 10 taps is a yellow critical hit for double damage.
- Kill the monster before the stage timer runs out to move to the next stage. Each stage's monster has 18% more HP.
- Every 5th stage is a boss (red, horned, 2.5x HP, 20 seconds instead of 10).
- When the timer hits zero the run is over. The run-over screen shows the stage you reached, kills, taps, damage and your best stage this session.

No shops, cards or upgrades yet, and all art is drawn with shapes in code.

All the tuning numbers are in `lib/logic/balance.dart`, so balance changes are one-line edits.

## Run it on your phone (from the iMac)

You do this setup once.

1. **Install Flutter.** The easiest way is Homebrew: `brew install --cask flutter`. Without Homebrew, follow https://docs.flutter.dev/get-started/install/macos. Then run `flutter doctor` in Terminal and fix what it lists for the platform you want (iOS or Android). This project was built with Flutter 3.50.
2. **Get the code.** `git clone https://github.com/DrButterBuns/rogue-like.git`, then `cd rogue-like`, then `flutter pub get`.

### iPhone

1. Install Xcode from the Mac App Store, open it once, and let it install its extra components. Run `sudo gem install cocoapods` (or `brew install cocoapods`).
2. Open `ios/Runner.xcworkspace` in Xcode. Click **Runner** in the left panel, go to **Signing & Capabilities**, and pick your Apple ID under **Team** (a free Apple ID works). If it complains about the bundle identifier, change it to something unique like `com.yourname.roguelike`.
3. Plug in the iPhone with a cable, unlock it, and tap **Trust**. On the phone turn on **Settings > Privacy & Security > Developer Mode** (the phone restarts).
4. In Terminal in the project folder: `flutter run --release`.
5. The first time, the phone may block the app. Go to **Settings > General > VPN & Device Management**, tap your Apple ID, and tap **Trust**.

With a free Apple ID the app stops opening after 7 days. Just run `flutter run --release` again.

### Android phone

1. Install Android Studio (https://developer.android.com/studio), open it once, and let it install the Android SDK. Run `flutter doctor --android-licenses` and accept.
2. On the phone turn on Developer options (tap **Build number** in **Settings > About phone** seven times), then turn on **USB debugging**.
3. Plug it in and run `flutter run --release`.

Or build an APK you can copy over and install: `flutter build apk --release`. The file is `build/app/outputs/flutter-apk/app-release.apk`.

## For development

- `flutter test` runs the tests. The game rules (`lib/logic/`) are plain Dart, so they are tested without a phone.
- `flutter analyze` checks the code.

## Layout

```
lib/
  main.dart            app entry, wires the game to its screens
  logic/               plain Dart game rules (no Flutter): balance numbers, a run
  game/                Flame components: monster, damage numbers, HUD, the game
  ui/                  Flutter screens on top of the game: start, run over
test/
  logic/               unit tests for the rules
  game_smoke_test.dart start a run, tap, lose, try again
```

## Play in a phone browser

Every push to `main` builds the web version and publishes it to GitHub Pages:
https://drbutterbuns.github.io/rogue-like/

Open it in Safari or Chrome on your phone. For a full-screen feel, use Share > Add to Home Screen.
The web version is for quick playtesting; the real game will ship as an app.
