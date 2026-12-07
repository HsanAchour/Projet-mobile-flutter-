import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../models/chat_message.dart';
import '../models/product.dart';
import '../providers/ai_assistant_provider.dart';
import '../providers/cart_provider.dart';
import '../providers/catalog_provider.dart';
import '../services/voice_service.dart';
import '../widgets/product_image.dart';
import 'assistant_sheet.dart';
import 'home_screen.dart';

/// Exemples de demandes, dans plusieurs langues, pour lancer la conversation.
const _suggestions = [
  'Je cherche un smartphone à moins de 1500 DT',
  'Compare les deux parfums les mieux notés',
  'عندي 300 دينار، شنوة تنصحني نشري؟',
  'Gift ideas for my mom under 150 DT',
  'Ajoute le mascara Essence au panier',
  'Combien de points fidélité j\'ai ?',
];

/// Écran de chat avec « Mini », l'assistant IA agentique (Gemini).
class AiAssistantScreen extends StatefulWidget {
  const AiAssistantScreen({super.key});

  @override
  State<AiAssistantScreen> createState() => _AiAssistantScreenState();
}

class _AiAssistantScreenState extends State<AiAssistantScreen> {
  final _input = TextEditingController();
  final _scroll = ScrollController();
  final _voice = const VoiceService();
  String _voiceLocale = voiceLocales.first.$1;
  bool _listening = false;
  bool _autoSpeak = false;

