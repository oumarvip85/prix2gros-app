import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../api.dart';
import '../state.dart';
import '../ui.dart';
import 'auth.dart';
import 'checkout.dart';

const _border = Color(0xFFE9ECEF);
const _shipLabels = {'avion': '✈️ Avion', 'bateau': '🚢 Bateau'};

/// Panier, repris de l'ancienne application.
class CartScreen extends StatelessWidget {
  const CartScreen({super.key, this.onGoHome});
  final VoidCallback? onGoHome;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([Cart.instance, Session.instance]),
      builder: (context, _) => _body(context),
    );
  }

  Widget _body(BuildContext context) {
    final cart = Cart.instance;
    final scaffold = (Widget child) => Scaffold(backgroundColor: p2gBg, appBar: redBar('Panier'), body: child);

    if (!Session.instance.isLoggedIn) {
      return scaffold(Center(
        child: Padding(
          padding: const EdgeInsets.all(40),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.lock_outline, size: 64, color: _border),
            const SizedBox(height: 16),
            const Text('Connexion requise', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: p2gText)),
            const SizedBox(height: 6),
            const Text('Connectez-vous pour accéder à votre panier.', textAlign: TextAlign.center, style: TextStyle(fontSize: 14, color: p2gTextLight)),
            const SizedBox(height: 24),
            _redBtn('Se connecter', () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AuthScreen()))),
          ]),
        ),
      ));
    }

    if (cart.items.isEmpty) {
      return scaffold(Center(
        child: Padding(
          padding: const EdgeInsets.all(40),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.shopping_cart_outlined, size: 72, color: _border),
            const SizedBox(height: 16),
            const Text('Votre panier est vide', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: p2gText)),
            const SizedBox(height: 6),
            const Text('Ajoutez des produits pour commencer', style: TextStyle(fontSize: 14, color: p2gTextLight)),
            const SizedBox(height: 24),
            _redBtn('Voir les produits', onGoHome ?? () {}),
          ]),
        ),
      ));
    }

    final n = cart.count;
    return Scaffold(
      backgroundColor: p2gBg,
      appBar: redBar('Panier'),
      body: Column(children: [
        Expanded(
          child: ListView(padding: const EdgeInsets.only(bottom: 16), children: [
            if (cart.hasPromo)
              Container(
                margin: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: const Color(0xFFE83E8C), borderRadius: BorderRadius.circular(10)),
                child: const Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Icon(Icons.sell, size: 16, color: Colors.white),
                  SizedBox(width: 8),
                  Expanded(child: Text("🔥 Prix promo appliqués — Offre à durée limitée ! Le paiement échelonné n'est pas disponible avec des articles en promotion.", style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 12, height: 1.4))),
                ]),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
              child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                Text('$n article${n > 1 ? 's' : ''}', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: p2gText)),
                GestureDetector(
                  onTap: () => _confirmClear(context),
                  child: const Text('Tout vider', style: TextStyle(fontSize: 13, color: Color(0xFFD63031), fontWeight: FontWeight.w600)),
                ),
              ]),
            ),
            for (final it in cart.items) _item(context, it),
            Container(
              margin: const EdgeInsets.all(16),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('Récapitulatif', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: p2gText)),
                const SizedBox(height: 12),
                _sumRow('Total produits', fcfa(cart.subtotal)),
                _sumRow('Total expéditions', fcfa(cart.shipping)),
                const Divider(color: _border),
                Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                  const Text('Total global', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: p2gText)),
                  Text(fcfa(cart.total), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: p2gRed)),
                ]),
              ]),
            ),
          ]),
        ),
        _footer(context, cart),
      ]),
    );
  }

  Widget _redBtn(String t, VoidCallback onTap) => FilledButton(
        style: FilledButton.styleFrom(backgroundColor: p2gRed, padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 14), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
        onPressed: onTap,
        child: Text(t, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
      );

  Widget _sumRow(String l, String v) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Text(l, style: const TextStyle(fontSize: 14, color: p2gTextLight)),
          Text(v, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: p2gText)),
        ]),
      );

  void _confirmClear(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Vider le panier'),
        content: const Text('Voulez-vous supprimer tous les articles ?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('Annuler')),
          TextButton(
            onPressed: () {
              Navigator.pop(c);
              Cart.instance.clear();
            },
            child: const Text('Vider', style: TextStyle(color: Color(0xFFD63031))),
          ),
        ],
      ),
    );
  }

  Widget _item(BuildContext context, CartItem it) {
    final totalProduit = it.prixProduit * it.quantite;
    final totalExp = it.prixExpedition * it.quantite;
    final atMin = it.quantite <= it.commandeMinimum;
    Widget row(String l, String v) => Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Text(l, style: const TextStyle(fontSize: 11, color: p2gTextLight)),
          Text(v, style: const TextStyle(fontSize: 11, color: p2gText, fontWeight: FontWeight.w600)),
        ]);
    Widget qtyBtn(IconData i, bool disabled, VoidCallback onTap) => InkWell(
          onTap: disabled ? null : onTap,
          child: Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(color: disabled ? const Color(0xFFF5F5F5) : p2gBg, borderRadius: BorderRadius.circular(8), border: Border.all(color: disabled ? const Color(0xFFE0E0E0) : _border)),
            child: Icon(i, size: 16, color: disabled ? _border : p2gText),
          ),
        );
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12)),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        ClipRRect(borderRadius: BorderRadius.circular(8), child: SizedBox(width: 80, height: 80, child: ProductImage(url: it.image))),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(it.nom, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: p2gText, height: 1.38)),
              if (it.variations.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text(it.variations.entries.map((e) => '${e.key}: ${e.value}').join(' · '), style: const TextStyle(fontSize: 11, color: Color(0xFF636E72), fontWeight: FontWeight.w600, fontStyle: FontStyle.italic)),
                ),
              if (it.shippingMethod != null)
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text(_shipLabels[it.shippingMethod] ?? it.shippingMethod!, style: const TextStyle(fontSize: 11, color: p2gRed, fontWeight: FontWeight.w600)),
                ),
              const SizedBox(height: 6),
              row('Prix unitaire', fcfa(it.prixProduit)),
              if (it.prixExpedition > 0) row('Expédition / unité', fcfa(it.prixExpedition)),
              const SizedBox(height: 8),
              Row(children: [
                qtyBtn(Icons.remove, atMin, () => Cart.instance.setQty(it.cartKey, it.quantite - 1)),
                Padding(padding: const EdgeInsets.symmetric(horizontal: 10), child: Text('${it.quantite}', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: p2gText))),
                qtyBtn(Icons.add, false, () => Cart.instance.setQty(it.cartKey, it.quantite + 1)),
                if (it.commandeMinimum > 1) Padding(padding: const EdgeInsets.only(left: 4), child: Text('min. ${it.commandeMinimum}', style: const TextStyle(fontSize: 10, color: p2gTextLight, fontStyle: FontStyle.italic))),
              ]),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.only(top: 6),
                decoration: const BoxDecoration(border: Border(top: BorderSide(color: Color(0xFFF0F0F0)))),
                child: Column(children: [
                  row('Total produits', fcfa(totalProduit)),
                  if (totalExp > 0) row('Total expédition', fcfa(totalExp)),
                  const SizedBox(height: 4),
                  Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                    const Text('Total article', style: TextStyle(fontSize: 12, color: p2gText, fontWeight: FontWeight.w700)),
                    Text(fcfa(totalProduit + totalExp), style: const TextStyle(fontSize: 13, color: p2gRed, fontWeight: FontWeight.w800)),
                  ]),
                ]),
              ),
            ]),
          ),
        ),
        InkWell(
          onTap: () => Cart.instance.remove(it.cartKey),
          child: const Padding(padding: EdgeInsets.only(left: 6, top: 2), child: Icon(Icons.delete_outline, size: 18, color: Color(0xFFD63031))),
        ),
      ]),
    );
  }

  void _soon(BuildContext context, String what) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$what : bientôt disponible dans la nouvelle version.')));

  Future<void> _share(BuildContext context) async {
    try {
      final r = await Api.instance.post('cart_share.php', {'items': Cart.instance.items.map((e) => e.toJson()).toList()});
      final url = r['url']?.toString();
      if (url == null) throw Exception('Impossible de créer le lien de partage.');
      await Clipboard.setData(ClipboardData(text: '🛒 Voici mon panier Prix2Gros :\n$url'));
      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Lien du panier copié. Collez-le dans WhatsApp ou un message.')));
    } catch (e) {
      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))));
    }
  }

  Widget _footer(BuildContext context, Cart cart) {
    final canLayaway = !cart.hasPromo && cart.total >= 30000;
    return Material(
      color: Colors.white,
      child: SafeArea(
        top: false,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: const BoxDecoration(border: Border(top: BorderSide(color: _border))),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Total global', style: TextStyle(fontSize: 12, color: p2gTextLight)),
            Text(fcfa(cart.total), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: p2gRed)),
            const SizedBox(height: 10),
            Row(children: [
              Expanded(
                child: InkWell(
                  onTap: () {
                    if (cart.hasPromo) {
                      _info(context, 'Non disponible', "Le paiement échelonné n'est pas disponible pour les produits en promotion.");
                    } else if (cart.total < 30000) {
                      _info(context, 'Montant insuffisant', "Le paiement échelonné est disponible uniquement pour les commandes d'au moins 30 000 F.");
                    } else {
                      _soon(context, 'Paiement échelonné');
                    }
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    decoration: BoxDecoration(color: canLayaway ? Colors.white : const Color(0xFFF5F5F5), border: Border.all(color: canLayaway ? p2gRed : const Color(0xFFCCCCCC), width: 1.5), borderRadius: BorderRadius.circular(12)),
                    child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                      Icon(Icons.calendar_today_outlined, size: 16, color: canLayaway ? p2gRed : const Color(0xFFAAAAAA)),
                      const SizedBox(width: 6),
                      Text('Echelonner', style: TextStyle(color: canLayaway ? p2gRed : const Color(0xFFAAAAAA), fontWeight: FontWeight.w700, fontSize: 13)),
                    ]),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              InkWell(
                onTap: () => _share(context),
                child: Container(width: 44, height: 44, decoration: BoxDecoration(border: Border.all(color: p2gRed, width: 1.5), borderRadius: BorderRadius.circular(12)), child: const Icon(Icons.share_outlined, size: 18, color: p2gRed)),
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 2,
                child: InkWell(
                  onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const CheckoutScreen())),
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    decoration: BoxDecoration(color: p2gRed, borderRadius: BorderRadius.circular(12)),
                    child: const Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                      Icon(Icons.lock, size: 16, color: Colors.white),
                      SizedBox(width: 6),
                      Text('Commander', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 15)),
                    ]),
                  ),
                ),
              ),
            ]),
          ]),
        ),
      ),
    );
  }

  void _info(BuildContext context, String t, String m) {
    showDialog<void>(context: context, builder: (c) => AlertDialog(title: Text(t), content: Text(m), actions: [TextButton(onPressed: () => Navigator.pop(c), child: const Text('OK'))]));
  }
}
