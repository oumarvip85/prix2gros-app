import 'package:material_ui/material_ui.dart';

import '../api.dart';
import '../ui.dart';
import 'product.dart';

class _Cfg {
  const _Cfg(this.color, this.bg, this.icon, this.label);
  final Color color;
  final Color bg;
  final IconData icon;
  final String label;
}

_Cfg _cfg(String? statut, String? type) {
  if (type == 'layaway') return const _Cfg(Color(0xFF8E44AD), Color(0xFFF5EEF8), Icons.collections_outlined, 'Soldé');
  final k = (statut ?? '').toLowerCase().replaceAll(RegExp(r'\s+'), '_');
  switch (k) {
    case 'soldé':
      return const _Cfg(Color(0xFF8E44AD), Color(0xFFF5EEF8), Icons.collections_outlined, 'Soldé');
    case 'expédié':
    case 'expedie':
    case 'shipped':
      return const _Cfg(Color(0xFF2980B9), Color(0xFFEAF4FB), Icons.flight, 'Expédiée');
    case 'livré':
    case 'livre':
    case 'delivered':
      return const _Cfg(Color(0xFF16A085), Color(0xFFE8F8F5), Icons.shopping_bag_outlined, 'Livrée');
  }
  return const _Cfg(Color(0xFF27AE60), Color(0xFFEAFAF1), Icons.check_circle_outline, 'Payée');
}

String _date(dynamic s) {
  if (s == null || s.toString().isEmpty) return '—';
  final d = DateTime.tryParse(s.toString());
  if (d == null) return s.toString();
  const m = ['janv.', 'févr.', 'mars', 'avr.', 'mai', 'juin', 'juil.', 'août', 'sept.', 'oct.', 'nov.', 'déc.'];
  return '${d.day.toString().padLeft(2, '0')} ${m[d.month - 1]} ${d.year}';
}

double _num(dynamic v) => v is num ? v.toDouble() : double.tryParse('$v') ?? 0;

/// Texte d'arrivée estimée du colis (date réelle si renseignée, sinon estimation).
String? _arrival(Map o) {
  final real = o['date_arrivee_colis']?.toString() ?? '';
  if (real.isNotEmpty) return 'Arrivée du colis : ${_date(real)}';
  final exp = o['expedition']?.toString() ?? '';
  final start = DateTime.tryParse('${o['date']}');
  if (exp.isEmpty || start == null) return null;
  final days = exp.contains('avion') ? 25 : 70;
  final end = start.add(Duration(days: days));
  final left = end.difference(DateTime.now()).inDays;
  final when = left > 0 ? 'dans environ $left j' : 'imminente';
  return 'Arrivée estimée : ${_date(end.toIso8601String())} ($when)';
}

/// Liste « Mes commandes » (commandes payées).
class MyOrdersScreen extends StatefulWidget {
  const MyOrdersScreen({super.key});

  @override
  State<MyOrdersScreen> createState() => _MyOrdersScreenState();
}

