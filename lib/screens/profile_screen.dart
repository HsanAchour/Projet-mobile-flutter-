import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/catalog_provider.dart';
import '../providers/orders_provider.dart';
import '../providers/theme_provider.dart';
import '../services/product_service.dart';
import '../utils/catalog_utils.dart';
import '../utils/loyalty.dart';
import '../utils/pricing.dart';

/// Profil : carte fidélité, tableau de bord d'achats (KPI), historique, réglages.
class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final orders = context.watch<OrdersProvider>();
    final themeMode = context.watch<ThemeProvider>().mode;
    final source = context.select<CatalogProvider, CatalogSource?>(
      (c) => c.source,
    );
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final spending = orders.spendingByCategory;
    final maxSpending = spending.isEmpty ? 1.0 : spending.first.value;

    return Scaffold(
      appBar: AppBar(title: const Text('Mon profil')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _LoyaltyCard(points: orders.points),
          const SizedBox(height: 20),
          Text('Mon tableau de bord', style: text.titleMedium),
          const SizedBox(height: 8),
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            childAspectRatio: 2.1,
            mainAxisSpacing: 8,
            crossAxisSpacing: 8,
            children: [
              _Kpi(
                icon: Icons.receipt_long,
                label: 'Commandes',
                value: '${orders.orders.length}',
              ),
              _Kpi(
                icon: Icons.payments,
                label: 'Total dépensé',
                value: formatDt(orders.totalSpent),
              ),
              _Kpi(
                icon: Icons.shopping_basket,
                label: 'Panier moyen',
                value: formatDt(orders.averageBasket),
              ),
              _Kpi(
                icon: Icons.savings,
                label: 'Économies',
                value: formatDt(orders.totalSaved),
              ),
            ],
          ),
          if (spending.isNotEmpty) ...[
            const SizedBox(height: 20),
            Text('Dépenses par catégorie', style: text.titleMedium),
            const SizedBox(height: 8),
            for (final e in spending.take(5))
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  children: [
                    SizedBox(
                      width: 124,
                      child: Text(
                        categoryLabel(e.key),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    Expanded(
                      child: TweenAnimationBuilder<double>(
                        tween: Tween(begin: 0, end: e.value / maxSpending),
                        duration: const Duration(milliseconds: 800),
                        curve: Curves.easeOutCubic,
                        builder: (_, v, _) => LinearProgressIndicator(
                          value: v,
                          minHeight: 12,
                          borderRadius: BorderRadius.circular(6),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    SizedBox(
                      width: 86,
                      child: Text(
                        formatDt(e.value),
                        textAlign: TextAlign.right,
                        style: const TextStyle(fontSize: 12),
                      ),
                    ),
                  ],
                ),
              ),
          ],
          const SizedBox(height: 20),
          Text('Historique des commandes', style: text.titleMedium),
          if (orders.orders.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Text(
                'Aucune commande pour le moment.',
                style: TextStyle(color: scheme.onSurfaceVariant),
              ),
            ),
          for (final o in orders.orders)
            Card(
              child: ExpansionTile(
                leading: const Icon(Icons.inventory_2_outlined),
                title: Text('${o.id} • ${formatDt(o.total)}'),
                subtitle: Text(
                  '${_date(o.date)} • ${o.itemCount} article(s) • +${o.pointsEarned} pts',
                ),
                children: [
                  for (final i in o.items)
                    ListTile(
                      dense: true,
                      title: Text(i.product.title),
                      trailing: Text(
                        '${i.quantity} × ${i.product.formattedPrice}',
                      ),
                    ),
                ],
              ),
            ),
          const SizedBox(height: 20),
          Text('Apparence', style: text.titleMedium),
          const SizedBox(height: 8),
          SegmentedButton<ThemeMode>(
            segments: const [
              ButtonSegment(
                value: ThemeMode.light,
                icon: Icon(Icons.light_mode),
                label: Text('Clair'),
              ),
              ButtonSegment(
                value: ThemeMode.system,
                icon: Icon(Icons.brightness_auto),
                label: Text('Auto'),
              ),
              ButtonSegment(
                value: ThemeMode.dark,
                icon: Icon(Icons.dark_mode),
                label: Text('Sombre'),
              ),
            ],
            selected: {themeMode},
            onSelectionChanged: (s) =>
                context.read<ThemeProvider>().setMode(s.first),
          ),
          const SizedBox(height: 20),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(
              source == CatalogSource.api ? Icons.cloud_done : Icons.cloud_off,
            ),
            title: const Text('Source du catalogue'),
            subtitle: Text(
              source == CatalogSource.api
                  ? 'API dummyjson.com (en ligne)'
                  : 'Données locales (hors ligne)',
            ),
          ),
          const ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(Icons.school_outlined),
            title: Text('MiniShop • Projet Flutter'),
            subtitle: Text('IHEC Carthage — 3e année BI'),
          ),
        ],
      ),
    );
  }

  static String _date(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
}

class _LoyaltyCard extends StatelessWidget {
  final int points;
  const _LoyaltyCard({required this.points});

  @override
  Widget build(BuildContext context) {
    final tier = tierFor(points);
    final next = tier.next;
    final colors = switch (tier) {
      LoyaltyTier.bronze => [const Color(0xFF8D5524), const Color(0xFFC68642)],
      LoyaltyTier.argent => [const Color(0xFF607D8B), const Color(0xFFB0BEC5)],
      LoyaltyTier.or => [const Color(0xFFB8860B), const Color(0xFFFFD54F)],
    };
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: colors,
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: colors.first.withValues(alpha: 0.4),
            blurRadius: 16,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: DefaultTextStyle(
        style: const TextStyle(color: Colors.white),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.workspace_premium,
                  color: Colors.white,
                  size: 32,
                ),
                const SizedBox(width: 8),
                Text(
                  'Club MiniShop • ${tier.label}',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              '$points points',
              style: const TextStyle(fontSize: 32, fontWeight: FontWeight.w900),
            ),
            Text(
              tier.discountRate > 0
                  ? 'Remise automatique de ${(tier.discountRate * 100).round()}% sur vos commandes'
                  : '1 point par tranche de 10 DT dépensés',
            ),
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: progressToNextTier(points),
                minHeight: 8,
                color: Colors.white,
                backgroundColor: Colors.white24,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              next == null
                  ? 'Niveau maximum atteint 🎉'
                  : 'Encore ${next.minPoints - points} points pour le niveau ${next.label}',
              style: const TextStyle(fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }
}

class _Kpi extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  const _Kpi({required this.icon, required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Row(
          children: [
            Icon(icon, color: scheme.primary),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      value,
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                    ),
                  ),
                  Text(
                    label,
                    style: TextStyle(
                      fontSize: 12,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
