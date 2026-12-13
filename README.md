# Rogue Like (working title: Roguelike Tapper)

A roguelike tapper for phones, built with Flutter and the Flame game engine.

## Milestone 1: first playable prototype

- Tap the monster to hit it. Every tap shows a floating damage number; about 1 in 10 taps is a yellow critical hit for double damage.
- Kill the monster to move to the next stage. Each stage's monster has 18% more HP.
- Every 5th stage is a boss (red, horned, 2.5x HP, 20 seconds instead of 10).
- When your HP hits zero the run is over (until 0.5 a stage timer ended runs; it was removed). The run-over screen shows the stage you reached, kills, taps, damage and your best stage this session.

## Milestone 2: gold and the card shop

- Every kill drops gold (15 at stage 1, +10% per stage, bosses drop 3x). Gold resets every run.
- After every 3rd stage the run pauses at the shop. It offers 3 random cards; buy what you can afford, reroll the offers (10 gold, then 20, 30...), then tap **Fight** to start the next stage.
- Prices start at 40 / 90 / 150 for common / uncommon / rare and go up 12% per shop. Rare cards get more likely deeper in the run.
- Cards last until the run ends. Most stack if you buy them twice; Echo Strike and Greedy Gauntlet are one per run.

| Card | Rarity | Effect |
|---|---|---|
| Whetstone | Common | +15% tap damage |
| Keen Eye | Common | +5% crit chance |
| Hourglass | Common | Monsters attack 15% slower |
| Coin Purse | Common | +25% gold from kills |
| Echo Strike | Uncommon | Every 10th tap hits twice |
| Brutal Edge | Uncommon | Crits deal x2.5 instead of x2 |
| Giant Slayer | Uncommon | +40% damage against bosses |
| Greedy Gauntlet | Rare | +50% gold, but you take +15% damage |
| Ogre Grip | Rare | +40% tap damage |

Whetstone, Echo Strike and Greedy Gauntlet come from the design vault. Greedy Gauntlet's downside was a shorter timer until monsters could attack (Milestone 4).

Cards are defined in `lib/logic/cards.dart`; gold and shop numbers are in `lib/logic/balance.dart`.

## Milestone 3: permanent upgrades

- Every run ends with a payout of **Shards**, the meta currency: `floor(stage_reached^1.3 / 4) + 5 per boss killed`, at least 1 (vault formula).
- Tap **Upgrades** on the start or run-over screen to spend Shards. Upgrades last forever and each level costs more than the last.
- Shards, upgrade levels and best stage are saved on the device (shared_preferences, which is localStorage in the browser), so they survive closing the app or tab.

| Upgrade | Per level | Max | First level costs |
|---|---|---|---|
| Sharpened Edge | +5% tap damage | 20 | 5 (x1.25 per level) |
| Lucky Strike | +1% crit chance | 10 | 8 (x1.35) |
| Patience | Monsters attack 3% slower | 10 | 10 (x1.4) |
| Head Start | Start runs with +15 gold | 10 | 6 (x1.3) |
| Deep Pockets | +5% gold from kills | 10 | 6 (x1.3) |

Upgrades are in `lib/logic/meta.dart`. Also new: the bottom of the combat screen shows current attack and crit chance, the shop groups duplicate cards ("Whetstone x2"), and the bottom-left corner shows the build (version from `pubspec.yaml`, the deploy run number and the commit hash, filled in by the deploy workflow; local builds say "dev build").

## Milestone 4: monsters fight back

- The hero has 100 HP (bar at the bottom of the combat screen). Monsters attack every 3 seconds (2 seconds in 0.4); the small bar under the monster's HP fills up before each hit and the monster swells and lunges.
- Monster damage is `6 x 1.08^(stage-1)` (vault: Balance & Formulas). Bosses hit 2x harder.
- The run ends when HP hits 0 ("You were defeated"). Since 0.5 there is no stage timer. HP carries over between stages; opening a shop heals 25% of max HP.

| New card | Rarity | Effect |
|---|---|---|
| Iron Skin | Common Armor | Take 15% less damage (stacks, capped at 75%) |
| Troll Blood | Common Hero | Heal 8% of max HP after every kill |
| Vital Charm | Common Armor | +30 max HP |
| Buckler | Uncommon Armor | Block the first monster hit every stage (one per run) |

| New upgrade | Per level | Max | First level costs |
|---|---|---|---|
| Thick Hide | +5% max HP | 20 | 5 (x1.25) |
| Second Wind | Once per run, get back up at 50% HP | 1 | 40 |