class _MyOrdersScreenState extends State<MyOrdersScreen> {
  final List<Map> _orders = [];
  final _scroll = ScrollController();
  bool _loading = true;
  bool _more = false;
  String _error = '';
  int _page = 1;
  int _pages = 1;
  int _total = 0;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      if (_scroll.position.pixels > _scroll.position.maxScrollExtent - 300) _loadMore();
    });
    _fetch(1, reset: true).whenComplete(() {
      if (mounted) setState(() => _loading = false);
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _fetch(int p, {bool reset = false}) async {
    try {
      final r = await Api.instance.get('orders.php', {'mine': '1', 'page': '$p', 'limit': '10'});
      if (r['success'] == true) {
        final list = (r['data'] is List ? r['data'] as List : []).whereType<Map>().toList();
        if (reset) _orders.clear();
        _orders.addAll(list);
        _pages = (r['total_pages'] as num?)?.toInt() ?? 1;
        _total = (r['total'] as num?)?.toInt() ?? _orders.length;
        _page = p;
        _error = '';
      } else {
        _error = (r['error'] ?? 'Impossible de charger vos commandes.').toString();
      }
    } catch (_) {
      _error = 'Connexion impossible. Vérifiez votre connexion internet.';
    }
    if (mounted) setState(() {});
  }

  Future<void> _loadMore() async {
    if (_more || _page >= _pages || _loading) return;
    setState(() => _more = true);
    await _fetch(_page + 1);
    if (mounted) setState(() => _more = false);
  }

  Future<void> _reload() async {
    setState(() => _loading = true);
    await _fetch(1, reset: true);
    if (mounted) setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    Widget body;
    if (_loading) {
      body = const Center(child: CircularProgressIndicator(color: p2gRed));
    } else if (_error.isNotEmpty) {
      body = _center(Icons.wifi_off, 'Erreur de chargement', _error, retry: true);
    } else if (_orders.isEmpty) {
      body = _center(Icons.receipt_long_outlined, 'Aucune commande payée', 'Vos commandes confirmées et payées apparaîtront ici avec leur délai de livraison estimé.');
    } else {
      body = RefreshIndicator(
        color: p2gRed,
        onRefresh: () => _fetch(1, reset: true),
        child: ListView.builder(
          controller: _scroll,
          padding: const EdgeInsets.all(16),
          itemCount: _orders.length + 1 + (_more ? 1 : 0),
          itemBuilder: (c, i) {
            if (i == 0) return Padding(padding: const EdgeInsets.only(bottom: 12), child: Text('$_total commande${_total > 1 ? 's' : ''}', style: const TextStyle(fontSize: 12, color: p2gTextLight)));
            if (i > _orders.length) return const Padding(padding: EdgeInsets.all(16), child: Center(child: CircularProgressIndicator(strokeWidth: 2, color: p2gRed)));
            return _card(_orders[i - 1]);
          },
        ),
      );
    }
    return Scaffold(backgroundColor: p2gBg, appBar: redBar('Mes commandes'), body: body);
  }

  Widget _center(IconData ic, String t, String m, {bool retry = false}) => Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(ic, size: 64, color: const Color(0xFFDDDDDD)),
            const SizedBox(height: 14),
            Text(t, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: p2gText)),
            const SizedBox(height: 8),
            Text(m, textAlign: TextAlign.center, style: const TextStyle(color: p2gTextLight, height: 1.4)),
            if (retry) ...[const SizedBox(height: 18), FilledButton(style: FilledButton.styleFrom(backgroundColor: p2gRed), onPressed: _reload, child: const Text('Réessayer'))],
          ]),
        ),
      );

  Widget _card(Map o) {
    final cfg = _cfg(o['statut']?.toString(), o['type']?.toString());
    final items = o['items'] is List ? (o['items'] as List).whereType<Map>().toList() : <Map>[];
    final nb = (o['nb_articles'] as num?)?.toInt() ?? items.length;
    final arr = _arrival(o);
    return GestureDetector(
      onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => OrderDetailScreen(order: o))),
      child: Container(
        margin: const EdgeInsets.only(bottom: 14),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), boxShadow: const [BoxShadow(color: Color(0x12000000), blurRadius: 6, offset: Offset(0, 2))]),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Flexible(child: Text('Commande #${o['reference']}', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: p2gText))),
            _badge(cfg),
          ]),
          const SizedBox(height: 8),
          Text('${_date(o['date'])}  ·  $nb article${nb > 1 ? 's' : ''}', style: const TextStyle(fontSize: 12, color: p2gTextLight)),
          if (items.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(items.map((e) => e['nom'] ?? e['nom_produit'] ?? '').join(' · '), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11, color: p2gTextLight, fontStyle: FontStyle.italic)),
          ],
          if (arr != null) ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(color: const Color(0xFFEAF4FB), borderRadius: BorderRadius.circular(10)),
              child: Text(arr, style: const TextStyle(fontSize: 12, color: Color(0xFF2980B9))),
            ),
          ],
          const Divider(height: 22, color: Color(0xFFE9ECEF)),
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Text(fcfa(_num(o['total'])), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: p2gRed)),
            const Row(children: [Text('Voir détails', style: TextStyle(fontSize: 12, color: p2gRed, fontWeight: FontWeight.w600)), Icon(Icons.chevron_right, size: 16, color: p2gRed)]),
          ]),
        ]),
      ),
    );
  }
}

Widget _badge(_Cfg c) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(color: c.bg, borderRadius: BorderRadius.circular(20)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(c.icon, size: 12, color: c.color),
        const SizedBox(width: 4),
        Text(c.label, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: c.color)),
      ]),
    );

class OrderDetailScreen extends StatelessWidget {
  const OrderDetailScreen({super.key, required this.order});
  final Map order;

