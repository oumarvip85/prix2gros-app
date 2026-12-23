import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import 'api.dart';

const Color p2gOrange = Color(0xFFFF6A00);

final NumberFormat _nf = NumberFormat.decimalPattern('fr_FR');
String fcfa(num v) => '${_nf.format(v.round())} FCFA';

class ProductCard extends StatelessWidget {
  const ProductCard({super.key, required this.p, required this.onTap});
  final Product p;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  ProductImage(url: p.imageUrl),
                  if (p.discount > 0)
                    Positioned(
                      top: 6,
                      left: 6,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(color: p2gOrange, borderRadius: BorderRadius.circular(6)),
                        child: Text('-${p.discount}%', style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700)),
                      ),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(p.nom, maxLines: 2, overflow: TextOverflow.ellipsis, style: t.bodySmall),
                  const SizedBox(height: 4),
                  Text(fcfa(p.prixAffiche), style: t.titleSmall?.copyWith(color: p2gOrange, fontWeight: FontWeight.w700)),
                  if (p.prixOriginal != null && p.prixOriginal! > p.prixAffiche)
                    Text(fcfa(p.prixOriginal!), style: t.bodySmall?.copyWith(decoration: TextDecoration.lineThrough, color: Colors.grey)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class ProductImage extends StatelessWidget {
  const ProductImage({super.key, this.url, this.fit = BoxFit.cover});
  final String? url;
  final BoxFit fit;

  @override
  Widget build(BuildContext context) {
    if (url == null || url!.isEmpty) {
      return const ColoredBox(color: Color(0xFFEEEEEE), child: Icon(Icons.image_not_supported_outlined, color: Colors.grey));
    }
    return Image.network(
      url!,
      fit: fit,
      loadingBuilder: (c, w, prog) => prog == null ? w : const ColoredBox(color: Color(0xFFF3F3F3)),
      errorBuilder: (c, e, s) => const ColoredBox(color: Color(0xFFEEEEEE), child: Icon(Icons.broken_image_outlined, color: Colors.grey)),
    );
  }
}
