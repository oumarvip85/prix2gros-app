import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../api.dart';
import '../state.dart';
import '../ui.dart';
import 'auth.dart';
import 'common.dart';

Widget _img(String url, {double? w, double? h}) => Image.network(url, width: w, height: h, fit: BoxFit.cover, errorBuilder: (_, __, ___) => Container(width: w, height: h, color: const Color(0xFFEEEEEE), child: const Icon(Icons.image_outlined, color: Color(0xFFBBBBBB))));

Widget _progress(Map g) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const SizedBox(height: 6),
      LinearProgressIndicator(value: (asNum(g['pourcentage']) / 100).clamp(0.0, 1.0), minHeight: 8, color: p2gRed, backgroundColor: const Color(0xFFE9ECEF)),
      const SizedBox(height: 4),
      Text('${asNum(g['quantite_actuelle']).toInt()}/${asNum(g['quantite_min']).toInt()} · fin le ${frDate(g['date_fin'])}', style: const TextStyle(fontSize: 12, color: p2gTextLight)),
    ]);

/// Liste des achats groupés ouverts.
class GroupListScreen extends StatelessWidget {
  const GroupListScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return LoadPage<List<Map>>(
      title: 'Achats groupés',
      load: () async {
        final l = (await Api.instance.get('group_buy.php', {'action': 'list'}))['groups'];
        return (l is List ? l : const []).whereType<Map>().toList();
      },
      build: (context, list, reload) => [
        if (list.isEmpty) emptyState(Icons.groups_outlined, 'Aucun achat groupé', "Aucun achat groupé n'est ouvert pour le moment. Revenez bientôt."),
        for (final g in list)
          card(onTap: () async {
            await Navigator.of(context).push(MaterialPageRoute(builder: (_) => GroupDetailScreen(groupId: asNum(g['group_id']).toInt())));
            await reload();
          }, [
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              ClipRRect(borderRadius: BorderRadius.circular(10), child: _img('${g['image'] ?? ''}', w: 96, h: 96)),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${g['nom']}', maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, color: p2gText)),
                  const SizedBox(height: 4),
                  Text(fcfa(asNum(g['prix_groupe'])), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: p2gRed)),
                  if (asNum(g['prix_normal']) > asNum(g['prix_groupe'])) Text(fcfa(asNum(g['prix_normal'])), style: const TextStyle(fontSize: 12, color: p2gTextLight, decoration: TextDecoration.lineThrough)),
                ]),
              ),
            ]),
            _progress(g),
          ]),
      ],
    );
  }
}

class GroupDetailScreen extends StatefulWidget {
  const GroupDetailScreen({super.key, required this.groupId});
  final int groupId;

  @override
  State<GroupDetailScreen> createState() => _GroupDetailScreenState();
}

