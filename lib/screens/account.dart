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
      backgroundColor: const Color(0xFFF4F5F7),
      appBar: redBar('Mon espace', back: true),
      body: ListView(padding: EdgeInsets.zero, children: [
        // En-tête et raccourcis posés à cheval sur le dégradé.
        Stack(children: [
          Container(
            height: 176,
            decoration: const BoxDecoration(
              gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [p2gRed, Color(0xFFFF6A2B), Color(0xFFFF9A3D)]),
              borderRadius: BorderRadius.vertical(bottom: Radius.circular(28)),
            ),
          ),
          const Positioned(right: -30, top: -40, child: _Bubble(150)),
          const Positioned(right: 70, top: 80, child: _Bubble(54)),
          Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 18),
              child: Row(children: [
                Container(
                  width: 68,
                  height: 68,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: Colors.white, shape: BoxShape.circle, border: Border.all(color: const Color(0x66FFFFFF), width: 4)),
                  child: Text(name.substring(0, 1).toUpperCase(), style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w900, color: p2gRed)),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const Text('Bonjour 👋', style: TextStyle(fontSize: 13, color: Colors.white)),
                    Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: Colors.white)),
                    if (email.isNotEmpty) Text(email, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, color: Colors.white)),
                    if (tel.isNotEmpty) Text(tel, style: const TextStyle(fontSize: 12, color: Colors.white)),
                  ]),
                ),
              ]),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: _panel(
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  child: Row(children: [
                    _quick(Icons.favorite_rounded, 'Favoris', const Color(0xFFE84393), () => _open(context, const FavoritesScreen())),
                    _quick(Icons.notifications_rounded, 'Alertes', const Color(0xFFF39C12), () => _open(context, const NotificationsScreen())),
                    _quick(Icons.chat_bubble_rounded, 'Messages', const Color(0xFF0984E3), () => _open(context, const MessagesScreen(back: true))),
                    _quick(Icons.history_rounded, 'Historique', const Color(0xFF6C5CE7), () => _open(context, const HistoryScreen())),
                  ]),
                ),
              ),
            ),
          ]),
        ]),
        _title('Mes achats'),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Column(children: [
            Row(children: [
              _tile(Icons.local_shipping_rounded, 'Mes commandes', 'Suivre mes colis', const [Color(0xFFF42906), Color(0xFFFF7A45)], () => _open(context, const MyOrdersScreen())),
              const SizedBox(width: 12),
              _tile(Icons.calendar_month_rounded, 'Plans échelonnés', 'Payer en plusieurs fois', const [Color(0xFF0B8F6A), Color(0xFF2BC48A)], () => _open(context, const LayawayListScreen())),
            ]),
            const SizedBox(height: 12),
            Row(children: [
              _tile(Icons.groups_rounded, 'Achats groupés', 'Mes participations', const [Color(0xFF5B4BD6), Color(0xFF8E7CFF)], () => _open(context, const MyGroupsScreen())),
              const SizedBox(width: 12),
              _tile(Icons.inventory_2_rounded, 'Mes packs', 'Packs commandés', const [Color(0xFF0769B5), Color(0xFF2FA8E8)], () => _open(context, const MyPacksScreen())),
            ]),
          ]),
        ),
        const SizedBox(height: 14),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Material(
            color: const Color(0xFF2D3436),
            borderRadius: BorderRadius.circular(18),
            clipBehavior: Clip.antiAlias,
            child: ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              leading: const Icon(Icons.card_giftcard_rounded, size: 34, color: Color(0xFFFFC048)),
              title: const Text('Parrainage & gains', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
              subtitle: const Text('Invitez vos proches', style: TextStyle(color: Color(0xFFCFD4D6), fontSize: 12)),
              trailing: const Icon(Icons.arrow_forward_rounded, color: Color(0xFFFFC048)),
              onTap: () => _open(context, const ReferralScreen()),
            ),
          ),
        ),
        _title('Paramètres et aide'),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: _panel(Column(children: [
            _item(Icons.location_on_rounded, 'Mes adresses', const Color(0xFF00A383), () => _open(context, const AddressesScreen())),
            _item(Icons.headset_mic_rounded, 'Contacter le support', const Color(0xFF0984E3), () => _open(context, const ContactScreen())),
            _item(Icons.info_rounded, 'À propos de Prix2Gros', const Color(0xFF6C5CE7), () => showDialog<void>(context: context, builder: (c) => AlertDialog(title: Image.asset('assets/logo/stacked.png', height: 90, semanticLabel: 'Prix2Gros'), content: const Text('Achat en gros directement depuis la Chine.'), actions: [TextButton(onPressed: () => Navigator.pop(c), child: const Text('OK'))]))),
          ])),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 18, 16, 28),
          child: OutlinedButton.icon(
            style: OutlinedButton.styleFrom(foregroundColor: const Color(0xFFD63031), side: const BorderSide(color: Color(0xFFD63031)), padding: const EdgeInsets.symmetric(vertical: 13), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
            onPressed: () => _logout(context),
            icon: const Icon(Icons.logout_rounded, size: 20),
            label: const Text('Se déconnecter'),
          ),
        ),
      ]),
    );
  }

  Widget _title(String t) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 22, 20, 10),
        child: Text(t, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: p2gText)),
      );

  Widget _panel(Widget child) => DecoratedBox(
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(18), boxShadow: const [BoxShadow(color: Color(0x14000000), blurRadius: 14, offset: Offset(0, 6))]),
        child: Material(color: Colors.white, borderRadius: BorderRadius.circular(18), clipBehavior: Clip.antiAlias, child: child),
      );

  Widget _icon(IconData icon, Color color) => Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(14)),
        child: Icon(icon, size: 22, color: color),
      );

  Widget _quick(IconData icon, String label, Color color, VoidCallback onTap) => Expanded(
        child: InkWell(
          onTap: onTap,
          child: Column(children: [
            _icon(icon, color),
            const SizedBox(height: 6),
            Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: p2gText)),
          ]),
        ),
      );

  Widget _tile(IconData icon, String label, String hint, List<Color> colors, VoidCallback onTap) => Expanded(
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: colors),
            borderRadius: BorderRadius.circular(18),
            boxShadow: [BoxShadow(color: colors.first.withValues(alpha: 0.28), blurRadius: 10, offset: const Offset(0, 5))],
          ),
          child: Material(
            color: Colors.transparent,
            borderRadius: BorderRadius.circular(18),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onTap,
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Container(padding: const EdgeInsets.all(9), decoration: BoxDecoration(color: const Color(0x33FFFFFF), borderRadius: BorderRadius.circular(12)), child: Icon(icon, size: 26, color: Colors.white)),
                  const SizedBox(height: 16),
                  Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: Colors.white)),
                  const SizedBox(height: 2),
                  Text(hint, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11, color: Colors.white)),
                ]),
              ),
            ),
          ),
        ),
      );

  Widget _item(IconData icon, String label, Color color, VoidCallback onTap) => ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
        leading: _icon(icon, color),
        title: Text(label, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: p2gText)),
        trailing: const Icon(Icons.chevron_right_rounded, color: p2gTextLight),
        onTap: onTap,
      );
}

class _Bubble extends StatelessWidget {
  const _Bubble(this.size);
  final double size;

  @override
  Widget build(BuildContext context) => Container(width: size, height: size, decoration: const BoxDecoration(color: Color(0x1FFFFFFF), shape: BoxShape.circle));
}
