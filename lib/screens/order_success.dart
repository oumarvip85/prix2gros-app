import 'package:material_ui/material_ui.dart';

import '../api.dart';
import '../state.dart';
import '../ui.dart';

/// Confirmation de commande après paiement Wave.
class OrderSuccessScreen extends StatefulWidget {
  const OrderSuccessScreen({super.key, required this.commandeId, required this.reference, required this.total});
  final int commandeId;
  final String reference;
  final double total;

  @override
  State<OrderSuccessScreen> createState() => _OrderSuccessScreenState();
}

class _OrderSuccessScreenState extends State<OrderSuccessScreen> {
  Map<String, dynamic>? _cmd;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    Api.instance.get('orders.php', {'id': '${widget.commandeId}'}).then((r) {
      final d = r['data'] ?? r['commande'];
      if (d is Map && mounted) _cmd = d.cast<String, dynamic>();
    }).catchError((_) {}).whenComplete(() {
      if (mounted) setState(() => _loading = false);
    });
  }

  String _s(List<String> keys) {
    for (final k in keys) {
      final v = _cmd?[k];
      if (v != null && v.toString().isNotEmpty) return v.toString();
    }
    return '';
  }

  @override
  Widget build(BuildContext context) {
    final ref = widget.reference.isNotEmpty ? widget.reference : widget.commandeId.toString().padLeft(6, '0');
    final total = double.tryParse(_s(['total', 'montant_total'])) ?? widget.total;
    final items = _cmd?['items'] is List ? (_cmd!['items'] as List).whereType<Map>().toList() : <Map>[];
    final exp = _s(['mode_expedition', 'expedition']);
    final adr = [_s(['adresse_livraison', 'adresse']), _s(['ville'])].where((e) => e.isNotEmpty).join(', ');
    Widget cell(String l, String v, {Color? c, double? size, FontWeight? w}) => SizedBox(
          width: 140,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(l, style: const TextStyle(fontSize: 11, color: p2gTextLight)),
            Text(v, style: TextStyle(fontSize: size ?? 13, color: c ?? p2gText, fontWeight: w ?? FontWeight.w600)),
          ]),
        );
    return PopScope(
      canPop: false,
      child: Scaffold(
        backgroundColor: p2gBg,
        body: SafeArea(
          child: ListView(padding: const EdgeInsets.all(24), children: [
            const SizedBox(height: 20),
            Center(child: Container(width: 90, height: 90, decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0xFF00B894)), child: const Icon(Icons.check, size: 48, color: Colors.white))),
            const SizedBox(height: 16),
            const Center(child: Text('Commande confirmée !', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900, color: p2gText))),
            const SizedBox(height: 8),
            const Text('Merci pour votre commande. Nous la traitons dans les plus brefs délais.', textAlign: TextAlign.center, style: TextStyle(color: p2gTextLight, height: 1.4)),
            const SizedBox(height: 20),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12)),
              child: Column(children: [
                const Text('Référence commande', style: TextStyle(fontSize: 12, color: p2gTextLight)),
                Text('#$ref', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: p2gRed)),
                const SizedBox(height: 6),
                const Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Icon(Icons.account_balance_wallet_outlined, size: 16, color: Color(0xFF00B894)),
                  SizedBox(width: 6),
                  Text('Paiement via Wave', style: TextStyle(color: Color(0xFF00B894), fontWeight: FontWeight.w700)),
                ]),
              ]),
            ),
            const SizedBox(height: 14),
            if (_loading)
              const Padding(padding: EdgeInsets.all(20), child: Center(child: CircularProgressIndicator(color: p2gRed)))
            else if (_cmd != null)
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12)),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('Détails de la commande', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: p2gText)),
                  const SizedBox(height: 12),
                  Wrap(spacing: 16, runSpacing: 12, children: [
                    if (_s(['nom_client', 'nom']).isNotEmpty) cell('Client', _s(['nom_client', 'nom'])),
                    if (_s(['telephone_client', 'telephone']).isNotEmpty) cell('Téléphone', _s(['telephone_client', 'telephone'])),
                    if (adr.isNotEmpty) cell('Adresse', adr),
                    if (exp.isNotEmpty) cell('Expédition', exp == 'avion' ? '✈️ Par avion' : '🚢 Par bateau'),
                    cell('Statut', '⏳ En attente', c: p2gRed),
                    cell('Total', fcfa(total), c: p2gRed, size: 16, w: FontWeight.w900),
                  ]),
                  if (items.isNotEmpty) ...[
                    const Divider(height: 24),
                    const Text('Articles commandés', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: p2gText)),
                    const SizedBox(height: 8),
                    for (final it in items)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Row(children: [
                          Expanded(child: Text('${it['nom_produit'] ?? it['nom'] ?? '—'} × ${it['quantite'] ?? 1}', style: const TextStyle(fontSize: 13, color: p2gText))),
                          Text(fcfa(double.tryParse('${it['sous_total'] ?? ''}') ?? ((double.tryParse('${it['prix_unitaire'] ?? 0}') ?? 0) * (double.tryParse('${it['quantite'] ?? 1}') ?? 1))), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                        ]),
                      ),
                  ],
                ]),
              ),
            const SizedBox(height: 20),
            FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: p2gRed, padding: const EdgeInsets.symmetric(vertical: 15), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
              onPressed: () {
                shellTab.value = 0;
                Navigator.of(context).popUntil((r) => r.isFirst);
              },
              icon: const Icon(Icons.storefront_outlined, size: 18),
              label: const Text('Continuer mes achats', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
            ),
          ]),
        ),
      ),
    );
  }
}