class _GroupDetailScreenState extends State<GroupDetailScreen> {
  Map? _g;
  bool _error = false;
  bool _busy = false;
  String? _shipping;
  int _qty = 1;
  final Map<int, int> _varQty = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _error = false);
    try {
      final g = (await Api.instance.get('group_buy.php', {'action': 'detail', 'group_id': '${widget.groupId}'}))['group'] as Map;
      if (mounted) setState(() => _g = g);
    } catch (_) {
      if (mounted) setState(() => _error = true);
    }
  }

  void _msg(String m) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  List<Map> get _variations => (_g?['variations'] is List ? _g!['variations'] as List : const []).whereType<Map>().toList();

  List<String> get _modes {
    final m = '${_g?['shipping_mode'] ?? 'both'}';
    return m == 'avion' || m == 'bateau' ? [m] : ['bateau', 'avion'];
  }

  int get _totalQty => _variations.isEmpty ? _qty : _varQty.values.fold(0, (a, b) => a + b);

  double get _total => _totalQty * (asNum(_g?['prix_groupe']) + asNum(_g?['prix_expedition_${_shipping ?? _modes.first}']));

  Future<void> _join() async {
    if (_totalQty <= 0) return _msg('Choisissez au moins une quantité.');
    if (!Session.instance.isLoggedIn) {
      await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AuthScreen()));
      if (!mounted || !Session.instance.isLoggedIn) return;
    }
    setState(() => _busy = true);
    try {
      final r = await Api.instance.post('group_buy.php?action=join', {
        'group_id': widget.groupId,
        'shipping_method': _shipping ?? _modes.first,
        if (_variations.isEmpty) 'quantite': _qty else 'variations': {for (final e in _varQty.entries) if (e.value > 0) '${e.key}': e.value},
      });
      if (r['success'] != true) throw Exception(r['error'] ?? 'Inscription impossible.');
      if (!mounted) return;
      await payGroup(context, asNum(r['participant_id']).toInt());
      await _load();
    } catch (e) {
      if (mounted) _msg(e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _stepper(int value, ValueChanged<int> set, {int min = 0, int max = 999}) => Row(mainAxisSize: MainAxisSize.min, children: [
        IconButton(onPressed: value > min ? () => set(value - 1) : null, icon: const Icon(Icons.remove_circle_outline)),
        Text('$value', style: const TextStyle(fontWeight: FontWeight.w800)),
        IconButton(onPressed: value < max ? () => set(value + 1) : null, icon: const Icon(Icons.add_circle_outline, color: p2gRed)),
      ]);

  String _label(Map v) {
    final parts = [v['taille'], v['couleur']].where((e) => e != null && '$e'.isNotEmpty).join(' / ');
    return parts.isEmpty ? 'Variante ${v['id']}' : parts;
  }

  @override
  Widget build(BuildContext context) {
    final g = _g;
    return Scaffold(
      backgroundColor: p2gBg,
      appBar: redBar('Achat groupé', back: true),
      body: g == null
          ? Center(child: _error ? FilledButton(style: FilledButton.styleFrom(backgroundColor: p2gRed), onPressed: _load, child: const Text('Réessayer')) : const CircularProgressIndicator(color: p2gRed))
          : ListView(padding: const EdgeInsets.all(16), children: [
              ClipRRect(borderRadius: BorderRadius.circular(14), child: AspectRatio(aspectRatio: 1, child: _img('${g['image'] ?? ''}'))),
              const SizedBox(height: 12),
              card([
                Text('${g['nom']}', style: const TextStyle(fontWeight: FontWeight.w800, color: p2gText, fontSize: 16)),
                Text(fcfa(asNum(g['prix_groupe'])), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: p2gRed)),
                _progress(g),
                if ('${g['description'] ?? ''}'.isNotEmpty) ...[const SizedBox(height: 8), Text('${g['description']}'.replaceAll(RegExp(r'<[^>]*>'), ''), maxLines: 8, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13, color: p2gTextLight))],
              ]),
              card([
                Text(_variations.isEmpty ? 'Quantité' : 'Variantes', style: const TextStyle(fontWeight: FontWeight.w800, color: p2gText)),
                if (_variations.isEmpty) _stepper(_qty, (v) => setState(() => _qty = v), min: 1),
                for (final v in _variations)
                  Row(children: [
                    ClipRRect(borderRadius: BorderRadius.circular(8), child: _img('${v['image'] ?? ''}', w: 46, h: 46)),
                    const SizedBox(width: 10),
                    Expanded(child: Text(_label(v), style: const TextStyle(fontSize: 13))),
                    _stepper(_varQty[asNum(v['id']).toInt()] ?? 0, (q) => setState(() => _varQty[asNum(v['id']).toInt()] = q), max: asNum(v['stock']).toInt()),
                  ]),
              ]),
              card([
                const Text('Expédition', style: TextStyle(fontWeight: FontWeight.w800, color: p2gText)),
                const SizedBox(height: 6),
                Wrap(spacing: 8, children: [
                  for (final m in _modes)
                    ChoiceChip(label: Text('${m == 'avion' ? '✈️ Avion' : '🚢 Bateau'} · ${fcfa(asNum(g['prix_expedition_$m']))}'), selected: (_shipping ?? _modes.first) == m, onSelected: (_) => setState(() => _shipping = m)),
                ]),
              ]),
            ]),
      bottomNavigationBar: g == null
          ? null
          : Material(
              color: Colors.white,
              elevation: 8,
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: FilledButton(
                  style: FilledButton.styleFrom(backgroundColor: p2gRed, padding: const EdgeInsets.symmetric(vertical: 14)),
                  onPressed: _busy || _totalQty <= 0 ? null : _join,
                  child: Text(_busy ? 'Patientez…' : 'Rejoindre et payer ${fcfa(_total)}'),
                ),
              ),
            ),
    );
  }
}

/// Lance le paiement Wave d'une participation puis attend la confirmation.
Future<void> payGroup(BuildContext context, int participantId) async {
  try {
    final r = await Api.instance.post('group_buy.php?action=pay', {'participant_id': participantId});
    final id = r['checkout_id']?.toString();
    final url = r['wave_launch_url']?.toString();
    if (id == null || url == null) throw Exception(r['error'] ?? 'Impossible de démarrer le paiement.');
    if (!context.mounted) return;
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => _GroupWaiting(participantId: participantId, checkoutId: id, url: url)));
  } catch (e) {
    if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))));
  }
}

class _GroupWaiting extends StatefulWidget {
  const _GroupWaiting({required this.participantId, required this.checkoutId, required this.url});
  final int participantId;
  final String checkoutId;
  final String url;

  @override
  State<_GroupWaiting> createState() => _GroupWaitingState();
}

class _GroupWaitingState extends State<_GroupWaiting> {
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
      final r = await Api.instance.get('group_buy.php', {'action': 'check_payment', 'checkout_id': widget.checkoutId, 'participant_id': '${widget.participantId}'});
      if (r['payment_status'] == 'succeeded') {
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
            Text(_done ? 'Paiement confirmé !' : (_stopped ? 'Paiement non reçu' : 'En attente du paiement…'), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: p2gText)),
            const SizedBox(height: 20),
            if (!_done) OutlinedButton(onPressed: _open, child: const Text('Rouvrir Wave')),
            FilledButton(style: FilledButton.styleFrom(backgroundColor: p2gRed), onPressed: () => Navigator.of(context).pop(), child: const Text('Retour')),
          ]),
        ),
      ),
    );
  }
}
