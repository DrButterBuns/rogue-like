/// Playable heroes (0.20.0). Each hero has their own base stats, a
/// own deck card (always in their deck), and their own skill
/// tree (branches in [SkillBranch] tagged with the hero's id).
///
/// The Knight is the original hero: the 36-node tree from before heroes is
/// the Knight's, so old saves keep every node they bought. The other heroes
/// unlock by reaching a best stage, and their trees are smaller but more
/// focused (3 branches x 6 tiers).
///
/// Plain Dart. [MetaProgress] keeps which hero is picked.
library;

import 'deck.dart';
import 'engines.dart';
import 'skills.dart';

class HeroDef {
  const HeroDef({
    required this.id,
    required this.name,
    required this.title,
    required this.perks,
    required this.innate,
    required this.signature,
    required this.color,
    this.unlockStage = 0,
    this.image = 'assets/images/hero_knight.png',
    this.tinted = false,
  });

  final String id;
  final String name;

  /// A two or three word summary, e.g. 'Sturdy all-rounder'.
  final String title;

  /// Short lines that say what makes the hero different.
  final List<String> perks;

  /// The hero's built-in stats, applied like an always-owned skill node.
  /// Never bought or saved; its [SkillNode.tier] is 0.
  final SkillNode? innate;

  /// The hero's own deck card: always in their deck, never in packs.
  final PlayCard signature;

  /// Accent color (ARGB) for the hero's card and tree.
  final int color;

  /// Best stage needed to unlock the hero (0 = from the start).
  final int unlockStage;

  /// Portrait asset.
  final String image;

  /// True while the hero borrows the knight's art: the screen tints it in
  /// [color] so heroes still look different.
  final bool tinted;

  /// The branches of this hero's skill tree, in order.
  List<SkillBranch> get branches => SkillBranch.ofHero(id);

  /// Every node of this hero's tree.
  List<SkillNode> get nodes => SkillCatalog.ofHero(id);

  @override
  String toString() => 'HeroDef($id)';
}

class HeroCatalog {
  static const knight = HeroDef(
    id: 'knight',
    name: 'Knight',
    title: 'Sturdy all-rounder',
    perks: [
      'Biggest skill tree: 6 branches.',
      'Can lean into any engine: Blades, Pack, Hoard or Deck.',
    ],
    innate: null,
    signature: DeckCatalog.shieldBash,
    color: 0xFF90CAF9,
  );

  static const ranger = HeroDef(
    id: 'ranger',
    name: 'Ranger',
    title: 'Auto attack expert',
    perks: [
      'Blades: auto attacks 30% faster and 40% harder.',
      'Momentum: each auto hit on a monster is 3% faster.',
      '10% less max HP.',
    ],
    innate: SkillNode(
      id: 'ranger_innate',
      name: 'Ranger',
      description: '',
      branch: SkillBranch.marksman,
      tier: 0,
      autoAttackSpeed: 0.30,
      autoDamageBonus: 0.40,
      maxHpBonus: -0.10,
      engine: EngineBonus(momentum: 0.03),
    ),
    signature: DeckCatalog.volley,
    color: 0xFF9CCC65,
    unlockStage: 20,
    tinted: true,
  );

  static const berserker = HeroDef(
    id: 'berserker',
    name: 'Berserker',
    title: 'Taps and rage',
    perks: [
      'Rally fills 50% faster, and taps hit 50% harder.',
      'Rage: +4% damage for every hit taken from a monster.',
      '+20% max HP, but takes 20% more damage.',
    ],
    innate: SkillNode(
      id: 'berserker_innate',
      name: 'Berserker',
      description: '',
      branch: SkillBranch.fury,
      tier: 0,
      maxHpBonus: 0.20,
      damageReduction: -0.20,
      engine: EngineBonus(rallyFill: 0.5, tapBonus: 0.5, rage: 0.04),
    ),
    signature: DeckCatalog.rampage,
    color: 0xFFE53935,
    unlockStage: 100,
    tinted: true,
  );

  static const beastcaller = HeroDef(
    id: 'beastcaller',
    name: 'Beastcaller',
    title: 'Fights with companions',
    perks: [
      'Pack: companions 30% stronger and 20% faster.',
      'Taps 30% weaker.',
    ],
    innate: SkillNode(
      id: 'beastcaller_innate',
      name: 'Beastcaller',
      description: '',
      branch: SkillBranch.pack,
      tier: 0,
      companionPower: 0.30,
      companionSpeed: 0.20,
      engine: EngineBonus(tapBonus: -0.3),
    ),
    signature: DeckCatalog.wildCall,
    color: 0xFF4DB6AC,
    unlockStage: 400,
    tinted: true,
  );

  static const all = [knight, ranger, berserker, beastcaller];

  static HeroDef? byId(String? id) {
    for (final h in all) {
      if (h.id == id) return h;
    }
    return null;
  }
}
