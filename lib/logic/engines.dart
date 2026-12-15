/// Build engines (0.25.0, the build-driven combat overhaul).
///
/// The hero's build does the fighting and the player plays cards. Four engines
/// deal damage with no finger on the screen, each scaling on its own
/// stats on top of the hero's Power:
///
/// - Blades: auto attacks. Momentum makes each auto hit on the same
///   monster a little faster.
/// - Pack: companions. Up to three fight at once.
/// - Hoard: greed (0.27.0: Shards, was gold). Coin Barrage throws coins
///   that hit harder the more Shard dust the run has banked; its nodes and
///   cards trade fight power for a bigger Shard payout.
/// - Deck: cards. A faster card timer and echoes.
///
/// Tapping the monster does nothing since 0.30.0: bubbles pop up now and
/// then instead ([BubbleRules]).
///
/// Plain Dart. Skill nodes, heroes and upgrades carry an [EngineBonus];
/// [Run] reads the total.
library;

/// The four build engines, for labels and the end-of-run damage split.
enum Engine {
  blades('Blades', 'Auto attacks'),
  pack('Pack', 'Companions'),
  hoard('Hoard', 'Shards'),
  deck('Deck', 'Cards');

  const Engine(this.label, this.theme);
  final String label;
  final String theme;
}

/// Engine stats from one source (a skill node, a hero, an
/// upgrade). Everything adds up.
class EngineBonus {
  const EngineBonus({
    this.bubbleBonus = 0,
    this.momentum = 0,
    this.companionSlots = 0,
    this.companionLevels = 0,
    this.coinBarrage = 0,
    this.cardSpeed = 0,
    this.cardEcho = 0,
    this.rage = 0,
  });

  static const none = EngineBonus();

  /// +0.25 means bubbles are 25% stronger (0.30.0, was tap damage): a
  /// bigger Burst, Treasure and Heal, and longer Haste and Power.
  final double bubbleBonus;

  /// Blades: each auto attack on the same monster makes the next ones this
  /// much faster (0.03 = 3%), up to [EngineRules.momentumStacks] times.
  final double momentum;

  /// Pack: extra companions that fight at once.
  final int companionSlots;

  /// Pack: every companion fights this many levels higher this run (shop
  /// upgrades; skill nodes use companion bonus levels instead).
  final int companionLevels;

  /// Hoard: each coin throw hits for this share of Power, times the gold
  /// multiplier ([EngineRules.barrageGoldMultiplier]). 0 = no Barrage.
  final double coinBarrage;

  /// Deck: 0.2 means the card timer runs 20% faster.
  final double cardSpeed;

  /// Deck: chance (0..1) that a played card plays again for free.
  final double cardEcho;

  /// Berserker: each monster hit taken adds this much Power (0.04 = 4%)
  /// until the monster dies, up to [EngineRules.rageStacks] hits.
  final double rage;

  EngineBonus operator +(EngineBonus o) => EngineBonus(
    bubbleBonus: bubbleBonus + o.bubbleBonus,
    momentum: momentum + o.momentum,
    companionSlots: companionSlots + o.companionSlots,
    companionLevels: companionLevels + o.companionLevels,
    coinBarrage: coinBarrage + o.coinBarrage,
    cardSpeed: cardSpeed + o.cardSpeed,
    cardEcho: cardEcho + o.cardEcho,
    rage: rage + o.rage,
  );

  /// Short lines saying what this adds (skill and upgrade tiles).
  List<String> get lines => [
    if (bubbleBonus != 0) 'Bubbles ${_signed(bubbleBonus)}',
    if (momentum != 0) 'Momentum +${_pct(momentum)} per hit',
    if (companionSlots != 0) '+$companionSlots companion slot',
    if (companionLevels != 0) 'Companions +$companionLevels levels',
    if (coinBarrage != 0) 'Coin Barrage +${_pct(coinBarrage)}',
    if (cardSpeed != 0) 'Card timer ${_pct(cardSpeed)} faster',
    if (cardEcho != 0) '${_pct(cardEcho)} card echo',
    if (rage != 0) 'Rage +${_pct(rage)} per hit taken',
  ];

  static String _pct(double v) => '${(v * 100).round()}%';
  static String _signed(double v) => '${v >= 0 ? '+' : ''}${_pct(v)}';
}

/// Fixed rules of the engines (tuning that isn't per challenge).
class EngineRules {
  /// Momentum stops growing after this many auto attacks on one monster.
  static const momentumStacks = 20;

  /// Rage stops growing after this many hits taken from one monster.
  static const rageStacks = 10;

  /// Most companions that can fight at once.
  static const maxCompanions = 3;

  /// The card timer never gets shorter than this.
  static const minCardSeconds = 1.0;

  /// Card speed adds up to at most this (2.0 = three times as fast).
  static const maxCardSpeed = 2.0;

  /// Card echo chance is capped here.
  static const maxCardEcho = 0.5;

  /// Coin Barrage: one throw every this many seconds.
  static const barrageSeconds = 2.0;

  /// Coin Barrage: every this much Shard dust banked adds 1x to the hit
  /// (0.27.0: 100, was 50 gold; dust is never spent, so it piles up)...
  static const barrageGoldStep = 100;

  /// ...counting at most this much dust.
  static const barrageGoldCap = 400;

  /// Damage multiplier of a coin throw with [gold] dust banked.
  static double barrageGoldMultiplier(int gold) =>
      1 + gold.clamp(0, barrageGoldCap) / barrageGoldStep;
}

/// Bubbles (0.30.0): something to pop every [Balance.bubbleEvery] seconds
/// or so. Values are at bubble strength 1 ([Run.bubbleStrength]).
class BubbleRules {
  /// Burst: a sure crit of this many times Power.
  static const burstPower = 5.0;

  /// Treasure: Shard dust worth this many kills on the current stage.
  static const treasureKills = 1.0;

  /// Haste: every timer of the hero runs this many times as fast...
  static const hasteSpeed = 2.0;

  /// ...for this long.
  static const hasteSeconds = 5.0;

  /// Power: all damage is multiplied by this...
  static const powerMult = 1.5;

  /// ...for this long.
  static const powerSeconds = 6.0;

  /// Heal: this share of max HP.
  static const healShare = 0.15;
}
