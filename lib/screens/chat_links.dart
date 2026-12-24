import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../api.dart';
import '../ui.dart';
import 'common.dart';
import 'packs.dart';
import 'product.dart';

final _link = RegExp(r'(?:https?://|www\.|prix2gros\.fr/)[^\s<>"*]+', caseSensitive: false);

typedef _Preview = ({String titre, String image, String texte, double prix});

/// Lien vers un article Prix2Gros (produit ou pack).
typedef ItemLink = ({bool pack, int id});

ItemLink? itemLink(String url) {
  final u = Uri.tryParse(url.startsWith('http') ? url : 'https://$url');
  if (u == null || !(u.host == 'prix2gros.fr' || u.host == 'www.prix2gros.fr')) return null;
  final path = u.path.toLowerCase();
  final id = int.tryParse(u.queryParameters['id'] ?? RegExp(r'/(?:produit|pack)/(\d+)').firstMatch(path)?.group(1) ?? '');
  if (id == null) return null;
  final pack = u.queryParameters['type'] == 'pack' || path.contains('pack');
  if (!pack && !(path.contains('produit') || path.contains('product') || path.endsWith('lien.php'))) return null;
  return (pack: pack, id: id);
}

final Map<String, Future<_Preview>> _cache = {};

Future<_Preview> _load(ItemLink l) {
  final key = '${l.pack}-${l.id}';
  return _cache[key] ??= () async {
    try {
      if (l.pack) {
        final p = (await Api.instance.get('packs_detail.php', {'id': '${l.id}'}))['pack'] as Map;
        return (titre: '${p['nom']}', image: '${p['image_principale_url'] ?? ''}', texte: '${p['description'] ?? p['contenu_pack'] ?? ''}', prix: asNum(p['prix']));
      }
      final d = await Api.instance.product(l.id);
      return (titre: d.base.nom, image: d.images.isEmpty ? '' : d.images.first, texte: d.description, prix: d.base.prixAffiche);
    } catch (_) {
      _cache.remove(key); // nouvel essai au prochain affichage
      rethrow;
    }
  }();
}

/// Aperçu d'un article : image, titre, quelques lignes et bouton.
class ItemPreview extends StatelessWidget {
  const ItemPreview({super.key, required this.link, this.titre = 'Article Prix2Gros'});
  final ItemLink link;
  final String titre;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<_Preview>(
      future: _load(link),
      builder: (context, s) {
        final p = s.data;
        void open() => Navigator.of(context).push(MaterialPageRoute(
              builder: (_) => link.pack ? PackDetailScreen(id: link.id) : ProductScreen(id: link.id, title: p?.titre ?? titre),
            ));
        final texte = (p?.texte ?? '').replaceAll(RegExp(r'<[^>]*>'), ' ').replaceAll(RegExp(r'\s+'), ' ').trim();
        return Container(
          width: 240,
          margin: const EdgeInsets.symmetric(vertical: 4),
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: const Color(0xFFE5E5E5))),
          child: InkWell(
            onTap: open,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
              SizedBox(height: 150, child: ProductImage(url: p?.image, fit: BoxFit.contain)),
              Padding(
                padding: const EdgeInsets.all(8),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Text(p?.titre ?? titre, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800, color: p2gText)),
                  if (p != null && p.prix > 0) Text(fcfa(p.prix), style: const TextStyle(fontWeight: FontWeight.w900, color: p2gRed)),
                  if (texte.isNotEmpty) Text(texte, maxLines: 3, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, color: p2gTextLight)),
                  const SizedBox(height: 6),
                  FilledButton(
                    style: FilledButton.styleFrom(backgroundColor: p2gRed, visualDensity: VisualDensity.compact),
                    onPressed: open,
                    child: Text(link.pack ? 'Voir le pack' : 'Voir le produit'),
                  ),
                ]),
              ),
            ]),
          ),
        );
      },
    );
  }
}

/// Texte d'un message : liens cliquables en bleu, aperçu sous les liens d'articles.
class MessageText extends StatefulWidget {
  const MessageText({super.key, required this.text, required this.mine});
  final String text;
  final bool mine;

  @override
  State<MessageText> createState() => _MessageTextState();
}

class _MessageTextState extends State<MessageText> {
  final List<TapGestureRecognizer> _taps = [];

  void _clear() {
    for (final t in _taps) {
      t.dispose();
    }
    _taps.clear();
  }

  @override
  void dispose() {
    _clear();
    super.dispose();
  }

  void _open(String url) {
    final item = itemLink(url);
    if (item == null) {
      launchUrl(Uri.parse(url.startsWith('http') ? url : 'https://$url'), mode: LaunchMode.externalApplication);
    } else {
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => item.pack ? PackDetailScreen(id: item.id) : ProductScreen(id: item.id, title: 'Produit')));
    }
  }

  @override
  Widget build(BuildContext context) {
    _clear();
    final text = widget.text;
    final spans = <InlineSpan>[];
    final items = <ItemLink>{};
    // Bleu clair sur la bulle rouge pour rester lisible.
    final blue = widget.mine ? const Color(0xFFBFDBFF) : const Color(0xFF1565C0);
    var end = 0;
    for (final m in _link.allMatches(text)) {
      final url = m.group(0)!.replaceFirst(RegExp(r'[.,;:!?)\]]+$'), '');
      spans.add(TextSpan(text: text.substring(end, m.start)));
      final tap = TapGestureRecognizer()..onTap = () => _open(url);
      _taps.add(tap);
      spans.add(TextSpan(text: url, recognizer: tap, style: TextStyle(color: blue, decoration: TextDecoration.underline, decorationColor: blue)));
      end = m.start + url.length;
      final item = itemLink(url);
      if (item != null) items.add(item);
    }
    spans.add(TextSpan(text: text.substring(end)));
    return Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
      Text.rich(TextSpan(children: spans), style: TextStyle(color: widget.mine ? Colors.white : p2gText)),
      for (final i in items) ItemPreview(link: i),
    ]);
  }
}
