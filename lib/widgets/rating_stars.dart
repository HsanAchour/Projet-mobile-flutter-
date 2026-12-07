import 'package:flutter/material.dart';

class RatingStars extends StatelessWidget {
  final double? rating;
  final double size;

  const RatingStars({super.key, required this.rating, this.size = 16});

  @override
  Widget build(BuildContext context) {
    final raw = rating;
    if (raw == null) {
      return Text(
        'Pas encore noté',
        style: TextStyle(
          fontSize: 12,
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        ),
      );
    }
    // arrondi à la demi-étoile la plus proche (4.99 → 5 étoiles pleines)
    final r = (raw * 2).round() / 2;
    return Semantics(
      label: 'Note ${raw.toStringAsFixed(1)} sur 5',
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (int i = 1; i <= 5; i++)
            Icon(
              // étoile pleine, demi-étoile ou vide
              i <= r
                  ? Icons.star
                  : (r == i - 0.5 ? Icons.star_half : Icons.star_border),
              size: size,
              color: Colors.amber,
            ),
          const SizedBox(width: 4),
          Text(raw.toStringAsFixed(1), style: const TextStyle(fontSize: 12)),
        ],
      ),
    );
  }
}
