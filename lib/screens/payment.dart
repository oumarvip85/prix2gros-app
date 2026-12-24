import 'package:material_ui/material_ui.dart';

import '../api.dart';
import '../state.dart';
import '../ui.dart';
import 'wave_waiting.dart';

const _border = Color(0xFFE9ECEF);

class _Method {
  const _Method(this.id, this.name, this.sub, this.bg, this.logo, this.available);
  final String id;
  final String name;
  final String sub;
  final Color bg;
  final String logo;
  final bool available;
}

const _methods = [
  _Method('wave', 'Wave', 'Paiement mobile rapide', Color(0xFF1B9EFF), 'assets/brand/logo_wave.png', true),
  _Method('orange_money', 'Orange Money', 'Paiement via Orange', Color(0xFFFF6600), 'assets/brand/logo_orange.png', false),
  _Method('mtn_money', 'MTN MoMo', 'Mobile Money MTN', Color(0xFF005288), 'assets/brand/logo_mtn.png', false),
  _Method('moov_money', 'Moov Money', 'Paiement via Moov', Color(0xFFFF8200), 'assets/brand/logo_moov.png', false),
];

/// Choix du moyen de paiement. La commande n'est créée qu'au clic sur « Confirmer ».
class PaymentScreen extends StatefulWidget {
  const PaymentScreen({super.key, required this.orderData, required this.total, required this.originalTotal, required this.discount, this.promoCode});
  final Map<String, Object?> orderData;
  final double total;
  final double originalTotal;
  final double discount;
  final String? promoCode;

  @override
  State<PaymentScreen> createState() => _PaymentScreenState();
}

