import 'package:flutter/material.dart';

import '../models/order.dart';
import '../utils/loyalty.dart';
import '../utils/pricing.dart';

/// Confirmation de commande animée + points fidélité gagnés.
class OrderSuccessScreen extends StatelessWidget {
  final Order order;
  final LoyaltyTier?
  newTier; // non null si l'utilisateur vient de monter de niveau

  const OrderSuccessScreen({super.key, required this.order, this.newTier});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              children: [
                TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0, end: 1),
                  duration: const Duration(milliseconds: 900),
                  curve: Curves.elasticOut,
                  builder: (_, v, child) =>
                      Transform.scale(scale: v, child: child),
                  child: CircleAvatar(
                    radius: 56,
                    backgroundColor: Colors.green,
                    child: const Icon(
                      Icons.check,
                      size: 64,
                      color: Colors.white,
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                Text(
                  'Commande confirmée !',
                  style: Theme.of(context).textTheme.headlineSmall
                      ?.copyWith(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                Text(
                  'Merci ${order.customerName}. Votre commande ${order.id} '
                  'est en préparation.',
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 24),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      children: [
                        _row('Articles', '${order.itemCount}'),
                        _row('Paiement', order.paymentMethod),
                        if (order.discount > 0)
                          _row('Économies', formatDt(order.discount)),
                        _row('Total payé', formatDt(order.total)),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Card(
                  color: scheme.primaryContainer,
                  child: ListTile(
                    leading: const Icon(
                      Icons.emoji_events,
                      color: Colors.amber,
                      size: 36,
                    ),
                    title: Text('+${order.pointsEarned} points fidélité'),
                    subtitle: Text(
                      newTier != null
                          ? 'Bravo ! Vous passez au niveau ${newTier!.label} '
                                '(-${(newTier!.discountRate * 100).round()}% sur vos commandes)'
                          : 'Cumulez des points pour débloquer des remises.',
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                FilledButton.icon(
                  onPressed: () =>
                      Navigator.of(context).popUntil((r) => r.isFirst),
                  icon: const Icon(Icons.storefront),
                  label: const Text('Retour à la boutique'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _row(String label, String value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(
      children: [
        Expanded(child: Text(label)),
        Text(value, style: const TextStyle(fontWeight: FontWeight.bold)),
      ],
    ),
  );
}
