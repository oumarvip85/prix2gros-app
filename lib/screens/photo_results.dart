import 'dart:convert';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../api.dart';
import '../ui.dart';
import 'product.dart';

/// Recherche par photo : la photo reste visible pendant l'analyse, puis les
/// résultats se trient (pertinence, ventes, prix) et se filtrent par catégorie.
class PhotoResultsScreen extends StatefulWidget {
  const PhotoResultsScreen({super.key, required this.photo});
  final Uint8List photo;

  @override
  State<PhotoResultsScreen> createState() => _PhotoResultsScreenState();
}

enum _Tri { pertinence, ventes, prixCroissant, prixDecroissant }

class _PhotoResultsScreenState extends State<PhotoResultsScreen> with SingleTickerProviderStateMixin {
  late final _pulse = AnimationController(vsync: this, duration: const Duration(milliseconds: 900))..repeat(reverse: true);
  List<Product>? _found;
  bool _error = false;
  _Tri _tri = _Tri.pertinence;
  String? _categorie;

  @override
  void initState() {
    super.initState();
    _search();
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  Future<void> _search() async {
    setState(() => _error = false);
    try {
      final b = widget.photo;
      final png = b.length > 3 && b[0] == 0x89 && b[1] == 0x50;
      final r = await Api.instance.imageSearch(base64Encode(b), png ? 'image/png' : 'image/jpeg');
      if (mounted) setState(() => _found = r);
    } catch (_) {
      if (mounted) setState(() => _error = true);
    }
  }

  List<Product> get _shown {
    final l = [..._found!.where((p) => _categorie == null || p.categorie == _categorie)];
    switch (_tri) {
      case _Tri.pertinence:
        break;
      case _Tri.ventes:
        l.sort((a, b) => b.ventes.compareTo(a.ventes));
      case _Tri.prixCroissant:
        l.sort((a, b) => a.prixAffiche.compareTo(b.prixAffiche));
      case _Tri.prixDecroissant:
        l.sort((a, b) => b.prixAffiche.compareTo(a.prixAffiche));
    }
    return l;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _found == null ? Colors.black : p2gBg,
      appBar: AppBar(backgroundColor: p2gRed, foregroundColor: Colors.white, title: const Text('Recherche par photo', style: TextStyle(fontWeight: FontWeight.w700, color: Colors.white))),
      body: _found == null ? _scan() : _results(),
    );
  }

  Widget _scan() {
    return Column(children: [
      Expanded(
        child: Center(
          child: Stack(children: [
            Image.memory(widget.photo),
            if (!_error)
              for (final a in const [Alignment(-0.6, -0.4), Alignment(0.5, -0.6), Alignment(0.7, 0.1), Alignment(-0.2, 0.3), Alignment(0.1, -0.1)])
                Positioned.fill(
                  child: Align(
                    alignment: a,
                    child: FadeTransition(opacity: _pulse, child: const Icon(Icons.circle, size: 12, color: Colors.white)),
                  ),
                ),
          ]),
        ),
      ),
      Padding(
        padding: const EdgeInsets.all(32),
        child: _error
            ? FilledButton(style: FilledButton.styleFrom(backgroundColor: p2gRed), onPressed: _search, child: const Text('Recherche impossible. Réessayer'))
            : const Text('Identification en cours…', style: TextStyle(color: Colors.white, fontSize: 16)),
      ),
    ]);
  }

  Widget _results() {
    final list = _shown;
    final cats = _found!.map((p) => p.categorie).whereType<String>().where((c) => c.isNotEmpty).toSet().toList();
    Widget tab(String label, bool active, VoidCallback onTap) => Expanded(
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Text(label, textAlign: TextAlign.center, style: TextStyle(fontWeight: active ? FontWeight.w800 : FontWeight.w500, color: active ? p2gRed : p2gText)),
            ),
          ),
        );
    return CustomScrollView(slivers: [
      SliverToBoxAdapter(
        child: ColoredBox(
          color: Colors.white,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Padding(
              padding: const EdgeInsets.all(12),
              child: Row(children: [
                ClipRRect(borderRadius: BorderRadius.circular(8), child: Image.memory(widget.photo, width: 56, height: 56, fit: BoxFit.cover)),
                const SizedBox(width: 12),
                Text('${list.length} produits similaires', style: const TextStyle(fontWeight: FontWeight.w700, color: p2gText)),
              ]),
            ),
            Row(children: [
              tab('Pertinence', _tri == _Tri.pertinence, () => setState(() => _tri = _Tri.pertinence)),
              tab('Ventes', _tri == _Tri.ventes, () => setState(() => _tri = _Tri.ventes)),
              tab(
                _tri == _Tri.prixDecroissant ? 'Prix ↓' : 'Prix ↑',
                _tri == _Tri.prixCroissant || _tri == _Tri.prixDecroissant,
                () => setState(() => _tri = _tri == _Tri.prixCroissant ? _Tri.prixDecroissant : _Tri.prixCroissant),
              ),
            ]),
            if (cats.length > 1)
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Row(children: [
                  for (final c in cats)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: FilterChip(label: Text(c), selected: _categorie == c, onSelected: (v) => setState(() => _categorie = v ? c : null)),
                    ),
                ]),
              ),
          ]),
        ),
      ),
      if (list.isEmpty)
        const SliverFillRemaining(child: Center(child: Text('Aucun produit trouvé.')))
      else
        SliverGrid(
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 2, mainAxisSpacing: 2, crossAxisSpacing: 2, childAspectRatio: 0.72),
          delegate: SliverChildBuilderDelegate(
            (c, i) => ProductCard(p: list[i], onTap: () => Navigator.of(c).push(MaterialPageRoute(builder: (_) => ProductScreen(id: list[i].id, title: list[i].nom)))),
            childCount: list.length,
          ),
        ),
    ]);
  }
}