  Widget _row(String l, String v) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(width: 110, child: Text(l, style: const TextStyle(fontSize: 13, color: p2gTextLight))),
          Expanded(child: Text(v, textAlign: TextAlign.right, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: p2gText))),
        ]),
      );

  Widget _box(String title, List<Widget> ch) => Container(
        width: double.infinity,
        margin: const EdgeInsets.only(bottom: 14),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: p2gText)),
          const SizedBox(height: 8),
          ...ch,
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final o = order;
    final lay = o['type'] == 'layaway';
    final cfg = _cfg(o['statut']?.toString(), o['type']?.toString());
    final items = o['items'] is List ? (o['items'] as List).whereType<Map>().toList() : <Map>[];
    final nb = (o['nb_articles'] as num?)?.toInt() ?? items.length;
    final exp = o['expedition']?.toString() ?? '';
    final arr = _arrival(o);
    final dest = [o['ville'], o['pays']].where((e) => e != null && '$e'.isNotEmpty).join(', ');
    return Scaffold(
      backgroundColor: p2gBg,
      appBar: redBar('Commande #${o['reference']}'),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Container(
          padding: const EdgeInsets.all(16),
          margin: const EdgeInsets.only(bottom: 14),
          decoration: BoxDecoration(color: cfg.bg, borderRadius: BorderRadius.circular(14), border: Border.all(color: cfg.color.withValues(alpha: 0.27))),
          child: Row(children: [
            Icon(cfg.icon, size: 30, color: cfg.color),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(cfg.label, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: cfg.color)),
                Text('${lay ? 'Soldé le ' : ''}${_date(o['date'])}', style: const TextStyle(fontSize: 12, color: p2gTextLight)),
              ]),
            ),
          ]),
        ),
        if (arr != null)
          Container(
            width: double.infinity,
            margin: const EdgeInsets.only(bottom: 14),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: const Color(0xFFEAF4FB), borderRadius: BorderRadius.circular(14)),
            child: Text(arr, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Color(0xFF2980B9))),
          ),
        _box('Résumé', [
          _row('Référence', '#${o['reference']}'),
          _row(lay ? 'Date soldé' : 'Date commande', _date(o['date'])),
          _row('Paiement', lay ? 'Paiement échelonné' : ((o['methode_paiement'] ?? '').toString().toUpperCase().isEmpty ? '—' : o['methode_paiement'].toString().toUpperCase())),
          _row('Expédition', exp == 'avion' ? '✈️ Avion (≈25 jours)' : exp == 'bateau' ? '🚢 Bateau (≈70 jours)' : (exp.isEmpty ? '—' : exp)),
          if (!lay) _row('Destination', dest.isEmpty ? '—' : dest),
          _row('Articles', '$nb article${nb > 1 ? 's' : ''}'),
        ]),
        if (items.isNotEmpty)
          _box('Articles commandés', [
            for (final it in items) _item(context, it),
          ]),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14)),
          child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            const Text('Total payé', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
            Text(fcfa(_num(o['total'])), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: p2gRed)),
          ]),
        ),
      ]),
    );
  }

  Widget _item(BuildContext context, Map it) {
    final pid = (_num(it['produit_id'] ?? it['product_id'] ?? it['id_produit'])).toInt();
    final title = (it['nom'] ?? it['nom_produit'] ?? 'Produit').toString();
    final qte = _num(it['quantite']);
    final variant = [it['taille'], it['couleur']].where((e) => e != null && '$e'.isNotEmpty).join(' / ');
    final img = (it['image'] ?? '').toString();
    return InkWell(
      onTap: pid == 0 ? null : () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => ProductScreen(id: pid, title: title))),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(children: [
          SizedBox(
            width: 52,
            height: 52,
            child: img.isNotEmpty
                ? ClipRRect(borderRadius: BorderRadius.circular(8), child: ProductImage(url: img))
                : Container(decoration: BoxDecoration(color: p2gBg, borderRadius: BorderRadius.circular(8)), child: Center(child: Text('x${qte.toInt()}'))),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: p2gText)),
              if (variant.isNotEmpty) Text(variant, style: const TextStyle(fontSize: 11, color: p2gTextLight)),
              Text('Qté : ${qte.toInt()}', style: const TextStyle(fontSize: 11, color: p2gTextLight)),
            ]),
          ),
          Text(fcfa(_num(it['prix'] ?? it['prix_unitaire']) * qte), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: p2gText)),
          if (pid != 0) const Icon(Icons.chevron_right, size: 18, color: p2gTextLight),
        ]),
      ),
    );
  }
}
