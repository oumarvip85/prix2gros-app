import 'package:material_ui/material_ui.dart';

import '../ui.dart';
import 'list.dart';

class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final _ctl = TextEditingController();

  @override
  void dispose() {
    _ctl.dispose();
    super.dispose();
  }

  void _go(String q) {
    final t = q.trim();
    if (t.isEmpty) return;
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => ProductListScreen(query: t, title: 'Résultats pour "$t"')));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: p2gBg,
      appBar: redBar('Recherche'),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: TextField(
          controller: _ctl,
          autofocus: false,
          textInputAction: TextInputAction.search,
          onSubmitted: _go,
          decoration: InputDecoration(
            hintText: 'Rechercher un produit',
            prefixIcon: const Icon(Icons.search),
            suffixIcon: IconButton(icon: const Icon(Icons.arrow_forward, color: p2gRed), onPressed: () => _go(_ctl.text)),
            filled: true,
            fillColor: Colors.white,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: BorderSide.none),
          ),
        ),
      ),
    );
  }
}