## 0.5: no more stage timer

- Monsters attack every 3 seconds instead of 2, and the stage timer is gone: a run ends only when your HP hits 0.
- Hourglass (card) and Patience (upgrade) used to add time to the timer. They now make monsters attack slower: Hourglass 15%, Patience 3% per level. Patience keeps its id, so levels already bought carry over with the new effect and no Shards are lost.

Combat numbers are in `lib/logic/balance.dart`. Saves from 0.3 load unchanged (new upgrades start at level 0).

All art is drawn with shapes in code.

All the tuning numbers are in `lib/logic/balance.dart`, so balance changes are one-line edits.

## 0.10: deck cards, auto attack, surprise rounds

- **Auto attack:** the hero swings on their own every 3 seconds for 2x tap damage, on top of tapping. A thin blue bar above the HP bar fills before each swing, and the bottom of the screen shows the time between swings (AUTO). Auto attack speed caps at twice as fast. It comes from Quick Hands (basic card), Twin Strikes (deck card), gloves (5-22%), the Sharp Edge skill (15%) and the Haste Shrine surprise.
- **Two kinds of cards in the shop:**
  - **Deck cards** (3 offered): special rules. Hold at most 6, one of each; sell for half to free a slot. Coin Purse, Piggy Bank, Lucky Streak (every 5th kill pays double gold), Echo Strike, Spiked Buckler, Hoarder's Blade, Collector's Charm, Vampiric Fang, Pack Tactics (crits make your companion act at once), Greedy Gauntlet, Momentum, Storm Edge, Glass Cannon, Twin Strikes (auto attack hits twice, 20% faster).
  - **Basic cards** (2 offered): small flat stats, no limit, can't be sold. The first costs 12 gold and each one you own makes the next cost 25% more (12, 15, 19, 23, 29, 37...). Whetstone, Keen Eye, Quick Hands, Hourglass, Brutal Edge, Giant Slayer, Iron Skin, Troll Blood, Vital Charm.
- **Pacing:** bosses on every 10th stage (was 5). Stages ending in 5 are **surprise rounds**: clearing one gives a random reward (Treasure Chest 40 gold, Wandering Smith free deck card, Tinker 2 free basic cards, Healing Spring full heal and +10% max HP, War Drum +15% tap damage, Haste Shrine auto attacks 25% faster, Shard Cache +8 Shards at run end). Shops open only after surprise rounds and bosses (stages 5, 10, 15...).
- To make up for half as many bosses: each boss pays 10 Shards (was 5), the companion find chance per boss is 35% (was 20%), and shops heal 35% (was 25%) since they come every 5 stages instead of 3.

## 0.11: rest stops, more cards, armor shop, bigger skill tree

- **Rest stops:** stages ending in 5 (5, 15, 25...) have no monster any more. After clearing stage 4 you walk straight into the rest stop: it gives the random surprise reward, then the shop opens. The next fight is stage 6. Since there is one less kill every 10 stages, the first shop has about 44 gold instead of 55 (tuning for later).
- **16 new deck cards (30 total):** Bounty Hunter (bosses pay double gold), Heartstone (+30 max HP, heal 2% per kill), First Strike (first hit on every monster deals triple), Rally Banner (+10% tap damage per boss killed), Pilgrim's Map (rest stops heal to full and pay 25 gold), Tower Shield (15% less damage, monsters 8% slower), Thorn Mail (hits you take strike back for 2x tap damage), Assassin's Dagger (+6% crit, +0.5x crit damage), War Bow (auto attacks 35% faster), Bloodlust (+50% damage under half HP), Beast Whistle (companion acts 40% more often), Berserker's Mask (+45% damage, take +20%), Executioner's Axe (+75% to monsters under 30% HP), Second Breath (one revive), Golden Touch (crits pay 2 gold), Static Charge (every 20th tap deals 8x).
- **6 new basic cards (15 total):** Lucky Coin, Battle Cry, Fleet Feet, Herbal Pouch, Heavy Swing (auto attacks hit harder), Tempered Steel.
- **25 new armor pieces (50 total):** a second line in every slot, one per rarity, with new stats: crit damage and boss damage (helms), damage reduction (chestplates), crit builds (gloves), speed both ways (boots), healing per kill (charms).
- **Armor shop** in the Armory: 3 pieces for sale outright with Shards, new stock every 6 hours on the real clock (00:00, 06:00, 12:00, 18:00 UTC). Prices by rarity: 20 / 50 / 120 / 300 / 750 Shards. Pieces you own show "Owned".
- **Skill tree: 16 to 36 skills.** Every branch has tiers 5 and 6 (400 and 600 Shards, best stage 20 and 30): Deadly Precision, Warlord, Thick Skull, Undying, Deep Pockets, Tycoon, Pack Leader, Wild Heart. Two new branches: **Tactician** (auto attacks: Rhythm, Follow Through, Opening Blow, Drills, Whirlwind, Blade Storm) and **Wanderer** (rest stops: Campfire, Scavenger, Well Traveled, Treasure Sense, Road Hardened, Pilgrimage).

