import 'package:material_ui/material_ui.dart';

import '../api.dart';
import '../ui.dart';

class ProductScreen extends StatefulWidget {
  const ProductScreen({super.key, required this.id});
  final int id;

  @override
  State<ProductScreen> createState() => _ProductScreenState();
}

class _ProductScreenState extends State<ProductScreen> {
  late Future<ProductDetail> _f = Api.instance.product(widget.id);
  int _img = 0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Produit')),
      body: FutureBuilder<ProductDetail>(
        future: _f,
        builder: (c, s) {
          if (s.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
          if (s.hasError) {
            return Center(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Text(s.error.toString().replaceFirst('Exception: ', '')),
                const SizedBox(height: 8),
                FilledButton(onPressed: () => setState(() => _f = Api.instance.product(widget.id)), child: const Text('Réessayer')),
              ]),
            );
          }
          return _content(s.data!);
        },
      ),
    );
  }

  Widget _content(ProductDetail d) {
    final p = d.base;
    final t = Theme.of(context).textTheme;
    final imgs = d.images.isEmpty ? <String?>[null] : d.images;
    return ListView(
      children: [
        AspectRatio(
          aspectRatio: 1,
          child: PageView(
            onPageChanged: (i) => setState(() => _img = i),
            children: [for (final u in imgs) ProductImage(url: u, fit: BoxFit.contain)],
          ),
        ),
        if (imgs.length > 1)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var i = 0; i < imgs.length; i++)
                  Container(
                    width: 7,
                    height: 7,
                    margin: const EdgeInsets.symmetric(horizontal: 2),
                    decoration: BoxDecoration(shape: BoxShape.circle, color: i == _img ? p2gOrange : Colors.grey.shade300),
                  ),
              ],
            ),
          ),
        Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(p.nom, style: t.titleMedium),
              const SizedBox(height: 8),
              Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Text(fcfa(p.prixAffiche), style: t.headlineSmall?.copyWith(color: p2gOrange, fontWeight: FontWeight.w800)),
                const SizedBox(width: 8),
                if (p.prixOriginal != null && p.prixOriginal! > p.prixAffiche)
                  Text(fcfa(p.prixOriginal!), style: t.bodyMedium?.copyWith(decoration: TextDecoration.lineThrough, color: Colors.grey)),
                if (p.discount > 0) ...[
                  const SizedBox(width: 8),
                  Text('-${p.discount}%', style: t.bodyMedium?.copyWith(color: p2gOrange, fontWeight: FontWeight.w700)),
                ],
              ]),
              const SizedBox(height: 4),
              Text(
                'Commande minimum : ${p.commandeMinimum} ${p.unite ?? ''}'.trim(),
                style: t.bodySmall,
              ),
              if (d.fraisAvion != null || d.fraisBateau != null) ...[
                const SizedBox(height: 12),
                Text('Expédition', style: t.titleSmall),
                if (d.fraisAvion != null) Text('Avion : ${fcfa(d.fraisAvion!)}'),
                if (d.fraisBateau != null) Text('Bateau : ${fcfa(d.fraisBateau!)}'),
              ],
              for (final o in d.options) ...[
                const SizedBox(height: 12),
                Text(o.nom, style: t.titleSmall),
                const SizedBox(height: 4),
                Wrap(spacing: 6, runSpacing: 6, children: [for (final v in o.valeurs) Chip(label: Text(v))]),
              ],
              if (d.description.isNotEmpty) ...[
                const SizedBox(height: 16),
                Text('Description', style: t.titleSmall),
                const SizedBox(height: 4),
                Text(d.description),
              ],
              if (d.similaires.isNotEmpty) ...[
                const SizedBox(height: 20),
                Text('Produits similaires', style: t.titleSmall),
                const SizedBox(height: 8),
                SizedBox(
                  height: 230,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: d.similaires.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 8),
                    itemBuilder: (c, i) => SizedBox(
                      width: 150,
                      child: ProductCard(
                        p: d.similaires[i],
                        onTap: () => Navigator.of(c).push(MaterialPageRoute(builder: (_) => ProductScreen(id: d.similaires[i].id))),
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
