import 'package:material_ui/material_ui.dart';

import '../ui.dart';
import 'categories.dart';
import 'home.dart';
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
  Widget build(BuildContext context) {
    final pages = <Widget>[
      HomeScreen(onGoTab: (i) => setState(() => _tab = i)),
      const CategoriesScreen(),
      const SearchScreen(),
      const SoonScreen(title: 'Panier', icon: Icons.shopping_cart_outlined),
      const SoonScreen(title: 'Packs PME', icon: Icons.inventory_2_outlined),
      const SoonScreen(title: 'Messages', icon: Icons.chat_bubble_outline),
    ];
    return Scaffold(
      body: IndexedStack(index: _tab, children: pages),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _tab,
        onTap: (i) => setState(() => _tab = i),
        type: BottomNavigationBarType.fixed,
        backgroundColor: Colors.white,
        selectedItemColor: p2gRed,
        unselectedItemColor: const Color(0xFFB2BEC3),
        selectedFontSize: 11,
        unselectedFontSize: 11,
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.home_outlined, size: 28), activeIcon: Icon(Icons.home, size: 28), label: 'Accueil'),
          BottomNavigationBarItem(icon: Icon(Icons.grid_view, size: 26), label: 'Catégories'),
          BottomNavigationBarItem(icon: Icon(Icons.search, size: 28), label: 'Recherche'),
          BottomNavigationBarItem(icon: Icon(Icons.shopping_cart_outlined, size: 28), label: 'Panier'),
          BottomNavigationBarItem(icon: Icon(Icons.inventory_2_outlined, size: 26), label: 'Packs'),
          BottomNavigationBarItem(icon: Icon(Icons.chat_bubble_outline, size: 26), label: 'Messages'),
        ],
      ),
    );
  }
}
