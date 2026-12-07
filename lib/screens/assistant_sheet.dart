import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/cart_provider.dart';
import '../providers/catalog_provider.dart';
import '../utils/catalog_utils.dart';
import '../utils/pricing.dart';
import '../utils/shopping_assistant.dart';
import '../widgets/product_image.dart';
import '../widgets/rating_stars.dart';

void showAssistantSheet(BuildContext context) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    useSafeArea: true,
    builder: (_) => const AssistantSheet(),
  );
}

/// Assistant d'achat : l'utilisateur donne un budget, une catégorie et un
/// objectif ; l'assistant compose le meilleur panier possible.
class AssistantSheet extends StatefulWidget {
  const AssistantSheet({super.key});

  @override
  State<AssistantSheet> createState() => _AssistantSheetState();
}

class _AssistantSheetState extends State<AssistantSheet> {
  double _budget = 500;
  String? _category;
  AssistantGoal _goal = AssistantGoal.bestRated;

  @override
  Widget build(BuildContext context) {
    final catalog = context.watch<CatalogProvider>();
    final suggestion = suggestBundle(
      catalog.products,
      budget: _budget,
      category: _category,
      goal: _goal,
    );
    final scheme = Theme.of(context).colorScheme;

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.85,
      maxChildSize: 0.95,
      builder: (context, scroll) => ListView(
        controller: scroll,
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        children: [
          Row(
            children: [
              Icon(Icons.auto_awesome, color: scheme.primary),
              const SizedBox(width: 8),
              Text(
                'Assistant d\'achat',
                style: Theme.of(context).textTheme.titleLarge,
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'Indiquez votre budget, je compose le meilleur panier possible.',
            style: TextStyle(color: scheme.onSurfaceVariant),
          ),
          const SizedBox(height: 16),
          Text(
            'Budget : ${formatDt(_budget)}',
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
          Slider(
            value: _budget,
            min: 20,
            max: 5000,
            divisions: 249,
            label: formatDt(_budget),
            onChanged: (v) => setState(() => _budget = v),
          ),
          SegmentedButton<AssistantGoal>(
            segments: const [
              ButtonSegment(
                value: AssistantGoal.bestRated,
                icon: Icon(Icons.star),
                label: Text('Mieux notés'),
              ),
              ButtonSegment(
                value: AssistantGoal.mostItems,
                icon: Icon(Icons.shopping_basket),
                label: Text('Max d\'articles'),
              ),
            ],
            selected: {_goal},
            onSelectionChanged: (s) => setState(() => _goal = s.first),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 48,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                ChoiceChip(
                  label: const Text('Toutes'),
                  selected: _category == null,
                  onSelected: (_) => setState(() => _category = null),
                ),
                for (final c in catalog.categories)
                  Padding(
                    padding: const EdgeInsets.only(left: 6),
                    child: ChoiceChip(
                      label: Text(categoryLabel(c)),
                      selected: _category == c,
                      onSelected: (_) => setState(() => _category = c),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Card(
            color: scheme.secondaryContainer,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      suggestion.products.isEmpty
                          ? 'Aucun produit ne rentre dans ce budget.'
                          : '${suggestion.products.length} produit(s) • ${formatDt(suggestion.total)}\n'
                                'Reste ${formatDt(suggestion.remaining)} • note moyenne ${suggestion.averageRating.toStringAsFixed(1)}/5',
                    ),
                  ),
                ],
              ),
            ),
          ),
          for (final p in suggestion.products)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: SizedBox(
                width: 52,
                height: 52,
                child: ProductImage(product: p, hero: false, iconSize: 24),
              ),
              title: Text(
                p.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              subtitle: RatingStars(rating: p.rating, size: 12),
              trailing: Text(
                p.formattedPrice,
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
          const SizedBox(height: 12),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(48),
            ),
            onPressed: suggestion.products.isEmpty
                ? null
                : () {
                    final cart = context.read<CartProvider>();
                    var added = 0;
                    for (final p in suggestion.products) {
                      if (cart.add(p) == AddResult.added) added++;
                    }
                    Navigator.pop(context);
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        behavior: SnackBarBehavior.floating,
                        content: Text(
                          '$added produit(s) ajouté(s) au panier par l\'assistant',
                        ),
                      ),
                    );
                  },
            icon: const Icon(Icons.add_shopping_cart),
            label: const Text('Tout ajouter au panier'),
          ),
        ],
      ),
    );
  }
}
