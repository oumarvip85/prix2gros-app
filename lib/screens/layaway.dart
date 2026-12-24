import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../api.dart';
import '../ui.dart';
import 'common.dart';

const _status = {'open': 'En cours', 'completed': 'Soldé', 'cancelled': 'Annulé', 'expired': 'Expiré'};

Widget _bar(dynamic pct) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: LinearProgressIndicator(value: (asNum(pct) / 100).clamp(0.0, 1.0), minHeight: 9, color: p2gRed, backgroundColor: const Color(0xFFE9ECEF)),
    );

class LayawayListScreen extends StatelessWidget {
  const LayawayListScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return LoadPage<List<Map>>(
      title: 'Plans échelonnés',
      load: () async {
        final r = await Api.instance.get('layaway.php', {'action': 'list'});
        return (r['data'] is List ? r['data'] as List : const []).whereType<Map>().toList();
      },
      build: (context, list, reload) => [
        if (list.isEmpty) emptyState(Icons.account_balance_wallet_outlined, 'Aucun plan', "Vous n'avez pas encore de plan de paiement échelonné."),
        for (final p in list)
          card(onTap: () async {
            await Navigator.of(context).push(MaterialPageRoute(builder: (_) => LayawayDetailScreen(planId: asNum(p['id']).toInt())));
            await reload();
          }, [
            Text('Plan #${p['id']}  ·  ${_status[p['status']] ?? p['status']}', style: const TextStyle(fontWeight: FontWeight.w800, color: p2gText)),
            _bar(p['progress']),
            kv('Versé', fcfa(asNum(p['paid_amount']))),
            kv('Reste', fcfa(asNum(p['remaining'])), color: p2gRed),
            kv('Total', fcfa(asNum(p['total_amount']))),
            kv('Échéance', frDate(p['due_date'])),
          ]),
      ],
    );
  }
}

class LayawayDetailScreen extends StatefulWidget {
  const LayawayDetailScreen({super.key, required this.planId});
  final int planId;

  @override
  State<LayawayDetailScreen> createState() => _LayawayDetailScreenState();
}

