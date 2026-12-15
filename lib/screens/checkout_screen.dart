import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/cart_provider.dart';
import '../providers/catalog_provider.dart';
import '../providers/orders_provider.dart';
import '../utils/loyalty.dart';
import 'cart_screen.dart';
import 'order_success_screen.dart';

/// Modes de paiement proposés (tous simulés : aucune donnée bancaire saisie).
const paymentMethods = <(String, IconData, String)>[
  ('Carte bancaire', Icons.credit_card, 'Paiement sécurisé simulé'),
  ('Paiement à la livraison', Icons.payments_outlined, 'Espèces au livreur'),
  (
    'e-Dinar',
    Icons.account_balance_wallet_outlined,
    'Portefeuille mobile simulé',
  ),
];

/// Écran de paiement simulé : formulaire validé + récapitulatif.
class CheckoutScreen extends StatefulWidget {
  const CheckoutScreen({super.key});

  @override
  State<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends State<CheckoutScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _address = TextEditingController();
  String _payment = paymentMethods.first.$1;
  bool _processing = false;
  // après un premier essai, les erreurs se mettent à jour pendant la saisie
  AutovalidateMode _autovalidate = AutovalidateMode.disabled;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _address.dispose();
    super.dispose();
  }

  Future<void> _confirm() async {
    if (!_formKey.currentState!.validate()) {
      setState(() => _autovalidate = AutovalidateMode.onUserInteraction);
      return;
    }
    final cart = context.read<CartProvider>();
    final catalog = context.read<CatalogProvider>();
    final orders = context.read<OrdersProvider>();
    final navigator = Navigator.of(context);

    final shownTotal = cart
        .summary(loyaltyRate: orders.tier.discountRate)
        .total;

    setState(() => _processing = true);
    await Future.delayed(
      const Duration(milliseconds: 1600),
    ); // « appel bancaire »
    if (!mounted) return;

    // Vérification finale du stock et des prix : on ne facture jamais un
    // montant différent de celui affiché sur le bouton.
    cart.syncWithCatalog(catalog.byId);
    final summary = cart.summary(loyaltyRate: orders.tier.discountRate);
    if (cart.isEmpty || (summary.total - shownTotal).abs() > 0.005) {
      setState(() => _processing = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          content: Text(
            cart.isEmpty
                ? 'Ces produits ne sont plus disponibles.'
                : 'Le panier a changé (stock ou prix) : vérifiez le nouveau '
                      'total avant de payer.',
          ),
        ),
      );
      return;
    }
    final tierBefore = orders.tier;
    final order = orders.placeOrder(
      items: cart.items,
      summary: summary,
      paymentMethod: _payment,
      customerName: _name.text.trim(),
    );
    catalog.decrementStock(order.items); // le stock baisse réellement
    cart.clear();
    navigator.pushReplacement(
      MaterialPageRoute(
        builder: (_) => OrderSuccessScreen(
          order: order,
          newTier: orders.tier != tierBefore ? orders.tier : null,
        ),
      ),
      result: true, // prévient le panier que la commande est passée
    );
  }

  @override
  Widget build(BuildContext context) {
    final cart = context.watch<CartProvider>();
    final tier = context.select<OrdersProvider, LoyaltyTier>((o) => o.tier);
    final summary = cart.summary(loyaltyRate: tier.discountRate);
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Paiement')),
      body: AbsorbPointer(
        absorbing: _processing,
        child: Form(
          key: _formKey,
          autovalidateMode: _autovalidate,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text('Livraison', style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 8),
              TextFormField(
                controller: _name,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Nom complet',
                  prefixIcon: Icon(Icons.person_outline),
                  border: OutlineInputBorder(),
                ),
                validator: (v) => (v == null || v.trim().length < 3)
                    ? 'Entrez votre nom'
                    : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _phone,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(
                  labelText: 'Téléphone',
                  hintText: '8 chiffres',
                  prefixText: '+216 ',
                  prefixIcon: Icon(Icons.phone_outlined),
                  border: OutlineInputBorder(),
                ),
                validator: (v) =>
                    RegExp(r'^\d{8}$').hasMatch((v ?? '').replaceAll(' ', ''))
                    ? null
                    : 'Numéro tunisien à 8 chiffres',
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _address,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Adresse de livraison',
                  prefixIcon: Icon(Icons.home_outlined),
                  border: OutlineInputBorder(),
                ),
                validator: (v) => (v == null || v.trim().length < 8)
                    ? 'Adresse trop courte'
                    : null,
              ),
              const SizedBox(height: 20),
              Text(
                'Mode de paiement',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              for (final (label, icon, subtitle) in paymentMethods)
                Card(
                  color: _payment == label ? scheme.primaryContainer : null,
                  child: ListTile(
                    leading: Icon(icon),
                    title: Text(label),
                    subtitle: Text(subtitle),
                    trailing: Icon(
                      _payment == label
                          ? Icons.check_circle
                          : Icons.circle_outlined,
                    ),
                    onTap: () => setState(() => _payment = label),
                  ),
                ),
              const SizedBox(height: 12),
              SummaryCard(summary: summary, tier: tier),
              const SizedBox(height: 8),
              Text(
                'Démonstration pédagogique : aucun paiement réel n\'est effectué.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
              ),
            ],
          ),
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: FilledButton(
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(52),
            ),
            onPressed: _processing || cart.isEmpty ? null : _confirm,
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 250),
              child: _processing
                  ? const SizedBox(
                      key: ValueKey('loading'),
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(strokeWidth: 2.5),
                    )
                  : Text(
                      'Payer ${summary.total.toStringAsFixed(2)} DT',
                      key: const ValueKey('label'),
                    ),
            ),
          ),
        ),
      ),
    );
  }
}
