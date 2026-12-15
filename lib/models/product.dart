/// Modèle métier d'un produit du catalogue.
///
/// Les champs viennent soit de l'API dummyjson.com, soit des données locales
/// de secours (data/products_data.dart).
class Product {
  final int id;
  final String title;
  final String description;
  final String category;
  final double price; // prix en DT
  final double? rating; // null = pas encore noté
  final int stock;
  final String? thumbnail;
  final String? brand;
  final double discountPercentage; // remise affichée (0 = pas de promo)
  final List<String> images;
  final List<String> tags; // étiquettes de l'API, utiles à la recherche

  const Product({
    required this.id,
    required this.title,
    required this.description,
    required this.category,
    required this.price,
    this.rating, // rating optionnel : vaut null si on ne le donne pas
    this.stock = 0, // stock optionnel : vaut 0 par défaut
    this.thumbnail, // thumbnail optionnel : vaut null si on ne le donne pas
    this.brand,
    this.discountPercentage = 0,
    this.images = const [],
    this.tags = const [],
  });

  bool get inStock => stock > 0; // un getter : se lit comme un attribut

  /// Stock faible : on affiche « Plus que N » pour créer l'urgence.
  bool get lowStock => stock > 0 && stock <= 5;

  /// On n'affiche une promo qu'à partir de 5 % (en dessous, c'est du bruit).
  bool get hasDiscount => discountPercentage >= 5;

  /// Prix « barré » avant remise.
  double get oldPrice => price / (1 - discountPercentage / 100);

  String get formattedPrice => '${price.toStringAsFixed(2)} DT';

  Product copyWith({int? id, int? stock}) => Product(
    id: id ?? this.id,
    title: title,
    description: description,
    category: category,
    price: price,
    rating: rating,
    stock: stock ?? this.stock,
    thumbnail: thumbnail,
    brand: brand,
    discountPercentage: discountPercentage,
    images: images,
    tags: tags,
  );

  /// Construit un produit à partir du JSON (API ou stockage local).
  factory Product.fromJson(Map<String, dynamic> json) => Product(
    id: json['id'] as int,
    title: json['title'] as String,
    description: (json['description'] ?? '') as String,
    category: (json['category'] ?? 'autre') as String,
    price: (json['price'] as num).toDouble(),
    rating: (json['rating'] as num?)?.toDouble(),
    stock: (json['stock'] ?? 0) as int,
    thumbnail: json['thumbnail'] as String?,
    brand: json['brand'] as String?,
    discountPercentage: ((json['discountPercentage'] ?? 0) as num).toDouble(),
    images: [for (final i in (json['images'] ?? const []) as List) '$i'],
    tags: [for (final t in (json['tags'] ?? const []) as List) '$t'],
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'description': description,
    'category': category,
    'price': price,
    'rating': rating,
    'stock': stock,
    'thumbnail': thumbnail,
    'brand': brand,
    'discountPercentage': discountPercentage,
    'images': images,
    'tags': tags,
  };
}
