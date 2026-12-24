import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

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
      final draft = r['draft']?.toString();
      final url = r['wave_launch_url']?.toString();
      if (r['success'] != true || draft == null || url == null) throw Exception(r['error'] ?? 'Impossible de démarrer le paiement.');
      if (!mounted) return;
      final id = await Navigator.of(context).push<int>(MaterialPageRoute(builder: (_) => _DepositWaiting(draft: draft, url: url, amount: asNum(r['deposit']))));
      if (id == null) {
        // Acompte non confirmé : aucun plan, le panier reste intact.
        if (mounted) setState(() => _busy = false);
        return;
      }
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
              "• Le plan n'est créé qu'après paiement de l'acompte de 15 %.\n"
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
              ChoiceChip(
                label: Text('$m mois (+${m * 4} %)'),
                selected: _months == m,
                showCheckmark: true,
                checkmarkColor: Colors.white,
                selectedColor: const Color(0xFF1E9E4A),
                backgroundColor: Colors.white,
                labelStyle: TextStyle(color: _months == m ? Colors.white : p2gText, fontWeight: FontWeight.w700),
                onSelected: (_) => setState(() => _months = m),
              ),
          ]),
        ]),
        card([
          kv('Produits + expédition', fcfa(base)),
          kv('Frais ($fee %)', fcfa(total - base)),
          kv('Total', fcfa(total), color: p2gRed),
          kv('Par mois (environ)', fcfa((total / _months).ceilToDouble())),
          kv('Acompte à payer (15 %)', fcfa(deposit), color: p2gRed),
        ]),
        for (final i in items)
          card([
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              ClipRRect(borderRadius: BorderRadius.circular(8), child: SizedBox(width: 72, height: 72, child: ProductImage(url: i.image ?? ''))),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(i.nom, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: p2gText)),
                  if (i.variations.isNotEmpty) Text(i.variations.values.join(' / '), style: const TextStyle(fontSize: 12, color: p2gTextLight)),
                  const SizedBox(height: 4),
                  Text('${i.quantite} × ${fcfa(i.prixProduit + i.prixExpedition)}', style: const TextStyle(fontSize: 13, color: p2gRed, fontWeight: FontWeight.w800)),
                ]),
              ),
            ]),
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
            child: Text(_busy ? 'Patientez…' : "Payer l'acompte (${fcfa(deposit)})"),
          ),
        ),
      ),
    );
  }
}

/// Attend la confirmation de l'acompte ; renvoie l'identifiant du plan créé.
class _DepositWaiting extends StatefulWidget {
  const _DepositWaiting({required this.draft, required this.url, required this.amount});
  final String draft;
  final String url;
  final double amount;

  @override
  State<_DepositWaiting> createState() => _DepositWaitingState();
}

class _DepositWaitingState extends State<_DepositWaiting> {
  Timer? _timer;
  int _polls = 0;
  bool _stopped = false;

  @override
  void initState() {
    super.initState();
    _open();
    _timer = Timer(const Duration(seconds: 5), _poll);
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _open() async {
    try {
      await launchUrl(Uri.parse(widget.url), mode: LaunchMode.externalApplication);
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Impossible d'ouvrir Wave.")));
    }
  }

  Future<void> _poll() async {
    try {
      final r = await Api.instance.get('layaway.php', {'action': 'check_draft', 'draft': widget.draft});
      if (r['confirmed'] == true) {
        if (mounted) Navigator.of(context).pop(asNum(r['plan_id']).toInt());
        return;
      }
    } catch (_) {}
    if (!mounted) return;
    if (++_polls >= 150) {
      setState(() => _stopped = true);
      return;
    }
    _timer = Timer(const Duration(seconds: 4), _poll);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: redBar('Acompte Wave', back: true),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            if (!_stopped) const CircularProgressIndicator(color: p2gRed),
            const SizedBox(height: 18),
            Text(_stopped ? 'Paiement non reçu' : 'En attente du paiement…', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: p2gText)),
            const SizedBox(height: 8),
            Text(fcfa(widget.amount), style: const TextStyle(color: p2gTextLight)),
            const SizedBox(height: 8),
            const Text("Le plan sera créé seulement après confirmation de l'acompte.", textAlign: TextAlign.center, style: TextStyle(color: p2gTextLight)),
            const SizedBox(height: 20),
            OutlinedButton(onPressed: _open, child: const Text('Rouvrir Wave')),
            TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Annuler')),
          ]),
        ),
      ),
    );
  }
}