  @override
  void dispose() {
    _voice.stop();
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _scrollToEnd() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo(
          _scroll.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _send([String? text]) async {
    final ai = context.read<AiAssistantProvider>();
    final value = (text ?? _input.text).trim();
    if (value.isEmpty || ai.isBusy) return;
    _input.clear();
    _scrollToEnd();
    await ai.send(value);
    _scrollToEnd();
    final last = ai.messages.isEmpty ? null : ai.messages.last;
    if (_autoSpeak && last != null && last.role == ChatRole.assistant) {
      _voice.speak(last.text, guessSpeechLocale(last.text, _voiceLocale));
    }
  }

  /// Message vocal : dictée → texte → envoi automatique.
  Future<void> _listen() async {
    if (_listening) return;
    setState(() => _listening = true);
    try {
      final text = await _voice.listen(_voiceLocale);
      if (!mounted) return;
      if (text != null && text.trim().isNotEmpty) {
        await _send(text);
      }
    } on PlatformException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          content: Text(
            e.code == 'unavailable'
                ? 'Aucun service de reconnaissance vocale sur cet appareil.'
                : 'Micro indisponible : ${e.message}',
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _listening = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ai = context.watch<AiAssistantProvider>();
    final scheme = Theme.of(context).colorScheme;
    final messages = ai.messages;

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Mini • Assistant IA'),
            Text(
              'Gemini • ${ai.modelName}',
              style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
            ),
          ],
        ),
        actions: [
          if (_voice.isSupported)
            PopupMenuButton<String>(
              tooltip: 'Langue de la dictée',
              icon: const Icon(Icons.translate),
              initialValue: _voiceLocale,
              onSelected: (v) => setState(() => _voiceLocale = v),
              itemBuilder: (_) => [
                for (final (code, label) in voiceLocales)
                  CheckedPopupMenuItem(
                    value: code,
                    checked: code == _voiceLocale,
                    child: Text(label),
                  ),
              ],
            ),
          if (_voice.isSupported)
            IconButton(
              tooltip: _autoSpeak
                  ? 'Ne plus lire les réponses'
                  : 'Lire les réponses à voix haute',
              icon: Icon(
                _autoSpeak ? Icons.volume_up : Icons.volume_off_outlined,
              ),
              onPressed: () {
                setState(() => _autoSpeak = !_autoSpeak);
                if (!_autoSpeak) _voice.stop();
              },
            ),
          PopupMenuButton<String>(
            onSelected: (v) {
              if (v == 'clear') ai.clear();
              if (v == 'budget') showAssistantSheet(context);
            },
            itemBuilder: (_) => const [
              PopupMenuItem(
                value: 'budget',
                child: Text('Assistant budget (hors ligne)'),
              ),
              PopupMenuItem(
                value: 'clear',
                child: Text('Nouvelle conversation'),
              ),
            ],
          ),
        ],
      ),
      body: Column(
        children: [
          if (!ai.isConfigured) const _SetupBanner(),
          Expanded(
            child: messages.isEmpty
                ? _Welcome(onPick: _send, enabled: ai.isConfigured)
                : ListView.builder(
                    controller: _scroll,
                    padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
                    itemCount: messages.length + (ai.isBusy ? 1 : 0),
                    itemBuilder: (context, i) => i == messages.length
                        ? _Thinking(actions: ai.liveActions)
                        : _Bubble(
                            message: messages[i],
                            onSpeak: _voice.isSupported
                                ? (t) => _voice.speak(
                                    t,
                                    guessSpeechLocale(t, _voiceLocale),
                                  )
                                : null,
                          ),
                  ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 6, 12, 10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: TextField(
                      controller: _input,
                      minLines: 1,
                      maxLines: 4,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => _send(),
                      decoration: InputDecoration(
                        hintText: _listening
                            ? 'Je vous écoute…'
                            : 'Écrivez ou dictez votre demande…',
                        filled: true,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(24),
                          borderSide: BorderSide.none,
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: 12,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  if (_voice.isSupported)
                    _MicButton(
                      listening: _listening,
                      onTap: ai.isBusy ? null : _listen,
                    ),
                  const SizedBox(width: 4),
                  IconButton.filled(
                    tooltip: 'Envoyer',
                    onPressed: ai.isBusy ? null : () => _send(),
                    icon: const Icon(Icons.send),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SetupBanner extends StatelessWidget {
  const _SetupBanner();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      color: scheme.errorContainer,
      padding: const EdgeInsets.all(12),
      child: Row(
        children: [
          Icon(Icons.key_off, color: scheme.onErrorContainer),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Clé Gemini absente. Lancez l\'app avec run_gemini.ps1 '
              '(ou --dart-define=GEMINI_API_KEY=...). Le reste de MiniShop fonctionne normalement.',
              style: TextStyle(color: scheme.onErrorContainer, fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }
}

class _Welcome extends StatelessWidget {
  final ValueChanged<String> onPick;
  final bool enabled;
  const _Welcome({required this.onPick, required this.enabled});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        const SizedBox(height: 12),
        Center(
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0.7, end: 1),
            duration: const Duration(milliseconds: 700),
            curve: Curves.elasticOut,
            builder: (_, v, child) => Transform.scale(scale: v, child: child),
            child: CircleAvatar(
              radius: 40,
              backgroundColor: scheme.primaryContainer,
              child: Icon(Icons.auto_awesome, size: 40, color: scheme.primary),
            ),
          ),
        ),
        const SizedBox(height: 16),
        Text(
          'Bonjour, je suis Mini',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        const SizedBox(height: 8),
        Text(
          'Je cherche, compare et conseille les produits MiniShop, et je peux remplir '
          'votre panier. Écrivez ou parlez dans votre langue : français, العربية, '
          'تونسي, English…',
          textAlign: TextAlign.center,
          style: TextStyle(color: scheme.onSurfaceVariant),
        ),
        const SizedBox(height: 20),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          alignment: WrapAlignment.center,
          children: [
            for (final s in _suggestions)
              ActionChip(
                label: Text(s),
                onPressed: enabled ? () => onPick(s) : null,
              ),
          ],
        ),
      ],
    );
  }
}

class _MicButton extends StatelessWidget {
  final bool listening;
  final VoidCallback? onTap;
  const _MicButton({required this.listening, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 250),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        boxShadow: listening
            ? [
                BoxShadow(
                  color: scheme.error.withValues(alpha: 0.5),
                  blurRadius: 16,
                  spreadRadius: 2,
                ),
              ]
            : const [],
      ),
      child: IconButton.filledTonal(
        tooltip: 'Message vocal',
        onPressed: onTap,
        style: listening
            ? IconButton.styleFrom(backgroundColor: scheme.error)
            : null,
        icon: Icon(
          listening ? Icons.mic : Icons.mic_none,
          color: listening ? scheme.onError : null,
        ),
      ),
    );
  }
}

class _Bubble extends StatelessWidget {
  final ChatMessage message;
  final ValueChanged<String>? onSpeak;
  const _Bubble({required this.message, this.onSpeak});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isUser = message.role == ChatRole.user;
    final isError = message.role == ChatRole.error;
    final catalog = context.read<CatalogProvider>();
    final products = [
      for (final id in message.productIds)
        if (catalog.byId(id) != null) catalog.byId(id)!,
    ];

    final bubble = Container(
      constraints: BoxConstraints(
        maxWidth: MediaQuery.sizeOf(context).width * 0.82,
      ),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: isUser
            ? scheme.primary
            : isError
            ? scheme.errorContainer
            : scheme.surfaceContainerHigh,
        borderRadius: BorderRadius.only(
          topLeft: const Radius.circular(18),
          topRight: const Radius.circular(18),
          bottomLeft: Radius.circular(isUser ? 18 : 4),
          bottomRight: Radius.circular(isUser ? 4 : 18),
        ),
      ),
      child: SelectableText(
        message.text,
        style: TextStyle(
          color: isUser
              ? scheme.onPrimary
              : isError
              ? scheme.onErrorContainer
              : scheme.onSurface,
          fontSize: 15,
        ),
      ),
    );

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(
        crossAxisAlignment: isUser
            ? CrossAxisAlignment.end
            : CrossAxisAlignment.start,
        children: [
          if (message.actions.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Wrap(
                spacing: 6,
                runSpacing: 4,
                children: [
                  for (final a in message.actions) _ActionChip(label: a),
                ],
              ),
            ),
          // Directionality auto : le texte arabe s'affiche de droite à gauche
          Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Flexible(child: bubble),
              if (!isUser && !isError && onSpeak != null)
                IconButton(
                  visualDensity: VisualDensity.compact,
                  tooltip: 'Lire la réponse',
                  icon: const Icon(Icons.volume_up_outlined, size: 20),
                  onPressed: () => onSpeak!(message.text),
                ),
            ],
          ),
          if (products.isNotEmpty) ...[
            const SizedBox(height: 8),
            SizedBox(
              height: 178,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: products.length,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (_, i) => _MiniProductCard(product: products[i]),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _ActionChip extends StatelessWidget {
  final String label;
  const _ActionChip({required this.label});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: scheme.tertiaryContainer,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.bolt, size: 14, color: scheme.onTertiaryContainer),
          const SizedBox(width: 3),
          Flexible(
            child: Text(
              label,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12, color: scheme.onTertiaryContainer),
            ),
          ),
        ],
      ),
    );
  }
}

class _Thinking extends StatelessWidget {
  final List<String> actions;
  const _Thinking({required this.actions});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final a in actions)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: _ActionChip(label: a),
            ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: scheme.surfaceContainerHigh,
              borderRadius: BorderRadius.circular(18),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: scheme.primary,
                  ),
                ),
                const SizedBox(width: 10),
                const Text('Mini réfléchit…'),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MiniProductCard extends StatelessWidget {
  final Product product;
  const _MiniProductCard({required this.product});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final inCart = context.select<CartProvider, int>(
      (c) => c.quantityOf(product.id),
    );
    return SizedBox(
      width: 136,
      child: Card(
        margin: EdgeInsets.zero,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => openProduct(context, product),
          child: Padding(
            padding: const EdgeInsets.all(6),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: ProductImage(
                    product: product,
                    hero: false,
                    iconSize: 32,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  product.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                  ),
                ),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        product.formattedPrice,
                        style: TextStyle(
                          color: scheme.primary,
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                        ),
                      ),
                    ),
                    if (inCart > 0)
                      Icon(Icons.shopping_cart, size: 16, color: scheme.primary)
                    else if (!product.inStock)
                      Text(
                        'Rupture',
                        style: TextStyle(fontSize: 11, color: scheme.error),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
