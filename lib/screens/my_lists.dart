import 'package:material_ui/material_ui.dart';

import '../api.dart';
import '../ui.dart';
import 'arrival.dart';
import 'common.dart';
import 'group_buy.dart';
import 'layaway.dart';
import 'packs.dart';
import 'product.dart';

List<Map> _maps(Object? v) => (v is List ? v : const []).whereType<Map>().toList();

const _status = {
  'pending': 'En attente',
  'en_attente': 'En attente',
  'confirmed': 'Confirmée',
  'payée': 'Payée',
  'payee': 'Payée',
  'paid': 'Payée',
  'shipped': 'Expédiée',
  'delivered': 'Livrée',
  'cancelled': 'Annulée',
};

String _label(dynamic s) => _status['${s ?? ''}'.toLowerCase()] ?? '${s ?? '—'}';

bool _unpaid(Object? s) => const ['', 'null', 'pending', 'en_attente'].contains('$s'.toLowerCase().trim());

class MyPacksScreen extends StatelessWidget {
  const MyPacksScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return LoadPage<List<Map>>(
      title: 'Mes packs',
      load: () async => _maps((await Api.instance.get('packs_order.php', {'list': '1', 'offset': '0', 'limit': '50'}))['data']),
      build: (context, list, _) => [
        if (list.isEmpty) emptyState(Icons.inventory_2_outlined, 'Aucune commande de pack', 'Vos commandes de packs apparaîtront ici.'),
        for (final o in list)
          card(onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => PackOrderScreen(id: asNum(o['id']).toInt()))), [
            Text('Commande Pack #${o['id']}', style: const TextStyle(fontWeight: FontWeight.w800, color: p2gText)),
            const SizedBox(height: 6),
            kv('Date', frDate(o['created_at'])),
            kv('Statut', _label(o['statut'])),
            kv('Total', fcfa(asNum(o['total'])), color: p2gRed),
            const SizedBox(height: 8),
            // Les packs sont toujours expédiés par bateau. Le délai ne court qu'une fois payé.
            if (!_unpaid(o['statut'])) ArrivalCard(compact: true, status: o['statut_commande'], start: o['paid_at'] ?? o['created_at'], real: o['date_arrivee_colis'], method: 'bateau'),
          ]),
      ],
    );
  }
}

class PackOrderScreen extends StatelessWidget {
  const PackOrderScreen({super.key, required this.id});
  final int id;

  @override
  Widget build(BuildContext context) {
    return LoadPage<Map>(
      title: 'Commande pack',
      load: () async => (await Api.instance.get('packs_order.php', {'id': '$id'}))['commande'] as Map,
      build: (context, o, _) => [
        card([
          kv('Référence', '#PACK-${id.toString().padLeft(6, '0')}'),
          kv('Date commande', frDate(o['created_at'])),
          kv('Statut', _label(o['statut'])),
          kv('Client', '${o['nom_client'] ?? '—'}'),
          kv('Téléphone', '${o['telephone'] ?? '—'}'),
          kv('Adresse', '${o['adresse'] ?? '—'}'),
        ]),
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: _unpaid(o['statut'])
              ? card([const Text("Le délai d'arrivée sera calculé après confirmation du paiement.", style: TextStyle(color: p2gTextLight))])
              : ArrivalCard(status: o['statut_commande'], start: o['paid_at'] ?? o['created_at'], real: o['date_arrivee_colis'], method: 'bateau'),
        ),
        for (final i in _maps(o['items']))
          card(onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => PackDetailScreen(id: asNum(i['pack_id']).toInt()))), [
            Row(children: [
              ClipRRect(borderRadius: BorderRadius.circular(10), child: SizedBox(width: 84, height: 84, child: ProductImage(url: i['image_url']?.toString()))),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${i['nom']}', maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, color: p2gText)),
                  const SizedBox(height: 6),
                  Text('Quantité : ${asNum(i['quantite']).toInt()}', style: const TextStyle(fontSize: 13, color: p2gTextLight)),
                  const SizedBox(height: 2),
                  Text(fcfa(asNum(i['total'])), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: p2gRed)),
                ]),
              ),
            ]),
          ]),
        card([kv('Total', fcfa(asNum(o['total'])), color: p2gRed)]),
      ],
      bottom: (o) => _unpaid(o['statut']) ? PackPayButton(id: id, total: asNum(o['total'])) : null,
    );
  }
}

