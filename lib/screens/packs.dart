import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../api.dart';
import '../state.dart';
import '../ui.dart';
import 'auth.dart';
import 'common.dart';
import 'my_lists.dart';
import 'wave_waiting.dart';

/// Packs PME : liste, détail, panier, commande et paiement Wave (mêmes API que l'ancienne application).
List<Map> _maps(Object? v) => (v is List ? v : const []).whereType<Map>().toList();

void _snack(BuildContext context, String m) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

String _msg(Object e) => e.toString().replaceFirst('Exception: ', '');

Future<bool> _loggedIn(BuildContext context) async {
  if (Session.instance.isLoggedIn) return true;
  await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AuthScreen()));
  return Session.instance.isLoggedIn;
}

ButtonStyle _red() => FilledButton.styleFrom(backgroundColor: p2gRed, padding: const EdgeInsets.symmetric(vertical: 14));

class PacksScreen extends StatefulWidget {
  const PacksScreen({super.key});

  @override
  State<PacksScreen> createState() => _PacksScreenState();
}

class _PacksScreenState extends State<PacksScreen> {
  final _search = TextEditingController();
  final _scroll = ScrollController();
  Timer? _debounce;
  List<Map> _packs = [];
  int _page = 0;
  int _totalPages = 1;
  int _request = 0;
  bool _loading = false;
  String _sort = 'new';
  String? _error;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      if (!_loading && _scroll.position.pixels > _scroll.position.maxScrollExtent - 500) _load();
    });
    _load(reset: true);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _load({bool reset = false}) async {
    if (!reset && (_loading || _page >= _totalPages)) return;
    final request = ++_request;
    final page = reset ? 1 : _page + 1;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final r = await Api.instance.get('packs_list.php', {'page': '$page', 'q': _search.text.trim(), 'sort': _sort});
      if (!mounted || request != _request) return;
      setState(() {
        _packs = reset ? _maps(r['packs']) : [..._packs, ..._maps(r['packs'])];
        _page = page;
        _totalPages = asNum(r['total_pages']).toInt();
      });
    } catch (e) {
      if (mounted && request == _request) setState(() => _error = 'Impossible de charger les packs.');
    }
    if (mounted && request == _request) setState(() => _loading = false);
  }

  Future<void> _openCart() async {
    if (!await _loggedIn(context) || !mounted) return;
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => const PackCartScreen()));
  }

  Widget _card(Map p) => Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => PackDetailScreen(id: asNum(p['id']).toInt()))),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Expanded(child: ProductImage(url: p['image_url']?.toString())),
            Padding(
              padding: const EdgeInsets.all(10),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text('${p['nom']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, color: p2gText)),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  decoration: BoxDecoration(color: p2gRed, borderRadius: BorderRadius.circular(10)),
                  child: Text(fcfa(asNum(p['prix'])), textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 13)),
                ),
              ]),
            ),
          ]),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: p2gBg,
      appBar: redBar('Packs PME', actions: [
        IconButton(icon: const Icon(Icons.shopping_cart_outlined), onPressed: _openCart),
        PopupMenuButton<String>(
          icon: const Icon(Icons.sort),
          onSelected: (v) {
            _sort = v;
            _load(reset: true);
          },
          itemBuilder: (_) => const [
            PopupMenuItem(value: 'new', child: Text('Nouveautés')),
            PopupMenuItem(value: 'price_asc', child: Text('Prix croissant')),
            PopupMenuItem(value: 'price_desc', child: Text('Prix décroissant')),
          ],
        ),
      ]),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: TextField(
            controller: _search,
            onChanged: (_) {
              _debounce?.cancel();
              _debounce = Timer(const Duration(milliseconds: 400), () => _load(reset: true));
            },
            decoration: InputDecoration(hintText: 'Rechercher un pack…', isDense: true, prefixIcon: const Icon(Icons.search), filled: true, fillColor: Colors.white, border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none)),
          ),
        ),
        Expanded(
          child: RefreshIndicator(
            color: p2gRed,
            onRefresh: () => _load(reset: true),
            child: CustomScrollView(controller: _scroll, physics: const AlwaysScrollableScrollPhysics(), slivers: [
              if (_packs.isEmpty && !_loading) SliverToBoxAdapter(child: emptyState(Icons.inventory_2_outlined, _error ?? 'Aucun pack trouvé', 'Tirez pour actualiser.')),
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                sliver: SliverGrid(
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 2, mainAxisSpacing: 10, crossAxisSpacing: 10, childAspectRatio: 0.7),
                  delegate: SliverChildBuilderDelegate((_, i) => _card(_packs[i]), childCount: _packs.length),
                ),
              ),
              if (_loading) const SliverToBoxAdapter(child: Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator(color: p2gRed)))),
            ]),
          ),
        ),
      ]),
    );
  }
}

class PackDetailScreen extends StatelessWidget {
  const PackDetailScreen({super.key, required this.id});
  final int id;

