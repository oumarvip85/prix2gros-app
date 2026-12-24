import 'package:material_ui/material_ui.dart';

import '../state.dart';
import '../ui.dart';
import 'auth.dart';
import 'contact.dart';
import 'favorites.dart';
import 'layaway.dart';
import 'messages.dart';
import 'my_lists.dart';
import 'orders.dart';
import 'website.dart';

/// Icône profil : connexion, ou espace client si on est connecté.
Future<void> openAccount(BuildContext context) async {
  if (!Session.instance.isLoggedIn) {
    final ok = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => const AuthScreen()));
    if (ok != true || !context.mounted || !Session.instance.isLoggedIn) return;
  }
  await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AccountScreen()));
}

/// Espace client, repris de l'écran Profil de l'ancienne application.
class AccountScreen extends StatelessWidget {
  const AccountScreen({super.key});

  void _open(BuildContext context, Widget page) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));

  Future<void> _logout(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Déconnexion'),
        content: const Text('Voulez-vous vous déconnecter ?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Annuler')),
          TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Déconnexion')),
        ],
      ),
    );
    if (ok != true) return;
    await Session.instance.logout();
    if (context.mounted) Navigator.of(context).popUntil((r) => r.isFirst);
  }

  @override
  Widget build(BuildContext context) {
    final s = Session.instance;
    final u = s.user ?? {};
    final email = (u['email'] ?? '').toString();
    final tel = (u['telephone'] ?? '').toString();
    final name = s.name.isEmpty ? 'Mon compte' : s.name;
    return Scaffold(
      backgroundColor: p2gBg,
      appBar: redBar('Mon compte', back: true),
      body: ListView(children: [
        Container(
          color: p2gRed,
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          child: Column(children: [
            CircleAvatar(radius: 38, backgroundColor: const Color(0x33FFFFFF), child: Text(name.substring(0, 1).toUpperCase(), style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w900, color: Colors.white))),
            const SizedBox(height: 10),
            Text(name, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: Colors.white)),
            if (email.isNotEmpty) Text(email, style: const TextStyle(fontSize: 13, color: Colors.white70)),
            if (tel.isNotEmpty) Text(tel, style: const TextStyle(fontSize: 13, color: Colors.white70)),
          ]),
        ),
        _section('MON COMPTE', [
          _item(Icons.receipt_long_outlined, 'Mes commandes', () => _open(context, const MyOrdersScreen())),
          _item(Icons.calendar_today_outlined, 'Mes plans échelonnés', () => _open(context, const LayawayListScreen())),
          _item(Icons.people_outline, 'Mes achats groupés', () => _open(context, const MyGroupsScreen())),
          _item(Icons.inventory_2_outlined, 'Mes packs', () => _open(context, const MyPacksScreen())),
          _item(Icons.favorite_border, 'Mes favoris', () => _open(context, const FavoritesScreen())),
          _item(Icons.notifications_none, 'Notifications', () => _open(context, const NotificationsScreen())),
          _item(Icons.chat_bubble_outline, 'Messages', () => _open(context, const MessagesScreen(back: true))),
          _item(Icons.location_on_outlined, 'Mes adresses', () => _open(context, const AddressesScreen())),
          _item(Icons.history, 'Historique', () => _open(context, const HistoryScreen())),
          _item(Icons.card_giftcard, 'Parrainage & gains', () => _open(context, const ReferralScreen())),
        ]),
        _section('APPLICATION', [
          _item(Icons.info_outline, 'À propos de Prix2Gros', () => showDialog<void>(context: context, builder: (c) => AlertDialog(title: const Text('Prix2Gros'), content: const Text('Achat en gros directement depuis la Chine.'), actions: [TextButton(onPressed: () => Navigator.pop(c), child: const Text('OK'))]))),
          _item(Icons.headset_mic_outlined, 'Contacter le support', () => _open(context, const ContactScreen())),
        ]),
        _section(null, [_item(Icons.logout, 'Se déconnecter', () => _logout(context), danger: true)]),
        const SizedBox(height: 24),
      ]),
    );
  }

  Widget _section(String? title, List<Widget> items) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 18, 16, 0),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (title != null) Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(title, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: p2gTextLight, letterSpacing: 1))),
          Material(color: Colors.white, borderRadius: BorderRadius.circular(14), clipBehavior: Clip.antiAlias, child: Column(children: items)),
        ]),
      );

  Widget _item(IconData icon, String label, VoidCallback onTap, {bool danger = false}) {
    final c = danger ? const Color(0xFFD63031) : p2gRed;
    return ListTile(
      leading: Container(width: 36, height: 36, decoration: BoxDecoration(color: const Color(0xFFFFF3F0), borderRadius: BorderRadius.circular(10)), child: Icon(icon, size: 20, color: c)),
      title: Text(label, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: danger ? c : p2gText)),
      trailing: danger ? null : const Icon(Icons.chevron_right, size: 18, color: p2gTextLight),
      onTap: onTap,
    );
  }
}
