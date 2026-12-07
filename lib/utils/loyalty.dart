/// Programme de fidélité (gamification) : les points débloquent des niveaux
/// qui donnent droit à une remise automatique au paiement.
enum LoyaltyTier { bronze, argent, or }

extension LoyaltyTierInfo on LoyaltyTier {
  String get label => switch (this) {
    LoyaltyTier.bronze => 'Bronze',
    LoyaltyTier.argent => 'Argent',
    LoyaltyTier.or => 'Or',
  };

  /// Remise appliquée automatiquement au paiement.
  double get discountRate => switch (this) {
    LoyaltyTier.bronze => 0,
    LoyaltyTier.argent => 0.05,
    LoyaltyTier.or => 0.10,
  };

  /// Points minimum pour atteindre ce niveau.
  int get minPoints => switch (this) {
    LoyaltyTier.bronze => 0,
    LoyaltyTier.argent => 100,
    LoyaltyTier.or => 300,
  };

  LoyaltyTier? get next => switch (this) {
    LoyaltyTier.bronze => LoyaltyTier.argent,
    LoyaltyTier.argent => LoyaltyTier.or,
    LoyaltyTier.or => null,
  };
}

LoyaltyTier tierFor(int points) {
  if (points >= LoyaltyTier.or.minPoints) return LoyaltyTier.or;
  if (points >= LoyaltyTier.argent.minPoints) return LoyaltyTier.argent;
  return LoyaltyTier.bronze;
}

/// Progression (0 → 1) vers le niveau suivant.
double progressToNextTier(int points) {
  final tier = tierFor(points);
  final next = tier.next;
  if (next == null) return 1;
  return (points - tier.minPoints) / (next.minPoints - tier.minPoints);
}
