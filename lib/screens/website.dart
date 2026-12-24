import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../api.dart';
import '../ui.dart';
import 'common.dart';
import 'product.dart';

/// Rubriques de « Mon compte » reprises du site web.
List<Map> _maps(Object? v) => (v is List ? v : const []).whereType<Map>().toList();

void _snack(BuildContext context, String m) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

class HistoryScreen extends StatelessWidget {
  const HistoryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return LoadPage<List<Map>>(
      title: 'Historique',
      load: () async => _maps((await Api.instance.get('account.php', {'action': 'history'}))['data']),
      build: (context, list, _) => [
        if (list.isEmpty) emptyState(Icons.history, 'Aucun historique', 'Les produits que vous consultez apparaîtront ici.'),
        for (final p in list)
          card(onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => ProductScreen(id: asNum(p['id']).toInt(), title: '${p['nom']}'))), [
            Row(children: [
              SizedBox(width: 64, height: 64, child: ClipRRect(borderRadius: BorderRadius.circular(10), child: ProductImage(url: p['image_url']?.toString()))),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${p['nom']}', maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: p2gText)),
                  Text(fcfa(asNum(p['prix'])), style: const TextStyle(fontWeight: FontWeight.w800, color: p2gRed)),
                  Text('Vu le ${frDate(p['date_vue'])}', style: const TextStyle(fontSize: 11, color: p2gTextLight)),
                ]),
              ),
            ]),
          ]),
      ],
    );
  }
}

class AddressesScreen extends StatelessWidget {
  const AddressesScreen({super.key});

  Future<void> _add(BuildContext context, Future<void> Function() reload) async {
    const fields = {'nom': 'Nom *', 'telephone': 'Téléphone', 'adresse': 'Adresse *', 'ville': 'Ville *', 'pays': 'Pays *'};
    final values = <String, String>{'pays': "Côte d'Ivoire"};
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Nouvelle adresse'),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            for (final f in fields.entries) TextFormField(initialValue: values[f.key], decoration: InputDecoration(labelText: f.value), onChanged: (v) => values[f.key] = v),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Annuler')),
          TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Enregistrer')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await Api.instance.post('account.php?action=address_add', values);
      await reload();
    } catch (e) {
      if (context.mounted) _snack(context, e.toString().replaceFirst('Exception: ', ''));
    }
  }

  @override
  Widget build(BuildContext context) {
    return LoadPage<List<Map>>(
      title: 'Mes adresses',
      load: () async => _maps((await Api.instance.get('account.php', {'action': 'addresses'}))['data']),
      build: (context, list, reload) => [
        FilledButton.icon(style: FilledButton.styleFrom(backgroundColor: p2gRed), onPressed: () => _add(context, reload), icon: const Icon(Icons.add), label: const Text('Ajouter une adresse')),
        const SizedBox(height: 14),
        if (list.isEmpty) emptyState(Icons.location_on_outlined, 'Aucune adresse', 'Enregistrez vos coordonnées de livraison.'),
        for (final a in list)
          card([
            Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${a['nom']}', style: const TextStyle(fontWeight: FontWeight.w800, color: p2gText)),
                  Text('${a['adresse']}, ${a['ville']}, ${a['pays']}', style: const TextStyle(fontSize: 13, color: p2gTextLight)),
                  Text('${a['telephone'] ?? ''}', style: const TextStyle(fontSize: 13, color: p2gTextLight)),
                ]),
              ),
              IconButton(
                icon: const Icon(Icons.delete_outline, color: p2gRed),
                onPressed: () async {
                  final ok = await showDialog<bool>(
                    context: context,
                    builder: (c) => AlertDialog(title: const Text('Supprimer cette adresse ?'), actions: [
                      TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Annuler')),
                      TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Supprimer')),
                    ]),
                  );
                  if (ok != true) return;
                  try {
                    await Api.instance.post('account.php?action=address_delete', {'id': asNum(a['id']).toInt()});
                    await reload();
                  } catch (_) {
                    if (context.mounted) _snack(context, 'Suppression impossible.');
                  }
                },
              ),
            ]),
          ]),
      ],
    );
  }
}

class ReferralScreen extends StatelessWidget {
  const ReferralScreen({super.key});

  Future<void> _web(BuildContext context, String page) async {
    var ok = false;
    try {
      ok = await launchUrl(Uri.parse('https://prix2gros.fr/$page'), mode: LaunchMode.externalApplication);
    } catch (_) {}
    if (!ok && context.mounted) _snack(context, "Impossible d'ouvrir le site.");
  }

  @override
  Widget build(BuildContext context) {
    return LoadPage<Map>(
      title: 'Parrainage & gains',
      load: () => Api.instance.get('account.php', {'action': 'referral'}),
      build: (context, d, _) {
        final code = '${d['code'] ?? ''}';
        final solde = asNum(d['solde']);
        final filleuls = _maps(d['filleuls']);
        final retraits = _maps(d['retraits']);
        return [
          card([kv('Solde disponible', fcfa(solde), color: p2gRed), kv('Mes filleuls', '${filleuls.length}')]),
          if (code.isNotEmpty)
            card([
              const Text('Mon code de parrainage (toucher pour copier)', style: TextStyle(fontSize: 12, color: p2gTextLight)),
              Text(code, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900, letterSpacing: 2, color: p2gText)),
            ], onTap: () async {
              await Clipboard.setData(ClipboardData(text: code));
              if (context.mounted) _snack(context, 'Code copié');
            }),
          if (solde >= 5000)
            FilledButton(style: FilledButton.styleFrom(backgroundColor: p2gRed), onPressed: () => _web(context, 'compte.php'), child: const Text('Encaisser 5 000 FCFA sur le site'))
          else
            card([Text('Encaissement à partir de 5 000 FCFA. Il vous manque ${fcfa(5000 - solde)}.', style: const TextStyle(color: p2gTextLight))]),
          TextButton(onPressed: () => _web(context, 'conditions-parrainage.php'), child: const Text('Conditions de parrainage')),
          if (filleuls.isNotEmpty)
            card([
              const Text('Mes filleuls', style: TextStyle(fontWeight: FontWeight.w800)),
              for (final f in filleuls) kv('${f['nom']}', frDate(f['date_inscription'])),
            ]),
          if (retraits.isNotEmpty)
            card([
              const Text('Mes retraits', style: TextStyle(fontWeight: FontWeight.w800)),
              for (final r in retraits) kv('${r['code_retrait']} · ${frDate(r['date_demande'])}', '${fcfa(asNum(r['montant']))} · ${r['statut']}'),
            ]),
        ];
      },
    );
  }
}
