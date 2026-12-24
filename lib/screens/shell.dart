import 'package:material_ui/material_ui.dart';

import '../state.dart';
import '../ui.dart';
import 'cart.dart';
import 'categories.dart';
import 'home.dart';
import 'messages.dart';
import 'search.dart';
import 'soon.dart';

/// Barre de navigation du bas, comme l'ancienne application : Accueil, Catégories, Recherche, Panier, Packs, Messages.
class Shell extends StatefulWidget {
  const Shell({super.key});

  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  int _tab = 0;

  @override
  void initState() {
    super.initState();
    shellTab.addListener(_fromGlobal);
  }

  @override
  void dispose() {
    shellTab.removeListener(_fromGlobal);
    super.dispose();
  }

  void _fromGlobal() {
    if (mounted && shellTab.value != _tab) setState(() => _tab = shellTab.value);
  }

  void _go(int i) {
    shellTab.value = i;
    setState(() => _tab = i);
  }

  @override
  Widget build(BuildContext context) {
    final pages = <Widget>[
      HomeScreen(onGoTab: _go),
      const CategoriesScreen(),
      const SearchScreen(),
      CartScreen(onGoHome: () => _go(0)),
      const SoonScreen(title: 'Packs PME', icon: Icons.inventory_2_outlined),
      if (_tab == 5) const MessagesScreen(back: false, key: ValueKey('msg-on')) else const SizedBox.shrink(),
    ];
    return Scaffold(
      body: IndexedStack(index: _tab, children: pages),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _tab,
        onTap: _go,
        type: BottomNavigationBarType.fixed,
        backgroundColor: Colors.white,
        selectedItemColor: p2gRed,
        unselectedItemColor: const Color(0xFFB2BEC3),
        selectedFontSize: 11,
        unselectedFontSize: 11,
        items: [
          BottomNavigationBarItem(icon: Icon(Icons.home_outlined, size: 28), activeIcon: Icon(Icons.home, size: 28), label: 'Accueil'),
          BottomNavigationBarItem(icon: Icon(Icons.grid_view, size: 26), label: 'Catégories'),
          BottomNavigationBarItem(icon: Icon(Icons.search, size: 28), label: 'Recherche'),
          BottomNavigationBarItem(icon: _CartIcon(), label: 'Panier'),
          BottomNavigationBarItem(icon: Icon(Icons.inventory_2_outlined, size: 26), label: 'Packs'),
          BottomNavigationBarItem(icon: Icon(Icons.chat_bubble_outline, size: 26), label: 'Messages'),
        ],
      ),
    );
  }
}

class _CartIcon extends StatelessWidget {
  const _CartIcon();

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Cart.instance,
      builder: (context, _) {
        final n = Cart.instance.count;
        return Stack(clipBehavior: Clip.none, children: [
          const Icon(Icons.shopping_cart_outlined, size: 28),
          if (n > 0)
            Positioned(
              right: -8,
              top: -4,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                decoration: BoxDecoration(color: p2gRed, borderRadius: BorderRadius.circular(9)),
                child: Text(n > 99 ? '99+' : '$n', style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w800)),
              ),
            ),
        ]);
      },
    );
  }
}
