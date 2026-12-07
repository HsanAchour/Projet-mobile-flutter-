import 'cart_item.dart';

/// Une commande validée (paiement simulé), gardée dans l'historique.
class Order {
  final String id;
  final DateTime date;
  final List<CartItem> items;
  final double subtotal;
  final double discount;
  final double deliveryFee;
  final double total;
  final int pointsEarned;
  final String paymentMethod;
  final String customerName;

  const Order({
    required this.id,
    required this.date,
    required this.items,
    required this.subtotal,
    required this.discount,
    required this.deliveryFee,
    required this.total,
    required this.pointsEarned,
    required this.paymentMethod,
    required this.customerName,
  });

  int get itemCount => items.fold(0, (sum, i) => sum + i.quantity);

  factory Order.fromJson(Map<String, dynamic> json) => Order(
    id: json['id'] as String,
    date: DateTime.parse(json['date'] as String),
    items: [
      for (final i in json['items'] as List)
        CartItem.fromJson(i as Map<String, dynamic>),
    ],
    subtotal: (json['subtotal'] as num).toDouble(),
    discount: (json['discount'] as num).toDouble(),
    deliveryFee: (json['deliveryFee'] as num).toDouble(),
    total: (json['total'] as num).toDouble(),
    pointsEarned: json['pointsEarned'] as int,
    paymentMethod: json['paymentMethod'] as String,
    customerName: (json['customerName'] ?? '') as String,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'date': date.toIso8601String(),
    'items': [for (final i in items) i.toJson()],
    'subtotal': subtotal,
    'discount': discount,
    'deliveryFee': deliveryFee,
    'total': total,
    'pointsEarned': pointsEarned,
    'paymentMethod': paymentMethod,
    'customerName': customerName,
  };
}
