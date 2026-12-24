import 'package:material_ui/material_ui.dart';

import '../api.dart';
import '../ui.dart';
import 'list.dart';

typedef _Cat = ({String nom, int nb, String? image});

class CategoriesScreen extends StatefulWidget {
  const CategoriesScreen({super.key});

  @override
  State<CategoriesScreen> createState() => _CategoriesScreenState();
}

class _CategoriesScreenState extends State<CategoriesScreen> {
  late Future<List<_Cat>> _f = Api.instance.categoryCards();
  String _q = '';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: p2gBg,
      appBar: redBar('Catégories'),
      body: FutureBuilder<List<_Cat>>(
        future: _f,
        builder: (c, s) {
          if (s.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator(color: p2gRed));
          if (s.hasError) {
            return Center(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                const Text('Impossible de charger les catégories.'),
                const SizedBox(height: 8),
                FilledButton(style: FilledButton.styleFrom(backgroundColor: p2gRed), onPressed: () => setState(() => _f = Api.instance.categoryCards()), child: const Text('Réessayer')),
              ]),
            );
          }
          final cats = s.data!.where((e) => e.nom.toLowerCase().contains(_q)).toList();
          return Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
              child: TextField(
                onChanged: (v) => setState(() => _q = v.trim().toLowerCase()),
                decoration: InputDecoration(
                  hintText: 'Rechercher une catégorie',
                  prefixIcon: const Icon(Icons.search),
                  filled: true,
                  fillColor: Colors.white,
                  isDense: true,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: BorderSide.none),
                ),
              ),
            ),
            Expanded(
              child: GridView.builder(
                padding: const EdgeInsets.all(12),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 2, mainAxisSpacing: 12, crossAxisSpacing: 12, childAspectRatio: 0.85),
                itemCount: cats.length,
                itemBuilder: (c, i) => _CategoryCard(cats[i]),
              ),
            ),
          ]);
        },
      ),
    );
  }
}

class _CategoryCard extends StatelessWidget {
  const _CategoryCard(this.cat);
  final _Cat cat;

  /// Illustration de remplacement quand la catégorie n'a pas d'image.
  Widget _illustration() {
    final n = cat.nom.toLowerCase();
    bool has(List<String> w) => w.any(n.contains);
    final icon = has(['chauss', 'basket'])
        ? Icons.directions_run
        : has(['robe', 'vêtement', 'vetement', 'mode', 'habit', 'chemise', 'pantalon'])
            ? Icons.checkroom
            : has(['cuisine', 'ménag', 'menag', 'maison'])
                ? Icons.kitchen
                : has(['phone', 'téléphone', 'électro', 'electro', 'informatique'])
                    ? Icons.devices
                    : has(['beauté', 'beaute', 'cosm', 'cheveu', 'perruque'])
                        ? Icons.spa
                        : has(['bébé', 'bebe', 'enfant', 'jouet'])
                            ? Icons.toys
                            : has(['sac', 'bijou', 'montre', 'accessoire'])
                                ? Icons.shopping_bag
                                : has(['auto', 'moto'])
                                    ? Icons.directions_car
                                    : Icons.category;
    const palettes = [
      [Color(0xFFFFE3E3), Color(0xFFFFB8B8)],
      [Color(0xFFE3F2FF), Color(0xFFB8D8FF)],
      [Color(0xFFE7F8EC), Color(0xFFBCE8C9)],
      [Color(0xFFFFF1D9), Color(0xFFFFD894)],
      [Color(0xFFF0E7FF), Color(0xFFD3BEFF)],
    ];
    final colors = palettes[cat.nom.length % palettes.length];
    return DecoratedBox(
      decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: colors)),
      child: Center(child: Icon(icon, size: 56, color: Colors.white)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(14),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => ProductListScreen(categorie: cat.nom, title: cat.nom))),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Expanded(
            child: Stack(fit: StackFit.expand, children: [
              if (cat.image == null) _illustration() else Image.network(cat.image!, fit: BoxFit.cover, errorBuilder: (_, __, ___) => _illustration()),
              Positioned(
                top: 8,
                right: 8,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(color: p2gRed, borderRadius: BorderRadius.circular(10)),
                  child: Text('${cat.nb}', style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w800)),
                ),
              ),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.all(8),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(cat.nom, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, color: p2gText, fontSize: 13)),
              Text('${cat.nb} produits →', style: const TextStyle(fontSize: 11, color: p2gRed)),
            ]),
          ),
        ]),
      ),
    );
  }
}