  Future<void> _add(BuildContext context) async {
    if (!await _loggedIn(context)) return;
    try {
      await Api.instance.post('packs_cart.php', {'action': 'add', 'pack_id': id});
      if (context.mounted) Navigator.of(context).push(MaterialPageRoute(builder: (_) => const PackCartScreen()));
    } catch (e) {
      if (context.mounted) _snack(context, _msg(e));
    }
  }

  Future<void> _order(BuildContext context, Map p) async {
    if (!await _loggedIn(context) || !context.mounted) return;
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => PackCheckoutScreen(total: asNum(p['prix']), items: [{'pack_id': id, 'quantite': 1}])));
  }

  Future<void> _open(String url) => launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);

  @override
  Widget build(BuildContext context) {
    return LoadPage<Map>(
      title: 'Détail du pack',
      load: () async => (await Api.instance.get('packs_detail.php', {'id': '$id'}))['pack'] as Map,
      build: (context, p, _) {
        final extra = p['images_supplementaires'];
        final images = <String>[
          if ((p['image_principale_url'] ?? '').toString().isNotEmpty) '${p['image_principale_url']}',
          if (extra is List) for (final u in extra) '$u',
        ];
        final video = (p['video'] ?? '').toString();
        return [
          if (images.isNotEmpty)
            SizedBox(
              height: 320,
              child: PageView(children: [
                for (var i = 0; i < images.length; i++)
                  Stack(fit: StackFit.expand, children: [
                    ClipRRect(borderRadius: BorderRadius.circular(16), child: ProductImage(url: images[i], fit: BoxFit.contain)),
                    Positioned(right: 10, bottom: 10, child: Chip(label: Text('${i + 1}/${images.length}'))),
                  ]),
              ]),
            ),
          const SizedBox(height: 12),
          card([
            Text('${p['nom']}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: p2gText)),
            const SizedBox(height: 8),
            Text(fcfa(asNum(p['prix'])), style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: p2gRed)),
            if ('${p['expedition'] ?? ''}'.isNotEmpty) kv('Expédition', '${p['expedition']}'),
          ]),
          if ('${p['contenu_pack'] ?? ''}'.isNotEmpty)
            card([const Text('Contenu du pack', style: TextStyle(fontWeight: FontWeight.w800)), const SizedBox(height: 6), Text('${p['contenu_pack']}')]),
          if ('${p['description'] ?? ''}'.isNotEmpty)
            card([const Text('Description', style: TextStyle(fontWeight: FontWeight.w800)), const SizedBox(height: 6), Text('${p['description']}')]),
          if (video.isNotEmpty) OutlinedButton.icon(onPressed: () => _open(video), icon: const Icon(Icons.play_circle), label: const Text('Voir la vidéo')),
          OutlinedButton.icon(
            onPressed: () => _open('https://wa.me/?text=${Uri.encodeComponent('${p['nom']}\nhttps://prix2gros.fr/lien.php?type=pack&id=$id')}'),
            icon: const Icon(Icons.share),
            label: const Text('Partager'),
          ),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(child: OutlinedButton.icon(onPressed: () => _add(context), icon: const Icon(Icons.add_shopping_cart), label: const Text('Panier'))),
            const SizedBox(width: 10),
            Expanded(child: FilledButton(style: _red(), onPressed: () => _order(context, p), child: const Text('Commander'))),
          ]),
        ];
      },
    );
  }
}

class PackCartScreen extends StatelessWidget {
  const PackCartScreen({super.key});

  Future<void> _change(BuildContext context, Future<void> Function() reload, Map<String, Object?> body) async {
    try {
      await Api.instance.post('packs_cart.php', body);
    } catch (e) {
      if (context.mounted) _snack(context, _msg(e));
    }
    await reload();
  }

  @override
  Widget build(BuildContext context) {
    return LoadPage<List<Map>>(
      title: 'Panier packs',
      load: () async => _maps((await Api.instance.get('packs_cart.php'))['items']),
      build: (context, items, reload) {
        final total = items.fold<double>(0, (s, i) => s + asNum(i['prix']) * asNum(i['quantite']));
        return [
          if (items.isEmpty) emptyState(Icons.shopping_cart_outlined, 'Votre panier est vide', 'Ajoutez un pack depuis la page Packs.'),
          for (final i in items)
            card([
              Row(children: [
                SizedBox(width: 64, height: 64, child: ProductImage(url: i['image_url']?.toString())),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('${i['nom']}', maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700)),
                    Text(fcfa(asNum(i['prix'])), style: const TextStyle(color: p2gRed, fontWeight: FontWeight.w800)),
                  ]),
                ),
              ]),
              Row(children: [
                IconButton(
                  onPressed: asNum(i['quantite']) <= 1 ? null : () => _change(context, reload, {'action': 'update_qty', 'pack_id': i['pack_id'], 'quantite': asNum(i['quantite']).toInt() - 1}),
                  icon: const Icon(Icons.remove_circle_outline),
                ),
                Text('${asNum(i['quantite']).toInt()}', style: const TextStyle(fontWeight: FontWeight.w800)),
                IconButton(
                  onPressed: () => _change(context, reload, {'action': 'update_qty', 'pack_id': i['pack_id'], 'quantite': asNum(i['quantite']).toInt() + 1}),
                  icon: const Icon(Icons.add_circle_outline),
                ),
                const Spacer(),
                IconButton(onPressed: () => _change(context, reload, {'action': 'remove', 'pack_id': i['pack_id']}), icon: const Icon(Icons.delete_outline, color: p2gRed)),
              ]),
            ]),
          if (items.isNotEmpty) ...[
            card([kv('Total', fcfa(total), color: p2gRed)]),
            FilledButton(
              style: _red(),
              onPressed: () async {
                await Navigator.of(context).push(MaterialPageRoute(builder: (_) => PackCheckoutScreen(total: total)));
                await reload();
              },
              child: const Text('Commander'),
            ),
          ],
        ];
      },
    );
  }
}