class MyGroupsScreen extends StatelessWidget {
  const MyGroupsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return LoadPage<List<Map>>(
      title: 'Mes achats groupés',
      load: () async => _maps((await Api.instance.get('group_buy.php', {'action': 'my_participations'}))['participations']),
      build: (context, list, reload) => [
        if (list.isEmpty) emptyState(Icons.people_outline, 'Aucune participation', 'Vos participations aux achats groupés apparaîtront ici.'),
        for (final p in list)
          card([
            Text('${p['produit_nom'] ?? 'Produit'}', style: const TextStyle(fontWeight: FontWeight.w800, color: p2gText)),
            Text('GROUPE-${p['participant_id']}', style: const TextStyle(fontSize: 11, color: p2gTextLight)),
            const SizedBox(height: 6),
            kv('Statut', p['est_paye'] == true || p['est_paye'] == 1 ? 'Payé' : 'En attente'),
            kv('Quantité', '×${p['quantite']}'),
            kv('Expédition', p['shipping_method'] == 'avion' ? '✈️ Avion' : '🚢 Bateau'),
            kv('Montant', fcfa(asNum(p['montant_a_payer'])), color: p2gRed),
            kv('Groupe', '${p['quantite_actuelle']}/${p['objectif_participants']} participants'),
            if (!(p['est_paye'] == true || p['est_paye'] == 1) && (DateTime.tryParse('${p['date_fin']}')?.isAfter(DateTime.now()) ?? true))
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  style: FilledButton.styleFrom(backgroundColor: const Color(0xFF1B9EFF)),
                  onPressed: () async {
                    await payGroup(context, asNum(p['participant_id']).toInt());
                    await reload();
                  },
                  child: const Text('Payer via Wave'),
                ),
              ),
          ]),
      ],
    );
  }
}

class NotificationsScreen extends StatelessWidget {
  const NotificationsScreen({super.key});

  void _tap(BuildContext context, String url) {
    final product = RegExp(r'produit/(\d+)', caseSensitive: false).firstMatch(url);
    final plan = RegExp(r'layaway(?:_plan)?/(\d+)', caseSensitive: false).firstMatch(url);
    if (product != null) {
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => ProductScreen(id: int.parse(product.group(1)!), title: 'Produit')));
    } else if (plan != null) {
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => LayawayDetailScreen(planId: int.parse(plan.group(1)!))));
    }
  }

  @override
  Widget build(BuildContext context) {
    return LoadPage<List<Map>>(
      title: 'Notifications',
      load: () async {
        final r = await Api.instance.get('user_notifications.php', {'offset': '0', 'limit': '50'});
        if (asNum(r['unread_count']) > 0) {
          try {
            await Api.instance.post('user_notifications.php', {'action': 'mark_read'});
          } catch (_) {}
        }
        return _maps(r['data']);
      },
      build: (context, list, _) => [
        if (list.isEmpty) emptyState(Icons.notifications_none, 'Aucune notification', 'Vos notifications apparaîtront ici.'),
        for (final n in list)
          card(onTap: () => _tap(context, '${n['url'] ?? ''}'), color: asNum(n['is_read'] == true ? 1 : n['is_read']) == 1 ? Colors.white : const Color(0xFFFFF3F0), [
            Text('${n['titre'] ?? ''}', style: const TextStyle(fontWeight: FontWeight.w800, color: p2gText)),
            const SizedBox(height: 4),
            Text('${n['message'] ?? ''}', style: const TextStyle(fontSize: 13, color: p2gTextLight)),
            const SizedBox(height: 4),
            Text(frDate(n['created_at']), style: const TextStyle(fontSize: 11, color: p2gTextLight)),
          ]),
      ],
    );
  }
}
