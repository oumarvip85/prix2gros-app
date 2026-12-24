import 'package:material_ui/material_ui.dart';

import '../state.dart';
import '../ui.dart';
import 'auth.dart';
import 'orders.dart';

/// Icône profil : ouvre la connexion, ou un petit menu de compte si on est connecté.
Future<void> openAccount(BuildContext context) async {
  final s = Session.instance;
  if (!s.isLoggedIn) {
    await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => const AuthScreen()));
    return;
  }
  final u = s.user ?? {};
  await showModalBottomSheet<void>(
    context: context,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
    builder: (c) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const CircleAvatar(radius: 24, backgroundColor: p2gRed, child: Icon(Icons.person, color: Colors.white)),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(s.name.isEmpty ? 'Mon compte' : s.name, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: p2gText)),
                if ((u['email'] ?? '').toString().isNotEmpty) Text(u['email'].toString(), style: const TextStyle(fontSize: 12, color: p2gTextLight)),
                if ((u['telephone'] ?? '').toString().isNotEmpty) Text(u['telephone'].toString(), style: const TextStyle(fontSize: 12, color: p2gTextLight)),
              ]),
            ),
          ]),
          const SizedBox(height: 16),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.receipt_long_outlined, color: p2gText),
            title: const Text('Mes commandes', style: TextStyle(fontWeight: FontWeight.w700, color: p2gText)),
            trailing: const Icon(Icons.chevron_right),
            onTap: () {
              Navigator.pop(c);
              Navigator.of(context).push(MaterialPageRoute(builder: (_) => const MyOrdersScreen()));
            },
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.logout, color: Color(0xFFD63031)),
            title: const Text('Se déconnecter', style: TextStyle(color: Color(0xFFD63031), fontWeight: FontWeight.w700)),
            onTap: () async {
              Navigator.pop(c);
              await s.logout();
            },
          ),
        ]),
      ),
    ),
  );
}