## 0.12: Challenge Road

A second mode next to the endless run, opened from the **Challenge Road** button on the start and result screens (all tuning in `lib/logic/challenges.dart`).

- **20 challenges, 10 levels each.** Level 5 is a rest stop (surprise + shop), level 10 is a boss; killing it wins. Beat a challenge to open the next.
- **Difficulty:** each challenge's monsters play like endless stages offset further along (challenge 1 = stages 1-10, challenge 10 = stages 10-19, challenge 20 = stages 23-32), a bit steeper the further you go. Most challenges add **modifiers**: Swift Foes (attack 25% faster), Brutal (hit 30% harder), Armored (40% more HP), Tyrant (boss double HP), Lean Purse (half gold), Fragile (30% less max HP), No Rest (no rest stop or shop), Alone (no companion), Heavy Arms (auto attack 50% slower), Dull Blades (no base crit). Every 5th challenge is a **gate** with a difficulty spike.
- **Stars:** 1 for beating it, +1 for finishing with 50%+ HP, +1 for a fight time of 1:30 or less (shop time doesn't count). The clock is shown under the level counter.
- **Prizes (one time each):** first clear pays a chest (Wooden for 1-3, Iron 4-8, Golden 9-14, Royal 15-20; gates give two) plus 30 to 220 Shards. The first 3-star clear pays 20 to 134 Shards. Chests open for free on the result screen.
- **Star milestones:** free chests at 10, 20, 30, 40, 50 and 60 stars (Iron, Golden, Golden, Royal, Royal, 2 Royal).
- Every attempt, won or lost, also pays the normal small run payout. Challenge runs don't change the best stage (which gates skill tiers). Bosses can still free companions.
- Saved as `challenges` (challenge number -> best stars) in `meta_progress_v1`.

## 0.13: balance pass (pacing)

A model player simulator (`lib/logic/pacing_sim.dart`) plays whole days of the game through the real rules, so pacing can be checked and tuned. Goal: a fast first day, then slower progress over weeks where each upgrade counts.

- `dart run tool/pacing_report.dart [days] [players] [minutesPerDay]` prints what a player has each day and on which day stages, challenges and skill nodes are reached.
- `dart run tool/fit_road.dart` fits the Challenge Road's stage offsets to `ChallengeCatalog.targetDays`.
- `test/logic/pacing_test.dart` keeps the pacing in range (day 1 hook, weeks to finish, no stalled runs, no in-run snowball).

What changed:

- Armor and skill tree damage and max HP bonuses now multiply the run's card bonuses instead of adding to them, so a permanent upgrade counts in full.
- Costs rise more steeply: skill tiers 15 / 50 / 150 / 400 / 900 / 1600 Shards (were 25 / 60 / 120 / 250 / 400 / 600), companion levels 15 x1.45 per level (were 10 x1.35), Ember Fox unlock 10, armor shop 25 / 70 / 180 / 450 / 1200, chests 20 / 50 / 130 / 320.
- Bosses: 2x HP and 1.5x damage (were 2.5x and 2x), so stage 20 is a hurdle, not a two-week wall.
- Enrage: a monster still alive after 45 seconds hits 4% harder every second after that (shown as ENRAGED on screen). Stops tanky builds stalling a run for half an hour.
- Challenge Road: stage offsets fitted to a schedule (`ChallengeCatalog.offsets`), first-clear prizes 20 + 8 per challenge and 3-star prizes 10 + 4, first-clear chests wooden (1-5), iron (6-10), golden (11-16), royal (17-20).

## 0.16: Inventory, Energy Potion, 30-monster Road

- **Challenge Road moved into Play.** The bottom bar is now Armory, Inventory, Play, Allies, Skills. The top of the Play tab switches between **Endless** and **Challenge Road**; result screens of a challenge come back to the Road.
- **Inventory tab** (`lib/ui/inventory_tab.dart`): what you wear in each of the 5 slots (tap one to filter), your items, and every piece of armor with Wear / Take off. The Armory keeps the chests and the armor shop.
- **Energy Potion** (`lib/logic/items.dart`): a stackable item saved under `items` in the save. 4% chance in a Golden Chest, 10% in a Royal Chest, 1 for the first clear of every 5th road challenge, 1 each at 30 and 60 stars. There is no energy system yet, so potions are kept and the Use button stays off.
- **Road challenges are 30 monsters** (were 10): rest stops on 5, 15 and 25, bosses on 10, 20 and 30. Monsters grow a third as fast per level as per endless stage (`Balance.stageGrowthScale`), so a challenge still climbs about 11 stages. No Rest now turns the rest stops into fights and keeps the shops after bosses. Offsets refitted with `tool/fit_road.dart`; the 3rd star's par time is now 3:30 of fighting (was 1:30), checked with `tool/road_stars.dart`.

## 0.20: Heroes

- **Four heroes**, picked on the **Heroes** tab (was Skills). Each has their own stats, a **starting ability** held from the first tap of every run (it takes a deck slot and can be swapped in the shop like any ability), and **their own skill tree**.
- **Knight** (from the start): no stat changes, the original 36-skill tree (old saves keep every skill bought). Starts with **Shield Bash** (charge 50: 6x tap damage, then block the next 2 hits).
- **Ranger** (best stage 10): auto attacks 30% faster and 25% harder, 15% less max HP. Starts with **Volley** (charge 60: 5 auto attacks at once). Tree: Marksman (crits, first hits, bosses), Trapper (slow monsters, heal, block, revive), Windrunner (auto attacks, ability charge).
- **Berserker** (best stage 20): +20% tap damage and max HP, takes 20% more damage. Starts with **Rampage** (charge 70: 8s of double tap damage, each tap heals 1% max HP). Tree: Fury (damage, more when under half HP), Bloodthirst (heal on kill, revive), Juggernaut (damage reduction, start runs with the ability full).
- **Beastcaller** (best stage 30): companion 30% stronger and 20% faster, 10% less tap damage. Starts with **Wild Call** (charge 60: the companion acts 4 times at once, or a spirit wolf bites for 10x tap damage). Tree: Pack (companion power), Wilds (companion speed, toughness), Spirit (ability charge, damage, revive).
- New heroes' trees are 3 branches x 6 tiers (18 skills) with the same tier prices and stage gates as the Knight's. Skills only work for the hero they belong to; respec is per hero.
- Placeholder art: the new heroes use the knight sprite tinted in their color.

## 0.22: Deck building

- **Decks replace ability cards and the 6 run card slots.** On the new **Deck** tab you pick **10 different cards** from your collection. Your hero's card (Shield Bash, Volley, Rampage or Wild Call) always comes along as an 11th card.
- **In a run you hold 3 cards.** Taps fill one charge bar (+1 per tap, +2 per auto attack). A card glows once the bar covers its cost; **tap it to play it**. It goes to the bottom of the deck and the next card is drawn into its place.
- **65 cards** (`lib/logic/deck.dart`): 6 types (Attack, Spell, Guard, Buff, Summon, Gold) and 5 rarities plus hero cards. The old Meteor, Frost Nova, Aegis, Frenzy and Shatter are now deck cards.
- **Collecting cards:** Shard packs on the Deck tab (Card Pack 40, Big Pack 120, Royal Pack 300; duplicates turn into Shards), a 25% chance for a boss to drop a card you don't own, and a card for the first clear of each Challenge Road level. New saves start with 12 commons (10 in the deck); existing saves also get the 5 old ability cards.
- **The run shop sells upgrades** (the old basic cards, 20 of them): run stats plus a boost to one card type ("Spell cards +15%"). Upgrades that fit your deck show up 3x as often and are tagged. Price is 12 x 1.16 per upgrade owned.
- Pacing checked with `tool/pacing_report.dart` at 20 and 45 minutes a day: within a few days of 0.20.

## 0.23: playtest fixes

- **Next stage button:** after a kill the run waits on "Stage N cleared!" until you press Next stage (or Go to shop / Fight the boss). Pop-ups that show up mid-tapping (that button, the shop, Run over, Challenge result) ignore taps for a moment.
- **No more freeze locks:** each freeze on the same monster lasts half as long as the one before (Frost Nova, Blizzard). Shields from Guard cards no longer stack; a new one replaces a smaller one.
- **Gold:** extra gold from kills (upgrades, buffs, armor, skills, companion) caps at +100%. Crit gold (Midas Touch, Philosopher's Stone) pays at most 5 per monster.
- **Shards path:** Shard Harvest (+2 Shards) and Soul Lantern (+6) deck cards, and the Shard Dust upgrade (+6% run Shards). Endless runs only.
- **Challenge Road:** replays pay no Shards; only the first clear (now 30 + 8 per challenge) and first 3 stars. Endless runs pay more to make up for it: floor(stage^1.3 / 2.5) + 15 per boss.
- **Inventory:** a Your build panel shows what a new run starts with.
- Shorter text on the shop, deck, allies, armory, road and how-to sections.

## 0.24: Cards have no cost

- **No charge bar any more.** Cards cost nothing: you can play one card every **3 seconds** (`DeckRules.playCooldown`). The bar above the hand shows the time to the next card, and the cards fill up and glow when it is done. Tapping no longer charges anything.
- **Every card was rebalanced** for being played about 3 times as often: smaller hits, heals and gold per play, and shorter buffs, burns and summons. Spark and Volley lost their charge tricks.
- **Damage and auto attack speed buffs don't stack:** only the strongest one counts (Frenzy, Avatar, Ascension, Rampage, Haste).
- **Skills and Focus Crystal** that made cards charge faster now make every card stronger (+X% power for all card types). The "start with charge" skills give +10% / +20% card power.
- **Monsters are a bit tougher** (stage 1 HP 60, was 50; HP growth 1.185 a stage, was 1.18) to keep the pacing: at 45 minutes a day challenge 10 comes on about day 12 and challenge 20 on day 32 (0.23: day 10 and 28).

## 0.27: 100-stage Worlds and checkpoints

- **Worlds:** Endless is split into Worlds of 100 stages. A boss waits every 20 stages (20, 40, 60, 80, 100); stage 100 is an Elite boss (a stronger version of one of the four bosses, rotating by World). Rest stops sit halfway between bosses (10, 30, 50, 70, 90) and heal 50%; beating a boss heals to full.
- **Checkpoints:** every boss beaten in Endless is saved at once. The next run starts on the stage after it (die on 64, start on 61). The Play tab shows the World, a 100-stage bar with the boss markers, and what the next boss drops.
- **Upgrade picks, no gold:** gold and the rest-stop shop are gone. Each boss gives one free pick of 3 upgrades (values about 3x the old shop ones). A World starts with one free pick, so a World holds at most 5 upgrades; they reset when the next World begins. A run that starts from a checkpoint first drafts one pick per boss behind it, from fresh random options.
- **Boss drops:** Shards on every boss (10/15/25/35/50 in World 1, x1.3 per World), plus a free chest (Wooden at 40, Iron 60, Golden 80, Royal 100) in odd Worlds or card packs in even Worlds, opened on the spot.
- **Greed instead of gold:** kills bank Shard dust (10 dust = 1 Shard), paid out when the run ends. Gold cards, Hoard, the Magpie and Merchant skills now pay more Shards (weaker in a fight, better payout).
- **Decks of 8, hand of 4** (was 10 and 3).
- **Unlock gates moved** to fit the longer road: Ranger and skill tier 3 at stage 20, tier 4 at 40, Berserker and tier 5 at 100, Beastcaller and tier 6 at 400. Heroes already unlocked stay unlocked.
- **Saves:** everyone restarts on stage 1 (best stage resets); Shards, cards, armor, allies and skills are kept.
- Challenge Road keeps its 30-level curve and bosses every 10, with a free pick after each boss instead of a shop. `tool/world_report.dart` prints World pacing from the model player.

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
  logic/               plain Dart game rules (no Flutter): balance numbers, a run,
                       cards, the shop
  game/                Flame components: monster, damage numbers, HUD, the game
  ui/                  Flutter screens on top of the game: start, shop, run over
test/
  logic/               unit tests for the rules
  game_smoke_test.dart start a run, tap, lose, try again
  shop_smoke_test.dart start a run, take the free upgrade pick, fight on
```

## Play in a phone browser

Every push to `main` builds the web version and publishes it to GitHub Pages:
https://drbutterbuns.github.io/rogue-like/

Open it in Safari or Chrome on your phone. For a full-screen feel, use Share > Add to Home Screen.
The web version is for quick playtesting; the real game will ship as an app.
