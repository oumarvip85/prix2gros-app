import 'package:material_ui/material_ui.dart';

import '../api.dart';
import '../state.dart';
import '../ui.dart';
import 'messages.dart';
import 'auth.dart';

const _badgeColors = [Color(0xFFF42906), Color(0xFFE67E22), Color(0xFF2ECC71), Color(0xFF3498DB), Color(0xFF9B59B6), Color(0xFF1ABC9C), Color(0xFFE74C3C)];
const _green = Color(0xFF00B894);
const _border = Color(0xFFE9ECEF);

/// Sépare la description libre des caractéristiques écrites après « CARACTÉRISTIQUES » (anciens produits).
({String intro, List<String> features}) splitDescription(String raw) {
  final text = raw.trim();
  if (text.isEmpty) return (intro: '', features: <String>[]);
  final m = RegExp(r'(?:✅\s*)?CARACT[ÉE]RISTIQUES?\s*[:\-]?\s*', caseSensitive: false).firstMatch(text);
  if (m == null) return (intro: text, features: <String>[]);
  final intro = text.substring(0, m.start).trim();
  final after = text.substring(m.end).trim();
  final feats = after
      .split(RegExp(r'\r?\n'))
      .map((l) => l.replaceFirst(RegExp(r'^[•\-✓✅]+\s*'), '').trim())
      .where((l) => l.isNotEmpty)
      .toList();
  return (intro: intro, features: feats);
}

class ProductScreen extends StatefulWidget {
  const ProductScreen({super.key, required this.id, this.title});
  final int id;
  final String? title;

  @override
  State<ProductScreen> createState() => _ProductScreenState();
}

class _ProductScreenState extends State<ProductScreen> {
  ProductDetail? _d;
  ReviewsResult? _reviews;
  bool _loading = true;
  String? _error;
  int _img = 0;
  String? _shipping; // 'avion' | 'bateau'
  final Map<int, int> _varQtys = {};
  int _simpleQty = 1;
  bool _descExpanded = false;
  bool _featExpanded = false;
  final _pageCtl = PageController();

  @override
  void initState() {
    super.initState();
    _loadFavorite();
    Session.instance.addListener(_rebuild);
    _load();
  }

