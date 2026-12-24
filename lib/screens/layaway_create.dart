import 'package:material_ui/material_ui.dart';

import '../api.dart';
import '../state.dart';
import '../ui.dart';
import 'common.dart';
import 'layaway.dart';

double _ceil100(double v) => (v / 100).ceil() * 100.0;

/// Création d'un plan de paiement échelonné à partir du panier (mêmes règles que le site).
class LayawayCreateScreen extends StatefulWidget {
  const LayawayCreateScreen({super.key});

  @override
  State<LayawayCreateScreen> createState() => _LayawayCreateScreenState();
}

class _LayawayCreateScreenState extends State<LayawayCreateScreen> {
  int _months = 1;
  bool _accepted = false;
  bool _busy = false;

  void _msg(String m) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  Future<void> _create() async {
    setState(() => _busy = true);
    try {
      final r = await Api.instance.post('layaway.php?action=create', {
        'months': _months,
        'items': [
          for (final i in Cart.instance.items)
            {
              'produit_id': i.id,
              'variation_id': i.variationId,
              'quantite': i.quantite,
              'prix': i.prixProduit + i.prixExpedition,
              'shipping_method': i.shippingMethod,
            },
        ],
      });
      final id = asNum(r['plan_id']).toInt();
      if (r['success'] != true || id <= 0) throw Exception(r['error'] ?? 'Création impossible.');
      await Cart.instance.clear();
      if (!mounted) return;
      await Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => LayawayDetailScreen(planId: id)));
    } catch (e) {
      if (mounted) {
        _msg(e.toString().replaceFirst('Exception: ', ''));
        setState(() => _busy = false);
      }
    }
  }

  void _conditions() => showDialog<void>(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text('Conditions'),
          content: const SingleChildScrollView(
            child: Text(
              '• Un compte est obligatoire.\n'
              '• Montant minimum : 30 000 FCFA.\n'
              '• Un acompte de 15 % est demandé au départ.\n'
              '• La durée choisie doit être respectée : 3 jours de grâce, puis pénalité de 1 % par jour.\n'
              "• En cas d'annulation, les frais ne sont pas remboursés ; le remboursement est étalé sur la même durée, par Mobile Money.\n"
              '• Livraison uniquement après paiement complet.\n'
              '• Prix2Gros peut refuser ou annuler un plan.',
            ),
          ),
          actions: [TextButton(onPressed: () => Navigator.pop(c), child: const Text('OK'))],
        ),
      );

  @override
  Widget build(BuildContext context) {
    final items = Cart.instance.items;
    final base = _ceil100(items.fold<double>(0, (s, i) => s + (i.prixProduit + i.prixExpedition) * i.quantite));
    final fee = _months * 4;
    final total = _ceil100(base * (100 + fee) / 100);
    final deposit = _ceil100(total * 15 / 100);
    final ok = _accepted && !_busy && items.isNotEmpty && base >= 30000 && !Cart.instance.hasPromo;
    return Scaffold(
      backgroundColor: p2gBg,
      appBar: redBar('Paiement échelonné', back: true),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        card([
          const Text('Durée', style: TextStyle(fontWeight: FontWeight.w800, color: p2gText)),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (var m = 1; m <= 6; m++)
              ChoiceChip(label: Text('$m mois (+${m * 4} %)'), selected: _months == m, onSelected: (_) => setState(() => _months = m)),
          ]),
        ]),
        card([
          kv('Produits + expédition', fcfa(base)),
          kv('Frais ($fee %)', fcfa(total - base)),
          kv('Total', fcfa(total), color: p2gRed),
          kv('Par mois (environ)', fcfa((total / _months).ceilToDouble())),
          kv('Acompte à payer (15 %)', fcfa(deposit), color: p2gRed),
        ]),
        card([
          for (final i in items)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Text('${i.quantite} × ${i.nom}', maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13, color: p2gText)),
            ),
        ]),
        CheckboxListTile(
          value: _accepted,
          onChanged: (v) => setState(() => _accepted = v ?? false),
          controlAffinity: ListTileControlAffinity.leading,
          activeColor: p2gRed,
          title: const Text("J'accepte les conditions du paiement échelonné", style: TextStyle(fontSize: 13)),
        ),
        TextButton(onPressed: _conditions, child: const Text('Lire les conditions')),
      ]),
      bottomNavigationBar: Material(
        color: Colors.white,
        elevation: 8,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: FilledButton(
            style: FilledButton.styleFrom(backgroundColor: p2gRed, padding: const EdgeInsets.symmetric(vertical: 14)),
            onPressed: ok ? _create : null,
            child: Text(_busy ? 'Patientez…' : "Valider l'échelonnement"),
          ),
        ),
      ),
    );
  }
}