class _LayawayDetailScreenState extends State<LayawayDetailScreen> {
  final _amount = TextEditingController();
  bool _paying = false;

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  void _msg(String m) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  Future<void> _pay(double min, double remaining, Future<void> Function() reload) async {
    final a = double.tryParse(_amount.text.trim());
    if (a == null) return _msg('Entrez un montant valide.');
    if (a < min) return _msg('Minimum ${fcfa(min)}');
    if (a > remaining) return _msg('Dépasse le reste à payer (${fcfa(remaining)}).');
    setState(() => _paying = true);
    try {
      final r = await Api.instance.post('layaway.php?action=pay_wave', {'plan_id': widget.planId, 'amount': a});
      final id = r['checkout_id']?.toString();
      final url = r['wave_launch_url']?.toString();
      if (id == null || url == null) throw Exception('Impossible de démarrer le paiement.');
      if (!mounted) return;
      await Navigator.of(context).push(MaterialPageRoute(builder: (_) => _LayawayWaiting(planId: widget.planId, checkoutId: id, url: url, amount: a)));
      _amount.clear();
      await reload();
    } catch (e) {
      if (mounted) _msg(e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _paying = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return LoadPage<Map>(
      title: 'Plan #${widget.planId}',
      load: () => Api.instance.get('layaway.php', {'action': 'detail', 'id': '${widget.planId}'}),
      build: (context, data, reload) {
        final p = data['plan'] as Map;
        final remaining = asNum(p['remaining']);
        final paid = asNum(p['paid_amount']);
        final due = DateTime.tryParse('${p['due_date']}');
        final late = due != null && due.isBefore(DateTime.now());
        // Premier versement : acompte de 15 % ; ensuite 2 000 F minimum.
        final wanted = paid <= 0 ? (asNum(p['total_amount']) * 0.15 / 100).ceil() * 100.0 : 2000.0;
        final min = wanted < remaining ? wanted : remaining;
        final items = (data['items'] is List ? data['items'] as List : const []).whereType<Map>();
        final payments = (data['payments'] is List ? data['payments'] as List : const []).whereType<Map>();
        return [
          card([
            Text('${_status[p['status']] ?? p['status']}', style: const TextStyle(fontWeight: FontWeight.w800, color: p2gText)),
            _bar(p['progress']),
            kv('Base', fcfa(asNum(p['base_amount']))),
            kv('Frais (${p['fee_percent']} %)', fcfa(asNum(p['fee_amount']))),
            kv('Total', fcfa(asNum(p['total_amount']))),
            kv('Versé', fcfa(paid)),
            kv('Reste', fcfa(remaining), color: p2gRed),
            kv('Échéance', frDate(p['due_date'])),
          ]),
          if (p['status'] == 'open' && remaining > 0 && late)
            card([const Text("Échéance dépassée : le paiement n'est plus possible. Contactez l'administrateur.", style: TextStyle(color: p2gRed, fontWeight: FontWeight.w700))])
          else if (p['status'] == 'open' && remaining > 0)
            card([
              Text(paid <= 0 ? 'Acompte obligatoire : ${fcfa(min)} minimum (15 %)' : 'Versement : ${fcfa(min)} minimum', style: const TextStyle(fontWeight: FontWeight.w700, color: p2gText)),
              const SizedBox(height: 10),
              TextField(controller: _amount, keyboardType: TextInputType.number, decoration: const InputDecoration(border: OutlineInputBorder(), hintText: 'Montant en FCFA', isDense: true)),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  style: FilledButton.styleFrom(backgroundColor: const Color(0xFF1B9EFF), padding: const EdgeInsets.symmetric(vertical: 14)),
                  onPressed: _paying ? null : () => _pay(min, remaining, reload),
                  child: Text(_paying ? 'Patientez…' : 'Payer via Wave'),
                ),
              ),
            ]),
          for (final i in items)
            card([
              Text('${i['product_name']}', style: const TextStyle(fontWeight: FontWeight.w700, color: p2gText)),
              if (i['taille'] != null || i['couleur'] != null) Text([i['taille'], i['couleur']].where((e) => e != null && '$e'.isNotEmpty).join(' / '), style: const TextStyle(fontSize: 12, color: p2gTextLight)),
              kv('Quantité', '${asNum(i['quantity']).toInt()}'),
              // unit_price inclut déjà l'expédition.
              kv('Total article', fcfa(asNum(i['unit_price']) * asNum(i['quantity']))),
            ]),
          if (payments.isNotEmpty)
            card([
              const Text('Versements', style: TextStyle(fontWeight: FontWeight.w800, color: p2gText)),
              for (final v in payments) kv(frDate(v['paid_at']), fcfa(asNum(v['amount']))),
            ]),
        ];
      },
    );
  }
}

/// Attente du versement : vérifie auprès du serveur toutes les 4 secondes.
class _LayawayWaiting extends StatefulWidget {
  const _LayawayWaiting({required this.planId, required this.checkoutId, required this.url, required this.amount});
  final int planId;
  final String checkoutId;
  final String url;
  final double amount;

  @override
  State<_LayawayWaiting> createState() => _LayawayWaitingState();
}

class _LayawayWaitingState extends State<_LayawayWaiting> {
  Timer? _timer;
  int _polls = 0;
  bool _done = false;
  bool _stopped = false;

  @override
  void initState() {
    super.initState();
    _open();
    _timer = Timer(const Duration(seconds: 4), _poll);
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
      final r = await Api.instance.get('layaway.php', {'action': 'check_payment', 'checkout_id': widget.checkoutId, 'plan_id': '${widget.planId}', 'amount': '${widget.amount.round()}'});
      if (r['confirmed'] == true) {
        if (mounted) setState(() => _done = true);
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
      appBar: redBar('Paiement Wave', back: true),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            if (_done) const Icon(Icons.check_circle, size: 80, color: Color(0xFF00B894)) else if (!_stopped) const CircularProgressIndicator(color: p2gRed),
            const SizedBox(height: 18),
            Text(_done ? 'Versement confirmé !' : (_stopped ? 'Paiement non reçu' : 'En attente du paiement…'), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: p2gText)),
            const SizedBox(height: 8),
            Text(fcfa(widget.amount), style: const TextStyle(color: p2gTextLight)),
            const SizedBox(height: 20),
            if (!_done) OutlinedButton(onPressed: _open, child: const Text('Rouvrir Wave')),
            FilledButton(style: FilledButton.styleFrom(backgroundColor: p2gRed), onPressed: () => Navigator.of(context).pop(), child: const Text('Retour au plan')),
          ]),
        ),
      ),
    );
  }
}
