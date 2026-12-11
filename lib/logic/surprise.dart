/// Surprise rounds: clearing a stage that ends in 5 (5, 15, 25...) gives
/// one random reward. Every reward helps; which one you get is luck.
///
/// Plain Dart. [Run] rolls and applies them.
library;

import 'cards.dart';

enum Surprise {
  treasure('Treasure Chest'),
  smith('Wandering Smith'),
  tinker('Tinker'),
  spring('Healing Spring'),
  warDrum('War Drum'),
  hasteShrine('Haste Shrine'),
  shardCache('Shard Cache');

  const Surprise(this.title);
  final String title;
}

/// What one surprise round gave.
class SurpriseReward {
  const SurpriseReward(this.kind, this.detail, {this.cards = const []});

  final Surprise kind;

  /// What it did, for the screen, e.g. "Found 40 gold."
  final String detail;

  /// Cards it handed out (Wandering Smith, Tinker).
  final List<CardDef> cards;

  String get title => kind.title;

  @override
  String toString() => 'SurpriseReward(${kind.name}: $detail)';
}

/// The numbers behind each surprise.
class SurpriseTuning {
  /// Treasure Chest gold.
  static const treasureGold = 40;

  /// Healing Spring: max HP for the rest of the run (and a full heal).
  static const springMaxHp = 0.10;

  /// War Drum: tap damage for the rest of the run.
  static const warDrumDamage = 0.15;

  /// Haste Shrine: auto attack speed for the rest of the run.
  static const hasteSpeed = 0.25;

  /// Shard Cache: Shards paid when the run ends.
  static const shardCache = 8;

  /// Tinker: free basic cards.
  static const tinkerCards = 2;
}
