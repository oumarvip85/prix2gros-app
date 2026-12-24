import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';

import '../api.dart';
import '../locations.dart';
import '../state.dart';
import '../ui.dart';
import 'payment.dart';

const _border = Color(0xFFE9ECEF);
const _expInfo = {
  'bateau': ('🚢', 'Par bateau — Économique', '45 à 70 jours environ'),
  'avion': ('✈️', 'Par avion — Rapide', '15 à 25 jours environ'),
};

/// Informations de livraison, reprises de l'ancienne application.
class CheckoutScreen extends StatefulWidget {
  const CheckoutScreen({super.key});

  @override
  State<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends State<CheckoutScreen> {
  final _nom = TextEditingController();
  final _tel = TextEditingController();
  final _email = TextEditingController();
  final _ville = TextEditingController();
  final _notes = TextEditingController();
  final _promo = TextEditingController();

  String _pays = '';
  String _commune = '';
  final Map<String, String?> _errors = {};
  bool _geo = true;

  Map<String, dynamic>? _promoData;
  String? _promoError;
  bool _promoLoading = false;

  @override
  void initState() {
    super.initState();
    final u = Session.instance.user ?? {};
    _nom.text = (u['nom'] ?? '').toString();
    _tel.text = (u['telephone'] ?? '').toString();
    _email.text = (u['email'] ?? '').toString();
    _detectCountry();
  }

  @override
  void dispose() {
    for (final c in [_nom, _tel, _email, _ville, _notes, _promo]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _detectCountry() async {
    try {
      final r = await http.get(Uri.parse('https://ipapi.co/json/')).timeout(const Duration(seconds: 6));
      final code = (jsonDecode(r.body) as Map)['country_code']?.toString();
      if (mounted && code != null && countries.any((c) => c.code == code) && _pays.isEmpty) {
        setState(() {
          _pays = code;
          _ville.clear();
          _commune = '';
        });
      }
    } catch (_) {}
    if (mounted) setState(() => _geo = false);
  }

  Cart get _cart => Cart.instance;
  double get _discount => ((_promoData?['discount']) as num?)?.toDouble() ?? 0;
  double get _finalTotal {
    final raw = (_cart.total - _discount).clamp(0, double.infinity).toDouble();
    return _discount > 0 ? (raw / 100).ceil() * 100.0 : raw;
  }

  List<String> get _methods => _cart.items.map((i) => i.shippingMethod).whereType<String>().toSet().toList();

  bool _validate() {
    _errors.clear();
    if (_nom.text.trim().isEmpty) _errors['nom'] = 'Nom requis';
    if (_tel.text.trim().isEmpty) _errors['tel'] = 'Téléphone requis';
    if (_pays.isEmpty) _errors['pays'] = 'Pays requis';
    if (_ville.text.trim().isEmpty) _errors['ville'] = 'Ville requise';
    if (_pays == 'CI' && _commune.trim().isEmpty) _errors['commune'] = 'Commune requise';
    setState(() {});
    return _errors.isEmpty;
  }

  Future<void> _applyPromo() async {
    if (_promo.text.trim().isEmpty) return;
    setState(() {
      _promoLoading = true;
      _promoError = null;
      _promoData = null;
    });
    try {
      final r = await Api.instance.post('apply_promo.php', {
        'code': _promo.text.trim(),
        'subtotal': _cart.subtotal,
        'shipping': _cart.shipping,
        'has_promo_item': _cart.hasPromo,
      });
      if (r['ok'] == true || r['success'] == true) {
        _promoData = r;
      } else {
        _promoError = (r['error'] ?? 'Code invalide.').toString();
      }
    } catch (e) {
      _promoError = e.toString().replaceFirst('Exception: ', '');
    }
    if (mounted) setState(() => _promoLoading = false);
  }

  void _submit() {
    if (!_validate()) return;
    final paysName = countries.firstWhere((c) => c.code == _pays, orElse: () => countries.last).name;
    final order = <String, Object?>{
      'nom': _nom.text.trim(),
      'email': _email.text.trim(),
      'telephone': _tel.text.trim(),
      'ville': _ville.text.trim(),
      'commune': _commune,
      'pays': paysName,
      'expedition': _methods.isEmpty ? 'bateau' : _methods.join('+'),
      'notes': _notes.text,
      'promo_code': _promoData?['code'],
      'coupon_id': _promoData?['coupon_id'],
      'items': [
        for (final i in _cart.items)
          {
            'produit_id': i.id,
            'quantite': i.quantite,
            'variation_id': i.variationId,
            'variations': i.variations,
            'expedition': i.shippingMethod,
          },
      ],
    };
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => PaymentScreen(orderData: order, total: _finalTotal, originalTotal: _cart.total, discount: _discount, promoCode: _promoData?['code']?.toString()),
    ));
  }

  Future<String?> _pick(String title, List<String> items, {List<String>? labels}) {
    return showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (c) => SafeArea(
        child: SizedBox(
          height: MediaQuery.of(c).size.height * 0.7,
          child: Column(children: [
            Padding(padding: const EdgeInsets.all(16), child: Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: p2gText))),
            Expanded(
              child: ListView.builder(
                itemCount: items.length,
                itemBuilder: (c, i) => ListTile(title: Text(labels?[i] ?? items[i]), onTap: () => Navigator.pop(c, items[i])),
              ),
            ),
          ]),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cities = _pays.isEmpty ? null : citiesForCountry(_pays);
    final showCommune = _pays == 'CI';
    final abidjan = showCommune && _ville.text == 'Abidjan';
    return Scaffold(
      backgroundColor: p2gBg,
      appBar: AppBar(backgroundColor: p2gRed, foregroundColor: Colors.white, title: const Text('Commande', style: TextStyle(fontWeight: FontWeight.w800, color: Colors.white))),
      body: Column(children: [
        Expanded(
          child: ListView(padding: const EdgeInsets.all(16), keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.manual, children: [
            if (_cart.hasPromo)
              Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: const Color(0xFFE83E8C), borderRadius: BorderRadius.circular(10)),
                child: const Text('🔥 Prix promotionnels appliqués sur votre commande — Offre à durée limitée !', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 12)),
              ),
            _card('Informations personnelles', Icons.person_outline, [
              _field('Nom complet', _nom, 'Jean Dupont', 'nom', required: true),
              _field('Téléphone', _tel, '+225 07 xx xx xx xx', 'tel', type: TextInputType.phone, required: true),
              _field('Email (optionnel)', _email, 'votre@email.com', 'email', type: TextInputType.emailAddress),
            ]),
            _card('Adresse de livraison', Icons.location_on_outlined, [
              _selector('Pays', _pays.isEmpty ? (_geo ? '📍 Détection en cours...' : 'Choisir un pays') : _countryLabel(_pays), 'pays', () async {
                final r = await _pick('Pays', countries.map((c) => c.code).toList(), labels: countries.map((c) => '${c.flag}  ${c.name}').toList());
                if (r != null) {
                  setState(() {
                    _pays = r;
                    _ville.clear();
                    _commune = '';
                    _errors['pays'] = null;
                  });
                }
              }),
              if (_pays.isNotEmpty && cities != null)
                _selector('Ville', _ville.text.isEmpty ? 'Choisir une ville' : _ville.text, 'ville', () async {
                  final r = await _pick('Ville', cities);
                  if (r != null) {
                    setState(() {
                      _ville.text = r;
                      _commune = r != 'Abidjan' ? r : '';
                      _errors['ville'] = null;
                    });
                  }
                })
              else if (_pays.isNotEmpty)
                _field('Ville', _ville, 'Votre ville', 'ville', required: true),
              if (showCommune && _ville.text.isNotEmpty)
                abidjan
                    ? _selector('Commune', _commune.isEmpty ? 'Choisir une commune' : _commune, 'commune', () async {
                        final r = await _pick('Commune', abidjanCommunes);
                        if (r != null) {
                          setState(() {
                            _commune = r;
                            _errors['commune'] = null;
                          });
                        }
                      })
                    : _selector('Commune', _commune, 'commune', null, check: true),
            ]),
            if (_methods.isNotEmpty)
              _card("Mode d'expédition", Icons.flight_outlined, [
                for (final m in _methods)
                  Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(color: const Color(0xFFFFF8F7), border: Border.all(color: p2gRed, width: 1.5), borderRadius: BorderRadius.circular(10)),
                    child: Row(children: [
                      Text(_expInfo[m]?.$1 ?? '📦', style: const TextStyle(fontSize: 22)),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(_expInfo[m]?.$2 ?? m, style: const TextStyle(fontWeight: FontWeight.w700, color: p2gText)),
                          Text(_expInfo[m]?.$3 ?? '', style: const TextStyle(fontSize: 12, color: p2gTextLight)),
                        ]),
                      ),
                      const Icon(Icons.circle, size: 10, color: p2gRed),
                    ]),
                  ),
              ]),
            _card('Notes (optionnel)', Icons.chat_bubble_outline, [
              TextField(controller: _notes, maxLines: 3, decoration: _dec('Instructions de livraison...')),
            ]),
            if (!_cart.hasPromo) _card('Code promo', Icons.sell_outlined, [_promoBlock()]),
            _card('Récapitulatif', Icons.receipt_long_outlined, [
              for (final i in _cart.items)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('${i.nom} × ${i.quantite}', maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13, color: p2gText)),
                        if (i.variations.isNotEmpty || i.shippingMethod != null)
                          Text([if (i.variations.isNotEmpty) i.variations.values.join(' / '), if (i.shippingMethod != null) _expInfo[i.shippingMethod]?.$1 ?? ''].join('  '), style: const TextStyle(fontSize: 11, color: p2gTextLight)),
                      ]),
                    ),
                    Text(fcfa((i.prixProduit + i.prixExpedition) * i.quantite), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: p2gText)),
                  ]),
                ),
              const Divider(color: _border),
              if (_discount > 0) ...[
                _line('Sous-total', fcfa(_cart.total), p2gTextLight),
                _line('Code promo (${_promoData?['code']})', '-${fcfa(_discount)}', const Color(0xFF27AE60)),
              ],
              Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                const Text('Total estimé', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                Text(fcfa(_finalTotal), style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 17, color: p2gRed)),
              ]),
            ]),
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
                  onPressed: _submit,
                  icon: const Icon(Icons.check_circle, size: 20),
                  label: const Text('Confirmer la commande', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                ),
              ),
            ),
          ),
        ),
      ]),
    );
  }

  String _countryLabel(String code) {
    final c = countries.firstWhere((x) => x.code == code, orElse: () => countries.last);
    return '${c.flag}  ${c.name}';
  }

  Widget _line(String l, String v, Color c) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [Text(l, style: TextStyle(fontSize: 13, color: c)), Text(v, style: TextStyle(fontSize: 13, color: c, fontWeight: FontWeight.w700))]),
      );

  Widget _promoBlock() {
    if (_promoData != null) {
      return Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: const Color(0xFFE8FAF0), borderRadius: BorderRadius.circular(10)),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${_promoData!['code']}', style: const TextStyle(fontWeight: FontWeight.w800, color: Color(0xFF27AE60))),
              Text('Économie : -${fcfa(_discount)}', style: const TextStyle(fontSize: 12, color: p2gTextLight)),
            ]),
          ),
          IconButton(
            icon: const Icon(Icons.cancel, color: Color(0xFFD63031)),
            onPressed: () => setState(() {
              _promoData = null;
              _promo.clear();
            }),
          ),
        ]),
      );
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Expanded(child: TextField(controller: _promo, textCapitalization: TextCapitalization.characters, decoration: _dec('Entrez un code promo'), onChanged: (_) => setState(() => _promoError = null))),
        const SizedBox(width: 8),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: p2gRed, padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14)),
          onPressed: _promoLoading || _promo.text.trim().isEmpty ? null : _applyPromo,
          child: _promoLoading ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Text('Appliquer'),
        ),
      ]),
      if (_promoError != null) Padding(padding: const EdgeInsets.only(top: 6), child: Text(_promoError!, style: const TextStyle(color: Color(0xFFD63031), fontSize: 12))),
    ]);
  }

  InputDecoration _dec(String hint, {bool error = false}) => InputDecoration(
        hintText: hint,
        hintStyle: const TextStyle(color: p2gTextLight),
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide(color: error ? const Color(0xFFD63031) : _border, width: 1.5)),
        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: p2gRed, width: 1.5)),
      );

  Widget _card(String title, IconData icon, List<Widget> children) => Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [Icon(icon, size: 16, color: p2gText), const SizedBox(width: 6), Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: p2gText))]),
          const SizedBox(height: 12),
          ...children,
        ]),
      );

  Widget _wrap(String label, bool required, Widget child, String? err) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('$label${required ? ' *' : ''}', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: p2gTextLight)),
          const SizedBox(height: 5),
          child,
          if (err != null) Padding(padding: const EdgeInsets.only(top: 4), child: Text(err, style: const TextStyle(color: Color(0xFFD63031), fontSize: 12))),
        ]),
      );

  Widget _field(String label, TextEditingController c, String hint, String key, {TextInputType? type, bool required = false}) =>
      _wrap(label, required, TextField(controller: c, keyboardType: type, autocorrect: false, decoration: _dec(hint, error: _errors[key] != null), onChanged: (_) => setState(() => _errors[key] = null)), _errors[key]);

  Widget _selector(String label, String value, String key, VoidCallback? onTap, {bool check = false}) => _wrap(
        label,
        true,
        InkWell(
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
            decoration: BoxDecoration(color: check ? const Color(0xFFF5F5F5) : null, border: Border.all(color: _errors[key] != null ? const Color(0xFFD63031) : _border, width: 1.5), borderRadius: BorderRadius.circular(10)),
            child: Row(children: [
              Expanded(child: Text(value, style: TextStyle(fontSize: 14, color: value.isEmpty || value.startsWith('Choisir') || value.startsWith('📍') ? p2gTextLight : p2gText))),
              Icon(check ? Icons.check_circle : Icons.keyboard_arrow_down, size: check ? 16 : 20, color: check ? const Color(0xFF00B894) : p2gTextLight),
            ]),
          ),
        ),
        _errors[key],
      );
}