class _PaymentScreenState extends State<PaymentScreen> {
  String _selected = 'wave';
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    // Prévient l'administrateur qu'un client est sur la page de paiement.
    Api.instance.post('pay_intent.php', {'total': widget.total}).then((_) {}, onError: (_) {});
  }

  void _err(String title, String msg) {
    showDialog<void>(context: context, builder: (c) => AlertDialog(title: Text(title), content: Text(msg), actions: [TextButton(onPressed: () => Navigator.pop(c), child: const Text('OK'))]));
  }

  Future<void> _pay() async {
    setState(() => _loading = true);
    try {
      final order = await Api.instance.post('orders.php', {...widget.orderData, 'methode_paiement': _selected});
      final id = (order['commande_id'] as num?)?.toInt();
      if (id == null) throw Exception((order['error'] ?? 'Erreur lors de la commande').toString());
      final ref = (order['reference'] ?? '').toString();
      final total = (order['total'] as num?)?.toDouble() ?? widget.total;
      final wave = await Api.instance.post('wave-checkout.php', {'commande_id': id});
      final checkout = wave['checkout_id']?.toString();
      if (checkout == null) throw Exception((wave['error'] ?? 'Impossible de créer la session Wave').toString());
      if (!mounted) return;
      await Navigator.of(context).pushReplacement(MaterialPageRoute(
        builder: (_) => WaveWaitingScreen(commandeId: id, checkoutId: checkout, launchUrl: wave['wave_launch_url']?.toString(), reference: ref, total: total),
      ));
      return;
    } catch (e) {
      _err('Erreur commande', e.toString().replaceFirst('Exception: ', ''));
    }
    if (mounted) setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    final cart = Cart.instance;
    return Scaffold(
      backgroundColor: p2gBg,
      appBar: AppBar(backgroundColor: p2gRed, foregroundColor: Colors.white, title: const Text('Paiement', style: TextStyle(fontWeight: FontWeight.w800, color: Colors.white))),
      body: Column(children: [
        Expanded(
          child: ListView(padding: const EdgeInsets.all(16), children: [
            if (cart.hasPromo)
              Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: const Color(0xFFE83E8C), borderRadius: BorderRadius.circular(10)),
                child: const Text('🔥 Prix promotionnels inclus dans cette commande — Offre à durée limitée !', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 12)),
              ),
            _card('Récapitulatif', [
              for (final i in cart.items)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('${i.nom} × ${i.quantite}', maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13, color: p2gText)),
                        if (i.variations.isNotEmpty || i.shippingMethod != null)
                          Text([if (i.variations.isNotEmpty) i.variations.values.join(' / '), if (i.shippingMethod != null) (i.shippingMethod == 'avion' ? '✈️' : '🚢')].join('  '), style: const TextStyle(fontSize: 11, color: p2gTextLight)),
                      ]),
                    ),
                    Text(fcfa((i.prixProduit + i.prixExpedition) * i.quantite), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: p2gText)),
                  ]),
                ),
              if (widget.discount > 0) ...[
                _row('Sous-total', fcfa(widget.originalTotal), p2gTextLight),
                _row('Code promo${widget.promoCode != null ? ' (${widget.promoCode})' : ''}', '-${fcfa(widget.discount)}', const Color(0xFF27AE60)),
              ],
              const Divider(color: _border),
              Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                const Text('Total à payer', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                Text(fcfa(widget.total), style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 18, color: p2gRed)),
              ]),
            ]),
            _card('Moyen de paiement', [for (final m in _methods) _methodTile(m)]),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: const Color(0xFFFFF3F0), borderRadius: BorderRadius.circular(10)),
              child: const Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Icon(Icons.info_outline, size: 18, color: p2gRed),
                SizedBox(width: 8),
                Expanded(child: Text("Après validation, l'application Wave s'ouvrira pour finaliser votre paiement. Une confirmation vous sera envoyée par email et WhatsApp.", style: TextStyle(fontSize: 12, color: p2gTextLight, height: 1.4))),
              ]),
            ),
          ]),
        ),
        Material(
          color: Colors.white,
          child: SafeArea(
            top: false,
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: const BoxDecoration(border: Border(top: BorderSide(color: _border))),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(backgroundColor: p2gRed, padding: const EdgeInsets.symmetric(vertical: 15), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
                  onPressed: _loading ? null : _pay,
                  icon: _loading ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Icon(Icons.lock, size: 18),
                  label: const Text('Confirmer — Wave', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                ),
              ),
            ),
          ),
        ),
      ]),
    );
  }

  Widget _row(String l, String v, Color c) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [Text(l, style: TextStyle(fontSize: 13, color: c)), Text(v, style: TextStyle(fontSize: 13, color: c, fontWeight: FontWeight.w700))]),
      );

  Widget _card(String title, List<Widget> children) => Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: p2gText)),
          const SizedBox(height: 12),
          ...children,
        ]),
      );

  Widget _methodTile(_Method m) {
    final sel = _selected == m.id;
    final off = !m.available;
    return GestureDetector(
      onTap: off ? null : () => setState(() => _selected = m.id),
      child: Opacity(
        opacity: off ? 0.55 : 1,
        child: Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: sel && !off ? const Color(0xFFF0F8FF) : Colors.white, border: Border.all(color: sel && !off ? const Color(0xFF1B9EFF) : _border, width: 2), borderRadius: BorderRadius.circular(12)),
          child: Row(children: [
            Container(
              width: 46,
              height: 46,
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(color: m.bg, borderRadius: BorderRadius.circular(12)),
              child: Image.asset(m.logo, fit: BoxFit.contain, errorBuilder: (_, __, ___) => const SizedBox()),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Text(m.name, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: p2gText)),
                  if (off)
                    Container(
                      margin: const EdgeInsets.only(left: 8),
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(color: const Color(0xFFEEEEEE), borderRadius: BorderRadius.circular(8)),
                      child: const Text('Bientôt', style: TextStyle(fontSize: 10, color: p2gTextLight, fontWeight: FontWeight.w700)),
                    ),
                ]),
                Text(m.sub, style: const TextStyle(fontSize: 12, color: p2gTextLight)),
              ]),
            ),
            if (off)
              const Icon(Icons.lock_outline, size: 18, color: Color(0xFFCCCCCC))
            else
              Container(
                width: 22,
                height: 22,
                decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: sel ? const Color(0xFF1B9EFF) : const Color(0xFFCCCCCC), width: 2)),
                child: sel ? Center(child: Container(width: 10, height: 10, decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0xFF1B9EFF)))) : null,
              ),
          ]),
        ),
      ),
    );
  }
}