  void _rebuild() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    Session.instance.removeListener(_rebuild);
    _pageCtl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final d = await Api.instance.product(widget.id);
      _d = d;
      if (d.images.isNotEmpty) lastViewed.value = (image: d.images.first, prix: d.base.prixAffiche);
      _simpleQty = d.base.commandeMinimum;
      final isVarT = d.typeProduit == 'variation_avec_transport';
      final hasAvion = d.expAvion > 0 || (isVarT && d.variations.any((v) => v.expAvion > 0));
      final hasBateau = d.expBateau > 0 || (isVarT && d.variations.any((v) => v.expBateau > 0));
      if (hasAvion && !hasBateau) {
        _shipping = 'avion';
      } else if (hasBateau && !hasAvion) {
        _shipping = 'bateau';
      } else {
        _shipping = null;
      }
    } catch (e) {
      _error = e.toString().replaceFirst('Exception: ', '');
    }
    if (mounted) setState(() => _loading = false);
    Api.instance.reviews(widget.id).then((r) {
      if (mounted) setState(() => _reviews = r);
    }).catchError((_) {});
  }

  // ── Calculs (mêmes règles que l'ancienne application) ──
  bool get _hasVar => (_d?.variations ?? const []).isNotEmpty;
  bool get _isVarT => _d?.typeProduit == 'variation_avec_transport';
  bool get _varHasAvion => _isVarT && _d!.variations.any((v) => v.expAvion > 0);
  bool get _varHasBateau => _isVarT && _d!.variations.any((v) => v.expBateau > 0);
  bool get _hasAvion => _d!.expAvion > 0 || _varHasAvion;
  bool get _hasBateau => _d!.expBateau > 0 || _varHasBateau;
  bool get _hasNoShipping => !_hasAvion && !_hasBateau;

  int get _totalQty => _hasVar ? _varQtys.values.fold(0, (a, b) => a + b) : _simpleQty;

  double get _subtotal {
    final d = _d!;
    if (_hasVar) return d.variations.fold(0.0, (s, v) => s + v.prix * (_varQtys[v.id] ?? 0));
    return d.base.prixAffiche * _simpleQty;
  }

  double _varShip(Variation v, String method) {
    final own = method == 'avion' ? v.expAvion : v.expBateau;
    if (own > 0) return own;
    return method == 'avion' ? _d!.expAvion : _d!.expBateau;
  }

  double get _shipPerUnit {
    if (_shipping == null) return 0;
    return _shipping == 'avion' ? _d!.expAvion : _d!.expBateau;
  }

  double get _shippingTotal {
    if (_shipping == null) return 0;
    if (_isVarT) {
      return _d!.variations.fold(0.0, (s, v) {
        final q = _varQtys[v.id] ?? 0;
        return q == 0 ? s : s + _varShip(v, _shipping!) * q;
      });
    }
    return _shipPerUnit * _totalQty;
  }

  bool get _missingVarShipping {
    if (!_isVarT || _shipping == null) return false;
    return _d!.variations.any((v) => (_varQtys[v.id] ?? 0) > 0 && _varShip(v, _shipping!) <= 0);
  }

  double? get _varShipDisplay {
    if (!_isVarT || _shipping == null) return null;
    final sel = _d!.variations.where((v) => (_varQtys[v.id] ?? 0) > 0).toList();
    if (sel.isEmpty) return null;
    final prices = sel.map((v) => _varShip(v, _shipping!)).toSet();
    return prices.length == 1 ? prices.first : null;
  }

  double get _grandTotal => _subtotal + _shippingTotal;

  bool get _canAdd {
    final d = _d!;
    return !(_totalQty == 0 || (!_hasVar && d.base.stock == 0) || _missingVarShipping || _hasNoShipping);
  }

  void _setVarQty(int id, int q, int max) => setState(() => _varQtys[id] = q.clamp(0, max));

  bool _favorite = false;

  Future<void> _shareToChat() async {
    if (!Session.instance.isLoggedIn) return _needLogin('Connectez-vous pour envoyer ce produit dans la messagerie.');
    try {
      await Api.instance.post('messages.php', {'action': 'share_product', 'product_id': widget.id});
      if (mounted) Navigator.of(context).push(MaterialPageRoute(builder: (_) => const MessagesScreen(back: true)));
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Envoi impossible. Réessayez.')));
    }
  }

  Future<void> _loadFavorite() async {
    if (!Session.instance.isLoggedIn) return;
    // Alimente l'historique du compte (ignoré en cas d'échec).
    Api.instance.post('account.php?action=view', {'produit_id': widget.id}).catchError((_) => <String, dynamic>{});
    try {
      final r = await Api.instance.get('favorites.php');
      final found = (r['data'] as List).any((e) => e is Map && '${e['id']}' == '${widget.id}');
      if (mounted) setState(() => _favorite = found);
    } catch (_) {}
  }

  Future<void> _toggleFavorite() async {
    if (!Session.instance.isLoggedIn) return _needLogin('Connectez-vous pour ajouter des favoris.');
    try {
      final r = await Api.instance.post('favorites.php', {'produit_id': widget.id});
      if (mounted) setState(() => _favorite = r['is_favorite'] == true);
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Favori non enregistré. Réessayez.')));
    }
  }

  void _needLogin(String msg) {
    if (Session.instance.isLoggedIn) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Bientôt disponible dans la nouvelle version.')));
      return;
    }
    showDialog<void>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Connexion requise'),
        content: Text(msg),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('Annuler')),
          TextButton(
            onPressed: () {
              Navigator.pop(c);
              Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AuthScreen()));
            },
            child: const Text('Se connecter', style: TextStyle(color: p2gRed)),
          ),
        ],
      ),
    );
  }

  void _msg(String title, String msg) {
    showDialog<void>(
      context: context,
      builder: (c) => AlertDialog(title: Text(title), content: Text(msg), actions: [TextButton(onPressed: () => Navigator.pop(c), child: const Text('OK'))]),
    );
  }

  Future<void> _addToCart() async {
    if (!Session.instance.isLoggedIn) {
      return _needLogin('Vous devez être connecté pour ajouter des produits au panier.');
    }
    final d = _d!;
    final p = d.base;
    if (_totalQty == 0) return _msg('Aucune sélection', 'Veuillez sélectionner une quantité pour au moins une variation.');
    if (_totalQty < p.commandeMinimum) {
      return _msg('Commande minimum', 'La commande minimum est de ${p.commandeMinimum} unité(s). Vous en avez sélectionné $_totalQty.');
    }
    if (_hasNoShipping) return _msg('Expédition indisponible', "Ce produit n'a pas d'option d'expédition disponible. Il ne peut pas être ajouté au panier.");
    if (_hasAvion && _hasBateau && _shipping == null) return _msg('Expédition requise', "Veuillez choisir une méthode d'expédition.");
    if (_missingVarShipping) return _msg('Transport indisponible', "Certaines variations sélectionnées n'ont pas de prix d'expédition pour cette méthode.");

    final lines = <String>[];
    if (!_hasVar) {
      await Cart.instance.add(
        id: p.id,
        nom: p.nom,
        prixProduit: p.prixAffiche,
        prixExpedition: _shipPerUnit,
        image: p.imageUrl,
        quantite: _simpleQty,
        commandeMinimum: p.commandeMinimum,
        unite: p.unite,
        shipping: _shipping,
        isPromo: p.isPromo,
      );
      lines.add('$_simpleQty × ${p.nom}');
    } else {
      for (final v in d.variations) {
        final q = _varQtys[v.id] ?? 0;
        if (q == 0) continue;
        await Cart.instance.add(
          id: p.id,
          nom: p.nom,
          prixProduit: v.prix,
          prixExpedition: _isVarT ? _varShip(v, _shipping!) : _shipPerUnit,
          image: v.image ?? p.imageUrl,
          quantite: q,
          commandeMinimum: p.commandeMinimum,
          unite: p.unite,
          shipping: _shipping,
          variations: v.attrs,
          variationId: v.id,
          isPromo: p.isPromo,
        );
        lines.add('$q × ${v.attrs.values.join(' / ')}');
      }
      setState(_varQtys.clear);
    }
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Ajouté au panier !'),
        content: Text('${lines.join('\n')}\nTotal : ${fcfa(_grandTotal)}'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('Continuer')),
          TextButton(
            onPressed: () {
              Navigator.pop(c);
              shellTab.value = 3;
              Navigator.of(context).popUntil((r) => r.isFirst);
            },
            child: const Text('Voir le panier', style: TextStyle(color: p2gRed)),
          ),
        ],
      ),
    );
  }

  void _openFullscreen(List<String> imgs, int index) {
    Navigator.of(context).push(MaterialPageRoute(
      fullscreenDialog: true,
      builder: (_) => Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(backgroundColor: Colors.black, foregroundColor: Colors.white),
        body: PageView.builder(
          controller: PageController(initialPage: index),
          itemCount: imgs.length,
          itemBuilder: (c, i) => InteractiveViewer(child: Center(child: ProductImage(url: imgs[i], fit: BoxFit.contain))),
        ),
      ),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final title = _d?.base.nom ?? widget.title ?? 'Produit';
    return Scaffold(
      backgroundColor: p2gBg,
      appBar: AppBar(
        backgroundColor: p2gRed,
        foregroundColor: Colors.white,
        title: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800, color: Colors.white)),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: p2gRed))
          : _error != null || _d == null
              ? Center(
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Text(_error ?? 'Produit non trouvé', style: const TextStyle(color: p2gTextLight)),
                    const SizedBox(height: 8),
                    FilledButton(style: FilledButton.styleFrom(backgroundColor: p2gRed), onPressed: _load, child: const Text('Réessayer')),
                  ]),
                )
              : _content(_d!),
      bottomNavigationBar: _loading || _d == null ? null : _bottomBar(),
    );
  }

  Widget _content(ProductDetail d) {
    final p = d.base;
    final w = MediaQuery.of(context).size.width;
    final imgs = d.images.isEmpty ? <String>[''] : d.images;
    final split = splitDescription(d.description);
    final feats = d.caracteristiques.isNotEmpty ? d.caracteristiques : split.features;
    final rv = _reviews;

    return ListView(
      padding: EdgeInsets.zero,
      children: [
        // ── Galerie ──
        SizedBox(
          height: w * 0.85,
          child: Stack(children: [
            PageView.builder(
              controller: _pageCtl,
              itemCount: imgs.length,
              onPageChanged: (i) => setState(() => _img = i),
              itemBuilder: (c, i) => GestureDetector(
                onTap: () => _openFullscreen(imgs, i),
                child: ColoredBox(color: Colors.white, child: SizedBox.expand(child: ProductImage(url: imgs[i], fit: BoxFit.contain))),
              ),
            ),
            if (p.isPromo && p.discount > 0)
              Positioned(
                top: 14,
                left: 14,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(color: p2gRed, borderRadius: BorderRadius.circular(16)),
                  child: Text('-${p.discount}%', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 13)),
                ),
              ),
            Positioned(
              top: 14,
              right: 14,
              child: Material(
                color: const Color(0x73000000),
                shape: const CircleBorder(),
                child: IconButton(
                  icon: Icon(_favorite ? Icons.favorite : Icons.favorite_border, color: Colors.white, size: 26),
                  onPressed: _toggleFavorite,
                ),
              ),
            ),
            if (imgs.length > 1)
              Positioned(
                bottom: 12,
                left: 0,
                right: 0,
                child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  for (var i = 0; i < imgs.length; i++)
                    Container(
                      width: i == _img ? 20 : 6,
                      height: 6,
                      margin: const EdgeInsets.symmetric(horizontal: 2.5),
                      decoration: BoxDecoration(borderRadius: BorderRadius.circular(3), color: i == _img ? p2gRed : const Color(0x80999999)),
                    ),
                ]),
              ),
          ]),
        ),
        if (imgs.length > 1)
          Container(
            color: Colors.white,
            height: 76,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              itemCount: imgs.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (c, i) => GestureDetector(
                onTap: () => _pageCtl.animateToPage(i, duration: const Duration(milliseconds: 250), curve: Curves.easeOut),
                child: Container(
                  width: 60,
                  height: 60,
                  decoration: BoxDecoration(borderRadius: BorderRadius.circular(8), border: Border.all(color: i == _img ? p2gRed : _border, width: 2)),
                  child: ClipRRect(borderRadius: BorderRadius.circular(6), child: ProductImage(url: imgs[i])),
                ),
              ),
            ),
          ),
        Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if ((d.categorie ?? '').isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text(d.categorie!.toUpperCase(), style: const TextStyle(fontSize: 11, color: p2gRed, fontWeight: FontWeight.w700)),
                ),
              Text(p.nom, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: p2gText, height: 1.33)),
              const SizedBox(height: 8),
              Wrap(spacing: 8, runSpacing: 4, children: [
                if (d.ventes > 0) _pill('⚡ ${d.ventes} vendus', p2gRed, const Color(0xFFFFF3F0)),
                if (d.vues > 0) _pill('👁 ${d.vues} vues', p2gTextLight, const Color(0xFFF0F0F0)),
              ]),
              if (d.description.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 8, bottom: 16),
                  child: Text(d.description, maxLines: 3, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13, color: p2gTextLight, height: 1.5)),
                ),
              _hasVar ? _variations(d) : _simple(p),
              if (_hasAvion || _hasBateau) _shippingSection(d),
              if (_hasNoShipping)
                _section(
                  null,
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(color: const Color(0xFFF5F5F5), borderRadius: BorderRadius.circular(10)),
                    child: const Row(children: [
                      Icon(Icons.error_outline, size: 18, color: p2gTextLight),
                      SizedBox(width: 8),
                      Expanded(child: Text('Expédition non disponible pour ce produit. Il ne peut pas être ajouté au panier.', style: TextStyle(fontSize: 13, color: p2gTextLight, height: 1.4))),
                    ]),
                  ),
                ),
              if (split.intro.isNotEmpty)
                _section(
                  'Description',
                  Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(split.intro, maxLines: _descExpanded ? null : 4, overflow: _descExpanded ? TextOverflow.visible : TextOverflow.ellipsis, style: const TextStyle(fontSize: 14, color: p2gTextLight, height: 1.57)),
                    if (split.intro.length > 160) _link(_descExpanded ? 'Voir moins' : 'Voir plus...', () => setState(() => _descExpanded = !_descExpanded)),
                  ]),
                ),
              if (feats.isNotEmpty)
                _section(
                  'Caractéristiques',
                  Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    for (final f in (_featExpanded ? feats : feats.take(4)))
                      Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          const Padding(padding: EdgeInsets.only(top: 2), child: Icon(Icons.check_circle, size: 14, color: p2gRed)),
                          const SizedBox(width: 6),
                          Expanded(child: Text(f, style: const TextStyle(fontSize: 13, color: p2gTextLight, height: 1.46))),
                        ]),
                      ),
                    if (feats.length > 4) _link(_featExpanded ? 'Voir moins' : 'Voir plus...', () => setState(() => _featExpanded = !_featExpanded)),
                  ]),
                ),
              _section(
                'Avis clients ${rv != null && rv.total > 0 ? '(${rv.total})' : ''}'.trim(),
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  if (rv != null && rv.total > 0)
                    Container(
                      margin: const EdgeInsets.only(bottom: 14),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(color: const Color(0xFFFFF8F0), borderRadius: BorderRadius.circular(10)),
                      child: Row(children: [
                        Text(rv.moyenne.toStringAsFixed(rv.moyenne == rv.moyenne.roundToDouble() ? 0 : 1), style: const TextStyle(fontSize: 36, fontWeight: FontWeight.w900, color: Color(0xFFF59E0B))),
                        const SizedBox(width: 12),
                        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          _stars(rv.moyenne.round(), 16),
                          const SizedBox(height: 2),
                          Text('${rv.total} avis', style: const TextStyle(fontSize: 12, color: p2gTextLight)),
                        ]),
                      ]),
                    ),
                  InkWell(
                    onTap: () => _needLogin('Connectez-vous pour laisser un avis.'),
                    child: const Padding(
                      padding: EdgeInsets.symmetric(vertical: 6),
                      child: Row(children: [
                        Icon(Icons.person_outline, size: 14, color: p2gRed),
                        SizedBox(width: 6),
                        Text('Connectez-vous pour laisser un avis', style: TextStyle(fontSize: 13, color: p2gRed, fontWeight: FontWeight.w600)),
                      ]),
                    ),
                  ),
                  if (rv != null && rv.items.isNotEmpty)
                    for (final a in rv.items)
                      Container(
                        margin: const EdgeInsets.only(top: 10),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(10)),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                            Text(a.nom, style: const TextStyle(fontWeight: FontWeight.w700, color: p2gText)),
                            _stars(a.note, 12),
                          ]),
                          const SizedBox(height: 4),
                          Text(a.commentaire, style: const TextStyle(fontSize: 13, color: p2gTextLight, height: 1.4)),
                          const SizedBox(height: 4),
                          Text(_fmtDate(a.date), style: const TextStyle(fontSize: 11, color: Color(0xFF999999))),
                        ]),
                      )
                  else if (rv != null)
                    const Padding(padding: EdgeInsets.only(top: 12), child: Text('Aucun avis pour ce produit pour le moment.', style: TextStyle(fontSize: 13, color: p2gTextLight))),
                ]),
              ),
              if (d.similaires.isNotEmpty)
                _section(
                  'Produits similaires',
                  SizedBox(
                    height: 250,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: d.similaires.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 12),
                      itemBuilder: (c, i) => SizedBox(
                        width: 160,
                        child: ProductCard(
                          p: d.similaires[i],
                          onTap: () => Navigator.of(c).push(MaterialPageRoute(builder: (_) => ProductScreen(id: d.similaires[i].id, title: d.similaires[i].nom))),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  String _fmtDate(String s) {
    final dt = DateTime.tryParse(s.replaceFirst(' ', 'T'));
    if (dt == null) return s;
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(dt.day)}/${two(dt.month)}/${dt.year}';
  }

  Widget _stars(int n, double size) => Row(mainAxisSize: MainAxisSize.min, children: [
        for (var i = 1; i <= 5; i++) Icon(i <= n ? Icons.star : Icons.star_border, size: size, color: const Color(0xFFF59E0B)),
      ]);

  Widget _pill(String t, Color fg, Color bg) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(10)),
        child: Text(t, style: TextStyle(fontSize: 12, color: fg)),
      );

  Widget _link(String t, VoidCallback onTap) => Padding(
        padding: const EdgeInsets.only(top: 6),
        child: GestureDetector(onTap: onTap, child: Text(t, style: const TextStyle(fontSize: 13, color: p2gRed, fontWeight: FontWeight.w700))),
      );

  Widget _section(String? title, Widget child) => Padding(
        padding: const EdgeInsets.only(bottom: 20),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (title != null) Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: p2gText))),
          child,
        ]),
      );

  // ── Produit sans variation : prix, stock, quantité ──
  Widget _simple(Product p) {
    final stockW = p.stock > 10
        ? Row(mainAxisSize: MainAxisSize.min, children: [const Icon(Icons.check_circle, size: 15, color: _green), Text(' En stock (${p.stock})', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: _green))])
        : p.stock > 0
            ? Row(mainAxisSize: MainAxisSize.min, children: [const Icon(Icons.warning, size: 15, color: Color(0xFFE17055)), Text(' Stock limité (${p.stock})', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Color(0xFFE17055)))])
            : const Row(mainAxisSize: MainAxisSize.min, children: [Icon(Icons.cancel, size: 15, color: Color(0xFFD63031)), Text(' Rupture de stock', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Color(0xFFD63031)))]);
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Wrap(crossAxisAlignment: WrapCrossAlignment.center, spacing: 10, runSpacing: 4, children: [
          Text(fcfa(p.prixAffiche), style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w900, color: p2gRed)),
          if (p.prixOriginal != null) ...[
            Text(fcfa(p.prixOriginal!), style: const TextStyle(fontSize: 16, color: p2gTextLight, decoration: TextDecoration.lineThrough)),
            if (p.discount > 0)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(color: const Color(0xFFFFF3F0), borderRadius: BorderRadius.circular(12)),
                child: Text('-${p.discount}%', style: const TextStyle(color: p2gRed, fontWeight: FontWeight.w700, fontSize: 12)),
              ),
          ],
        ]),
        const SizedBox(height: 8),
        stockW,
        if (p.stock > 0) ...[
          const SizedBox(height: 12),
          Row(children: [
            const Text('Quantité :', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: p2gText)),
            const SizedBox(width: 14),
            Container(
              decoration: BoxDecoration(border: Border.all(color: _border, width: 1.5), borderRadius: BorderRadius.circular(10)),
              child: Row(children: [
                _qtyBtn('−', () => setState(() => _simpleQty = (_simpleQty - 1).clamp(p.commandeMinimum, p.stock))),
                Container(constraints: const BoxConstraints(minWidth: 40), alignment: Alignment.center, child: Text('$_simpleQty', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700))),
                _qtyBtn('+', () => setState(() => _simpleQty = (_simpleQty + 1).clamp(1, p.stock))),
              ]),
            ),
            if ((p.unite ?? '').isNotEmpty) Padding(padding: const EdgeInsets.only(left: 14), child: Text(p.unite!, style: const TextStyle(fontSize: 12, color: p2gTextLight))),
          ]),
        ],
      ]),
    );
  }

  Widget _qtyBtn(String t, VoidCallback onTap) => InkWell(
        onTap: onTap,
        child: Padding(padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8), child: Text(t, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: p2gText))),
      );

  // ── Variations : cartes horizontales avec quantité ──
  Widget _variations(ProductDetail d) {
    final minOrder = d.base.commandeMinimum;
    return _section(
      'Choisir les options',
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (minOrder > 1) Padding(padding: const EdgeInsets.only(bottom: 10), child: Text('Commande minimum : $minOrder unité(s)', style: const TextStyle(fontSize: 12, color: p2gTextLight))),
        SizedBox(
          height: 330,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: d.variations.length,
            separatorBuilder: (_, __) => const SizedBox(width: 10),
            itemBuilder: (c, i) => _varCard(d, d.variations[i]),
          ),
        ),
      ]),
    );
  }

  Widget _varCard(ProductDetail d, Variation v) {
    final qty = _varQtys[v.id] ?? 0;
    final keys = v.attrs.keys.toList();
    final discount = v.prixOriginal != null ? (((v.prixOriginal! - v.prix) / v.prixOriginal!) * 100).round() : 0;
    final img = v.image ?? d.base.imageUrl;
    return Container(
      width: 150,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: qty > 0 ? p2gRed : _border, width: 2)),
      child: Stack(children: [
        Padding(
          padding: const EdgeInsets.all(10),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            GestureDetector(
              onTap: () => _openFullscreen([for (final x in d.variations) x.image ?? d.base.imageUrl ?? ''], d.variations.indexOf(v)),
              child: Stack(children: [
                ClipRRect(borderRadius: BorderRadius.circular(8), child: SizedBox(height: 110, width: double.infinity, child: ProductImage(url: img))),
                Positioned(
                  right: 8,
                  top: 8,
                  child: Container(width: 28, height: 28, decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0x8C000000)), child: const Icon(Icons.open_in_full, size: 16, color: Colors.white)),
                ),
              ]),
            ),
            const SizedBox(height: 8),
            Wrap(spacing: 4, runSpacing: 4, children: [
              for (var ki = 0; ki < keys.length; ki++)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(color: _badgeColors[ki % _badgeColors.length], borderRadius: BorderRadius.circular(10)),
                  child: Text(v.attrs[keys[ki]] ?? '', style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700)),
                ),
            ]),
            const SizedBox(height: 6),
            if (v.prixOriginal != null)
              Row(children: [
                Text(fcfa(v.prixOriginal!), style: const TextStyle(fontSize: 11, color: p2gTextLight, decoration: TextDecoration.lineThrough)),
                const SizedBox(width: 4),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                  decoration: BoxDecoration(color: p2gRed, borderRadius: BorderRadius.circular(8)),
                  child: Text('-$discount%', style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w700)),
                ),
              ]),
            Text(fcfa(v.prix), style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w900, color: p2gRed)),
            if (_isVarT && _shipping != null)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(
                  '${_shipping == 'avion' ? '✈️' : '🚢'} ${_varShip(v, _shipping!) > 0 ? '${fcfa(_varShip(v, _shipping!))} / u' : 'Transport N/A'}',
                  style: const TextStyle(fontSize: 11, color: p2gRed, fontWeight: FontWeight.w600),
                ),
              ),
            if (v.stock <= 5 && v.stock > 0) Text('⚠ ${v.stock} restants', style: const TextStyle(fontSize: 10, color: Color(0xFFE17055), fontWeight: FontWeight.w600)),
            if (v.stock == 0) const Text('Épuisé', style: TextStyle(fontSize: 10, color: Color(0xFFD63031), fontWeight: FontWeight.w700)),
            const Spacer(),
            Opacity(
              opacity: v.stock == 0 ? 0.4 : 1,
              child: Container(
                decoration: BoxDecoration(border: Border.all(color: _border, width: 1.5), borderRadius: BorderRadius.circular(8)),
                child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                  _qtyBtn('−', v.stock == 0 ? () {} : () => _setVarQty(v.id, qty - 1, v.stock)),
                  Text('$qty', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                  _qtyBtn('+', v.stock == 0 ? () {} : () => _setVarQty(v.id, qty + 1, v.stock)),
                ]),
              ),
            ),
          ]),
        ),
        if (qty > 0) const Positioned(bottom: 0, left: 0, right: 0, child: SizedBox(height: 3, child: ColoredBox(color: p2gRed))),
      ]),
    );
  }

  // ── Méthode d'expédition ──
  Widget _shippingSection(ProductDetail d) {
    Widget card(String key, String label, String delay, String price) {
      final active = _shipping == key;
      return Expanded(
        child: GestureDetector(
          onTap: () => setState(() => _shipping = key),
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: active ? const Color(0xFFFFF8F7) : Colors.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: active ? p2gRed : _border, width: 2)),
            child: Column(children: [
              Text(label, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: active ? p2gRed : p2gText)),
              const SizedBox(height: 4),
              Text(price, textAlign: TextAlign.center, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: active ? p2gRed : p2gTextLight)),
              const SizedBox(height: 2),
              Text(delay, textAlign: TextAlign.center, style: TextStyle(fontSize: 11, color: active ? const Color(0xFF636E72) : p2gTextLight)),
            ]),
          ),
        ),
      );
    }

    String priceFor(String key, double unit) {
      if (_isVarT) {
        if (_shipping == key && _varShipDisplay != null) return '${fcfa(_varShipDisplay!)} / u';
        if (_shipping == key && _totalQty > 0) return 'Variable / u';
        return 'Selon variation';
      }
      return '${fcfa(unit)} / unité(s)';
    }

    return _section(
      "Méthode d'expédition",
      Row(children: [
        if (_hasAvion) card('avion', '✈️ Avion', '10 à 20 jours environ', priceFor('avion', d.expAvion)),
        if (_hasAvion && _hasBateau) const SizedBox(width: 12),
        if (_hasBateau) card('bateau', '🚢 Bateau', '45 à 65 jours environ', priceFor('bateau', d.expBateau)),
      ]),
    );
  }

  // ── Barre du bas : totaux + boutons ──
  Widget _bottomBar() {
    final active = _totalQty > 0;
    Widget total(String label, double v, {bool bold = false}) => Expanded(
          child: Column(children: [
            Text(label, style: const TextStyle(fontSize: 10, color: p2gTextLight, fontWeight: FontWeight.w600)),
            const SizedBox(height: 2),
            Text(fcfa(v), style: TextStyle(fontSize: 13, color: v > 0 ? p2gRed : p2gTextLight, fontWeight: bold ? FontWeight.w900 : FontWeight.w700)),
          ]),
        );
    final canAdd = _canAdd;
    return Material(
      elevation: 8,
      color: Colors.white,
      child: SafeArea(
        top: false,
        child: Container(
          decoration: const BoxDecoration(border: Border(top: BorderSide(color: _border))),
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            if (!Session.instance.isLoggedIn)
              InkWell(
              onTap: () => _needLogin('Connectez-vous pour commander.'),
              child: Container(
                width: double.infinity,
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.symmetric(vertical: 6),
                decoration: BoxDecoration(color: const Color(0xFFFFF3F0), borderRadius: BorderRadius.circular(8)),
                child: const Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Icon(Icons.person_outline, size: 14, color: p2gRed),
                  SizedBox(width: 6),
                  Text('Connectez-vous pour commander', style: TextStyle(fontSize: 12, color: p2gRed, fontWeight: FontWeight.w600)),
                ]),
              ),
            ),
            Row(children: [
              total('Sous-total', _subtotal),
              Container(width: 1, height: 30, color: _border),
              total('Expédition', _shippingTotal),
              Container(width: 1, height: 30, color: _border),
              total('Total', _grandTotal, bold: true),
            ]),
            const SizedBox(height: 10),
            Row(children: [
              InkWell(
                onTap: _toggleFavorite,
                child: Container(width: 46, height: 46, decoration: BoxDecoration(color: const Color(0xFFFFF3F0), borderRadius: BorderRadius.circular(12)), child: Icon(_favorite ? Icons.favorite : Icons.favorite_border, color: _favorite ? p2gRed : p2gTextLight)),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: InkWell(
                  onTap: canAdd ? _addToCart : null,
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    decoration: BoxDecoration(color: canAdd ? p2gRed : const Color(0xFFCCCCCC), borderRadius: BorderRadius.circular(12)),
                    child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                      const Icon(Icons.shopping_cart_outlined, color: Colors.white, size: 20),
                      const SizedBox(width: 8),
                      Text(active ? 'Ajouter ($_totalQty)' : 'Ajouter au panier', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 16)),
                    ]),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              InkWell(
                onTap: _shareToChat,
                child: Container(
                  width: 50,
                  height: 50,
                  decoration: BoxDecoration(color: const Color(0xFFFFF3F0), borderRadius: BorderRadius.circular(12), border: Border.all(color: p2gRed, width: 1.5)),
                  child: const Icon(Icons.chat, color: p2gRed, size: 24),
                ),
              ),
            ]),
          ]),
        ),
      ),
    );
  }
}
