import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/cart_item.dart';
import '../providers/cart_provider.dart';
import '../providers/orders_provider.dart';
import '../utils/loyalty.dart';
import '../utils/pricing.dart';
import '../widgets/empty_state.dart';
import '../widgets/product_image.dart';
import '../widgets/quantity_selector.dart';
import 'checkout_screen.dart';
import 'home_screen.dart';

class CartScreen extends StatefulWidget {
  final VoidCallback? onBrowse;
  const CartScreen({super.key, this.onBrowse});

  @override
  State<CartScreen> createState() => _CartScreenState();
}

class _CartScreenState extends State<CartScreen> {
  final _promoController = TextEditingController();
  String? _promoError;

  @override
  void dispose() {
    _promoController.dispose();
    super.dispose();
  }

  void _applyPromo(CartProvider cart) {
    final ok = cart.applyPromo(_promoController.text);
    setState(() => _promoError = ok ? null : 'Code invalide');
    if (ok) _promoController.clear();
  }

  @override
  Widget build(BuildContext context) {
    final cart = context.watch<CartProvider>();
    final tier = context.select<OrdersProvider, LoyaltyTier>((o) => o.tier);
    final summary = cart.summary(loyaltyRate: tier.discountRate);

    return Scaffold(
      appBar: AppBar(title: Text('Mon panier (${cart.itemCount})')),
      body: cart.isEmpty
          ? EmptyState(
              icon: Icons.shopping_cart_outlined,
              title: 'Votre panier est vide',
              message:
                  'Ajoutez des produits depuis la boutique ou demandez '
                  'à l\'assistant de composer un panier pour votre budget.',
              action: FilledButton.icon(
                onPressed: widget.onBrowse,
                icon: const Icon(Icons.storefront),
                label: const Text('Découvrir la boutique'),
              ),
            )
          : ListView(
              padding: const EdgeInsets.all(12),
              children: [
                for (final item in cart.items) _CartLine(item: item),
                const SizedBox(height: 8),
                if (cart.promoCode == null)
                  TextField(
                    controller: _promoController,
                    textCapitalization: TextCapitalization.characters,
                    decoration: InputDecoration(
                      labelText: 'Code promo',
                      hintText: 'ex. IHEC10',
                      errorText: _promoError,
                      prefixIcon: const Icon(Icons.local_offer_outlined),
                      border: const OutlineInputBorder(),
                      suffixIcon: TextButton(
                        onPressed: () => _applyPromo(cart),
                        child: const Text('Appliquer'),
                      ),
                    ),
                    onSubmitted: (_) => _applyPromo(cart),
                    onChanged: (_) {
                      if (_promoError != null) {
                        setState(() => _promoError = null);
                      }
                    },
                  )
                else
                  Card(
                    child: ListTile(
                      leading: const Icon(Icons.verified, color: Colors.green),
                      title: Text('Code ${cart.promoCode} appliqué'),
                      subtitle: Text(
                        '-${(cart.promoRate * 100).round()}% sur le sous-total',
                      ),
                      trailing: IconButton(
                        tooltip: 'Retirer le code',
                        icon: const Icon(Icons.close),
                        onPressed: cart.clearPromo,
                      ),
                    ),
                  ),
                const SizedBox(height: 12),
                SummaryCard(summary: summary, tier: tier),
              ],
            ),
      bottomNavigationBar: cart.isEmpty
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(52),
                  ),
                  icon: const Icon(Icons.lock_outline),
                  label: Text('Commander • ${formatDt(summary.total)}'),
                  onPressed: () async {
                    final ordered = await Navigator.push<bool>(
                      context,
                      MaterialPageRoute(builder: (_) => const CheckoutScreen()),
                    );
                    // commande passée : « Retour à la boutique » doit ouvrir
                    // la boutique, pas le panier vide
                    if (ordered == true) widget.onBrowse?.call();
                  },
                ),
              ),
            ),
    );
  }
}

class _CartLine extends StatelessWidget {
  final CartItem item;
  const _CartLine({required this.item});

  @override
  Widget build(BuildContext context) {
    final cart = context.read<CartProvider>();
    final p = item.product;
    // Glisser vers la gauche pour supprimer, avec « Annuler »
    return Dismissible(
      key: ValueKey('cart-${p.id}'),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 24),
        margin: const EdgeInsets.symmetric(vertical: 4),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.errorContainer,
          borderRadius: BorderRadius.circular(12),
        ),
        child: const Icon(Icons.delete),
      ),
      onDismissed: (_) {
        cart.remove(p.id);
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              behavior: SnackBarBehavior.floating,
              persist: false, // sinon un SnackBar avec action reste affiché
              content: Text('${p.title} retiré du panier'),
              action: SnackBarAction(
                label: 'Annuler',
                onPressed: () => cart.restore(item),
              ),
            ),
          );
      },
      child: Card(
        margin: const EdgeInsets.symmetric(vertical: 4),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => openProduct(context, p),
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: Row(
              children: [
                SizedBox(
                  width: 72,
                  height: 72,
                  child: ProductImage(product: p, hero: false, iconSize: 32),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        p.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 4),
                      Text('${p.formattedPrice} × ${item.quantity}'),
                      Text(
                        formatDt(item.lineTotal),
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                      ),
                    ],
                  ),
                ),
                QuantitySelector(
                  value: item.quantity,
                  min: 0, // descendre à 0 retire la ligne
                  max: p.stock,
                  onChanged: (v) => cart.setQuantity(p.id, v),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Récapitulatif chiffré, réutilisé dans le panier et le paiement.
class SummaryCard extends StatelessWidget {
  final OrderSummary summary;
  final LoyaltyTier tier;
  const SummaryCard({super.key, required this.summary, required this.tier});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    Widget line(String label, String value, {bool bold = false, Color? color}) {
      final style = TextStyle(
        fontWeight: bold ? FontWeight.bold : FontWeight.normal,
        fontSize: bold ? 18 : 14,
        color: color,
      );
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(
          children: [
            Expanded(child: Text(label, style: style)),
            Text(value, style: style),
          ],
        ),
      );
    }

    final missingForFree = Pricing.freeDeliveryThreshold - summary.subtotal;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            line('Sous-total', formatDt(summary.subtotal)),
            if (summary.promoDiscount > 0)
              line(
                'Code promo',
                '- ${formatDt(summary.promoDiscount)}',
                color: Colors.green,
              ),
            if (summary.loyaltyDiscount > 0)
              line(
                'Remise fidélité ${tier.label} (-${(tier.discountRate * 100).round()}%)',
                '- ${formatDt(summary.loyaltyDiscount)}',
                color: Colors.green,
              ),
            line(
              'Livraison',
              summary.deliveryFee == 0
                  ? 'Offerte'
                  : formatDt(summary.deliveryFee),
            ),
            if (missingForFree > 0)
              Padding(
                padding: const EdgeInsets.only(top: 4, bottom: 4),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    LinearProgressIndicator(
                      value: summary.subtotal / Pricing.freeDeliveryThreshold,
                      borderRadius: BorderRadius.circular(4),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Plus que ${formatDt(missingForFree)} pour la livraison offerte',
                      style: TextStyle(
                        fontSize: 12,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            const Divider(),
            line('Total', formatDt(summary.total), bold: true),
            Align(
              alignment: Alignment.centerRight,
              child: Text(
                '+${summary.pointsEarned} points fidélité',
                style: TextStyle(color: scheme.primary, fontSize: 12),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
