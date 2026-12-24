/// How many coins a level pays. No storage or UI, so it can be tested.
class CoinRules {
  const CoinRules._();

  /// Coins for the first clear of [level].
  static int levelReward(int level) {
    if (level <= 10) return 5;
    if (level <= 30) return 8;
    if (level <= 60) return 10;
    if (level <= 100) return 12;
    return 15;
  }

  /// Most combo coins one attempt can add: half of the level reward.
  static int comboCap(int level) => levelReward(level) ~/ 2;

  /// The first rewarded ad after a win multiplies the reward by this.
  static const int adMultiplier = 2;

  /// Every later ad on the same result screen pays this. A rewarded ad must
  /// always give something.
  static const int repeatAdCoins = 2;

  /// Coins the next ad gives.
  static int adCoins({required int earned, required bool doubled}) =>
      doubled ? repeatAdCoins : earned * (adMultiplier - 1);
}
