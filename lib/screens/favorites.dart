import 'package:material_ui/material_ui.dart';

import '../api.dart';
import '../ui.dart';
import 'common.dart';
import 'product.dart';

class FavoritesScreen extends StatelessWidget {
  const FavoritesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return LoadPage<List<Map>>(
      title: 'Mes favoris',
      load: () async {
        final r = await Api.instance.get('favorites.php');
        return (r['data'] is List ? r['data'] as List : const []).whereType<Map>().toList();
      },
      build: (context, list, reload) => [
        if (list.isEmpty) emptyState(Icons.favorite_border, 'Aucun favori', "Appuyez sur le ♥ d'un produit pour l'ajouter à vos favoris."),
        for (final p in list)
          card(onTap: () async {
            await Navigator.of(context).push(MaterialPageRoute(builder: (_) => ProductScreen(id: asNum(p['id']).toInt(), title: '${p['nom']}')));
            await reload();
          }, [
            Row(children: [
              SizedBox(width: 72, height: 72, child: ClipRRect(borderRadius: BorderRadius.circular(10), child: ProductImage(url: p['image_url']?.toString()))),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${p['nom']}', maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: p2gText)),
                  const SizedBox(height: 4),
                  Text(fcfa(asNum(p['prix_affiche'] ?? p['prix'])), style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: p2gRed)),
                ]),
              ),
              IconButton(
                icon: const Icon(Icons.favorite, color: p2gRed),
                onPressed: () async {
                  try {
                    await Api.instance.post('favorites.php', {'produit_id': asNum(p['id']).toInt()});
                    await reload();
                  } catch (_) {
                    if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Impossible de retirer ce favori.')));
                  }
                },
              ),
            ]),
          ]),
      ],
    );
  }
}
