import 'package:minishop/data/products_data.dart';
import 'package:minishop/utils/catalog_utils.dart';
 
void main() {
  print('Nombre de produits : ${products.length}');
  print('Prix moyen : ${averagePrice(products).toStringAsFixed(2)} DT');
 
  final cheap = cheapest(products);
  print('Le moins cher : ${cheap?.title ?? 'aucun produit'}');
  print('Catégories : ${categories(products).join(', ')}');
 
  for (final p in products) {
    print('${p.title} : ${p.rating ?? 'pas encore noté'}');
  }
}
