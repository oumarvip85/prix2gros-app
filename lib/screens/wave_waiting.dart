import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../api.dart';
import '../state.dart';
import '../ui.dart';
import 'my_lists.dart';
import 'order_success.dart';

const _pollEvery = Duration(seconds: 3);
const _maxPolls = 200; // 10 minutes

/// Attente du paiement Wave : ouvre Wave puis vérifie le paiement toutes les 3 secondes.
class WaveWaitingScreen extends StatefulWidget {
  const WaveWaitingScreen({super.key, required this.commandeId, required this.checkoutId, this.launchUrl, required this.reference, required this.total, this.isPack = false});
  final bool isPack;
  final int commandeId;
  final String checkoutId;
  final String? launchUrl;
  final String reference;
  final double total;

  @override
  State<WaveWaitingScreen> createState() => _WaveWaitingScreenState();
}

class _WaveWaitingScreenState extends State<WaveWaitingScreen> with WidgetsBindingObserver {
  String _status = 'waiting'; // waiting | success | error | expired
  String _message = '';
  int _polls = 0;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _openWave();
    _schedule();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _status == 'waiting') _schedule();
  }

  void _schedule() {
    _timer?.cancel();
    _timer = Timer(_pollEvery, _poll);
  }

  Future<void> _openWave() async {
    final u = widget.launchUrl;
    if (u == null || u.isEmpty) return;
    try {
      final ok = await launchUrl(Uri.parse(u), mode: LaunchMode.externalApplication);
      if (!ok) throw Exception();
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Impossible d'ouvrir Wave. Vérifiez que l'app est installée.")));
    }
  }

  Future<void> _poll() async {
    if (!mounted) return;
    _polls++;
    if (_polls > _maxPolls) {
      setState(() => _status = 'expired');
      return;
    }
    try {
      final r = await Api.instance.get('wave-checkout.php', {'checkout_id': widget.checkoutId});
      final ps = r['payment_status'];
      final cs = r['checkout_status'];
      if (ps == 'succeeded' && cs == 'complete') {
        if (!widget.isPack) await Cart.instance.clear();
        if (!mounted) return;
        setState(() => _status = 'success');
        await Future<void>.delayed(const Duration(milliseconds: 1200));
        if (!mounted) return;
        Navigator.of(context).pushReplacement(MaterialPageRoute(
            builder: (_) => widget.isPack
                ? PackOrderScreen(id: widget.commandeId)
                : OrderSuccessScreen(commandeId: widget.commandeId, reference: widget.reference, total: widget.total)));
        return;
      } else if (cs == 'expired' || ps == 'cancelled') {
        setState(() {
          _status = 'error';
          _message = 'Le paiement a été annulé ou a expiré. Votre commande est conservée.';
        });
        return;
      }
    } catch (_) {}
    _schedule();
  }

  void _retry() {
    _polls = 0;
    setState(() {
      _status = 'waiting';
      _message = '';
    });
    _openWave();
    _schedule();
  }

  void _home() {
    _timer?.cancel();
    shellTab.value = 0;
    Navigator.of(context).popUntil((r) => r.isFirst);
  }

  @override
  Widget build(BuildContext context) {
    final ref = widget.reference.isNotEmpty ? widget.reference : '#${widget.isPack ? 'PACK-' : ''}${widget.commandeId.toString().padLeft(6, '0')}';
    if (_status == 'success') {
      return Scaffold(
        backgroundColor: const Color(0xFFE8FAF0),
        body: Center(child: Column(mainAxisSize: MainAxisSize.min, children: const [
          Icon(Icons.check_circle, size: 90, color: Color(0xFF00B894)),
          SizedBox(height: 12),
          Text('Paiement confirmé !', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: Color(0xFF00B894))),
        ])),
      );
    }
    final failed = _status != 'waiting';
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(backgroundColor: p2gRed, foregroundColor: Colors.white, automaticallyImplyLeading: false, title: const Text('Paiement Wave', style: TextStyle(fontWeight: FontWeight.w800, color: Colors.white))),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(28),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            if (failed) ...[
              const Icon(Icons.highlight_off, size: 80, color: Color(0xFFE17055)),
              const SizedBox(height: 16),
              const Text('Paiement non reçu', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: Color(0xFFE17055))),
              const SizedBox(height: 8),
              Text(_message.isNotEmpty ? _message : 'La session a expiré. Votre commande est conservée — vous pouvez réessayer.', textAlign: TextAlign.center, style: const TextStyle(color: p2gTextLight, height: 1.4)),
            ] else ...[
              const SizedBox(
                width: 84,
                height: 84,
                child: Stack(alignment: Alignment.center, children: [
                  SizedBox(width: 84, height: 84, child: CircularProgressIndicator(strokeWidth: 4, color: Color(0xFF1B9EFF))),
                  Text('W', style: TextStyle(fontSize: 32, fontWeight: FontWeight.w900, color: Color(0xFF1B9EFF))),
                ]),
              ),
              const SizedBox(height: 20),
              const Text('En attente du paiement', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: p2gText)),
              const SizedBox(height: 8),
              const Text("Wave s'est ouvert sur votre téléphone.\nSuivez les instructions pour confirmer le paiement.", textAlign: TextAlign.center, style: TextStyle(color: p2gTextLight, height: 1.4)),
            ],
            const SizedBox(height: 20),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(color: p2gBg, borderRadius: BorderRadius.circular(12)),
              child: Column(children: [
                const Text('RÉFÉRENCE COMMANDE', style: TextStyle(fontSize: 11, color: p2gTextLight, fontWeight: FontWeight.w700)),
                const SizedBox(height: 4),
                Text(ref, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: p2gText)),
                if (!failed) ...[
                  const SizedBox(height: 8),
                  Text('Montant : ${fcfa(widget.total)}', style: const TextStyle(fontSize: 14, color: p2gTextLight)),
                ],
              ]),
            ),
            const SizedBox(height: 20),
            if (!failed)
              const Text('Cette page se met à jour automatiquement une fois le paiement reçu.', textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: p2gTextLight)),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                style: FilledButton.styleFrom(backgroundColor: const Color(0xFF1B9EFF), padding: const EdgeInsets.symmetric(vertical: 14), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
                onPressed: failed ? _retry : _openWave,
                icon: Icon(failed ? Icons.refresh : Icons.open_in_new, size: 18),
                label: Text(failed ? 'Réessayer avec Wave' : 'Rouvrir Wave', style: const TextStyle(fontWeight: FontWeight.w700)),
              ),
            ),
            if (!failed) ...[
              const SizedBox(height: 20),
              const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2, color: p2gRed)),
              const SizedBox(height: 6),
              const Text('Vérification en cours…', style: TextStyle(fontSize: 12, color: p2gTextLight)),
            ],
            const SizedBox(height: 12),
            TextButton(
              onPressed: failed
                  ? () {
                      _timer?.cancel();
                      shellTab.value = widget.isPack ? 4 : 3;
                      Navigator.of(context).popUntil((r) => r.isFirst);
                    }
                  : _home,
              child: Text(failed ? widget.isPack ? 'Retourner aux packs' : 'Retourner au panier' : "Annuler et retourner à l'accueil", style: const TextStyle(color: p2gTextLight)),
            ),
          ]),
        ),
      ),
    );
  }
}
