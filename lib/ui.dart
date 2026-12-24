import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import 'api.dart';

/// Couleurs de l'ancienne application Prix2Gros.
const Color p2gRed = Color(0xFFF42906);
const Color p2gRedDark = Color(0xFFC8220A);
const Color p2gBg = Color(0xFFF8F9FA);
const Color p2gText = Color(0xFF2D3436);
const Color p2gTextLight = Color(0xFF636E72);

final NumberFormat _nf = NumberFormat.decimalPattern('fr_FR');
String fcfa(num v) => '${_nf.format(v.round())} FCFA'.replaceAll('\u202f', ' ').replaceAll('\u00a0', ' ');

class ProductCard extends StatelessWidget {
  const ProductCard({super.key, required this.p, required this.onTap, this.mini = false});
  final Product p;
  final VoidCallback onTap;
  final bool mini;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AspectRatio(
              aspectRatio: 1,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  ColoredBox(color: mini ? const Color(0xFFF8F8F8) : Colors.white, child: ProductImage(url: p.imageUrl, fit: mini ? BoxFit.contain : BoxFit.cover)),
                  if (p.discount >= 40 || (p.isPromo && p.discount > 0))
                    _badge('-${p.discount}%', p2gRed)
                  else if (p.stock <= 0)
                    _badge('Indisponible', const Color(0xFFB2BEC3))
                  else if (p.stock <= 5)
                    _badge('Limité', const Color(0xFFE17055)),
                ],
              ),
            ),
            Padding(
              padding: EdgeInsets.all(mini ? 5 : 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (!mini)
                    SizedBox(
                      height: 28,
                      child: Text(p.nom, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w600, color: p2gText, height: 1.3)),
                    ),
                  if (!mini) const SizedBox(height: 4),
                  Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 6,
                    children: [
                      Text(fcfa(p.prixAffiche), style: TextStyle(fontSize: mini ? 10.5 : 13, fontWeight: mini ? FontWeight.w700 : FontWeight.w800, color: p2gRed)),
                      if (!mini && p.prixOriginal != null && p.prixOriginal! > p.prixAffiche)
                        Text(fcfa(p.prixOriginal!), style: const TextStyle(fontSize: 11, color: p2gTextLight, decoration: TextDecoration.lineThrough)),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _badge(String t, Color c) => Positioned(
        top: 8,
        left: 8,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(12)),
          child: Text(t, style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w700)),
        ),
      );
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

void openProduct(BuildContext context, int id, Widget Function(int id) builder) {
  Navigator.of(context).push(MaterialPageRoute(builder: (_) => builder(id)));
}

/// Barre rouge de l'application (titre blanc, actions à droite).
AppBar redBar(String title, {List<Widget>? actions, bool back = false, bool logo = false}) => AppBar(
      backgroundColor: p2gRed,
      foregroundColor: Colors.white,
      automaticallyImplyLeading: back,
      titleSpacing: 16,
      title: Row(mainAxisSize: MainAxisSize.min, children: [
        if (logo) ...[Image.asset('assets/logo/mark_white.png', height: 22), const SizedBox(width: 10)],
        Flexible(child: Text(title, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 24, color: Colors.white))),
      ]),
      actions: actions,
    );
