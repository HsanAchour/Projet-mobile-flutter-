import '../models/cart_item.dart';

/// Règles de calcul du panier (logique métier pure, facile à tester).
class Pricing {
  static const double deliveryFee = 7.0; // DT
  static const double freeDeliveryThreshold = 300.0; // livraison offerte
  /// Codes promo reconnus → taux de remise.
  static const Map<String, double> promoCodes = {
    'IHEC10': 0.10,
    'BIENVENUE': 0.05,
    'FLUTTER20': 0.20,
  };

  static double? promoRate(String code) =>
      promoCodes[code.trim().toUpperCase()];
}

/// Récapitulatif chiffré d'une commande.
class OrderSummary {
  final double subtotal;
  final double promoDiscount;
  final double loyaltyDiscount;
  final double deliveryFee;

  const OrderSummary({
    required this.subtotal,
    required this.promoDiscount,
    required this.loyaltyDiscount,
    required this.deliveryFee,
  });

  double get discount => promoDiscount + loyaltyDiscount;
  double get total => subtotal - discount + deliveryFee;

  /// Points fidélité gagnés : 1 point par tranche de 10 DT payés.
  int get pointsEarned => total ~/ 10;

  /// Calcule le récapitulatif : remise promo puis remise fidélité
  /// sur le montant restant ; livraison gratuite au-delà du seuil.
  factory OrderSummary.compute(
    List<CartItem> items, {
    double promoRate = 0,
    double loyaltyRate = 0,
  }) {
    final subtotal = items.fold<double>(0, (s, i) => s + i.lineTotal);
    final promo = subtotal * promoRate;
    final loyalty = (subtotal - promo) * loyaltyRate;
    final delivery = subtotal == 0 || subtotal >= Pricing.freeDeliveryThreshold
        ? 0.0
        : Pricing.deliveryFee;
    return OrderSummary(
      subtotal: subtotal,
      promoDiscount: promo,
      loyaltyDiscount: loyalty,
      deliveryFee: delivery,
    );
  }
}

String formatDt(double value) => '${value.toStringAsFixed(2)} DT';