/// Coordonnées puis création de la commande. Sans [items], la commande reprend le panier.
class PackCheckoutScreen extends StatefulWidget {
  const PackCheckoutScreen({super.key, required this.total, this.items});
  final double total;
  final List<Map<String, Object?>>? items;

  @override
  State<PackCheckoutScreen> createState() => _PackCheckoutScreenState();
}

class _PackCheckoutScreenState extends State<PackCheckoutScreen> {
  final _nom = TextEditingController(text: Session.instance.name);
  final _tel = TextEditingController(text: '${Session.instance.user?['telephone'] ?? ''}');
  final _adresse = TextEditingController();
  bool _sending = false;

  @override
  void dispose() {
    _nom.dispose();
    _tel.dispose();
    _adresse.dispose();
    super.dispose();
  }

  Future<void> _confirm() async {
    if (_nom.text.trim().isEmpty || _tel.text.trim().isEmpty || _adresse.text.trim().isEmpty) {
      _snack(context, 'Nom, téléphone et adresse requis.');
      return;
    }
    setState(() => _sending = true);
    try {
      final r = await Api.instance.post('packs_order.php', {
        'nom_client': _nom.text.trim(),
        'telephone': _tel.text.trim(),
        'adresse': _adresse.text.trim(),
        if (widget.items == null) 'from_panier': true else 'items': widget.items,
      });
      if (!mounted) return;
      Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => PackOrderScreen(id: asNum(r['commande_id']).toInt())));
    } catch (e) {
      if (!mounted) return;
      setState(() => _sending = false);
      _snack(context, _msg(e));
    }
  }

  Widget _field(TextEditingController c, String label, [TextInputType? type]) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: TextField(controller: c, keyboardType: type, decoration: InputDecoration(labelText: label, filled: true, fillColor: Colors.white, border: const OutlineInputBorder())),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: p2gBg,
      appBar: redBar('Commande pack', back: true),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        _field(_nom, 'Nom complet'),
        _field(_tel, 'Téléphone', TextInputType.phone),
        _field(_adresse, 'Adresse de livraison'),
        card([kv('Total', fcfa(widget.total), color: p2gRed)]),
        FilledButton(style: _red(), onPressed: _sending ? null : _confirm, child: Text(_sending ? 'Envoi…' : 'Valider la commande')),
      ]),
    );
  }
}

class PackPayButton extends StatefulWidget {
  const PackPayButton({super.key, required this.id, required this.total});
  final int id;
  final double total;

  @override
  State<PackPayButton> createState() => _PackPayButtonState();
}

class _PackPayButtonState extends State<PackPayButton> {
  bool _busy = false;

  Future<void> _pay() async {
    setState(() => _busy = true);
    try {
      final wave = await Api.instance.post('wave-checkout.php', {'commande_id': widget.id, 'context': 'packs'});
      final checkout = wave['checkout_id']?.toString();
      if (checkout == null) throw Exception((wave['error'] ?? 'Impossible de créer la session Wave').toString());
      if (!mounted) return;
      Navigator.of(context).pushReplacement(MaterialPageRoute(
        builder: (_) => WaveWaitingScreen(
          commandeId: widget.id,
          checkoutId: checkout,
          launchUrl: wave['wave_launch_url']?.toString(),
          reference: 'PACK-${widget.id.toString().padLeft(6, '0')}',
          total: widget.total,
          isPack: true,
        ),
      ));
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      _snack(context, _msg(e));
    }
  }

  @override
  Widget build(BuildContext context) => FilledButton(
        style: FilledButton.styleFrom(backgroundColor: const Color(0xFF1B9EFF), padding: const EdgeInsets.symmetric(vertical: 14)),
        onPressed: _busy ? null : _pay,
        child: Text(_busy ? 'Patientez…' : 'Payer avec Wave'),
      );
}
