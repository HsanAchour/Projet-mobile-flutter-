/// Un message de la conversation avec l'assistant IA.
enum ChatRole { user, assistant, error }

class ChatMessage {
  final ChatRole role;
  final String text;

  /// Produits à afficher sous forme de cartes cliquables sous la réponse.
  final List<int> productIds;

  /// Actions effectuées par l'agent pendant ce tour (ex. « Recherche : phone »).
  final List<String> actions;

  final DateTime time;

  ChatMessage({
    required this.role,
    required this.text,
    this.productIds = const [],
    this.actions = const [],
    DateTime? time,
  }) : time = time ?? DateTime.now();
}
