import 'package:material_ui/material_ui.dart';

import '../api.dart';
import '../ui.dart';
import 'product.dart';

/// Liste de produits paginée (accueil, catégorie ou résultats de recherche).
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _scroll = ScrollController();
  final _searchCtl = TextEditingController();
  final List<Product> _items = [];
  List<String> _cats = [];
  String? _cat;
  String _query = '';
  int _page = 0;
  int _totalPages = 1;
  bool _loading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      if (_scroll.position.pixels > _scroll.position.maxScrollExtent - 600) _more();
    });
    _reload();
    Api.instance.categories().then((c) {
      if (mounted) setState(() => _cats = c);
    }).catchError((_) {});
  }

  @override
  void dispose() {
    _scroll.dispose();
    _searchCtl.dispose();
    super.dispose();
  }

  Future<void> _reload() async {
    setState(() {
      _items.clear();
      _page = 0;
      _totalPages = 1;
      _error = null;
    });
    await _more();
  }

  Future<void> _more() async {
    if (_loading) return;
    if (_query.isNotEmpty) {
      if (_page > 0) return; // la recherche renvoie tout d'un coup
    } else if (_page >= _totalPages) {
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      if (_query.isNotEmpty) {
        final r = await Api.instance.search(_query);
        _items.addAll(r);
        _page = 1;
        _totalPages = 1;
      } else {
        final r = await Api.instance.products(page: _page + 1, categorie: _cat);
        _items.addAll(r.items);
        _page = r.page;
        _totalPages = r.totalPages;
      }
    } catch (e) {
      _error = e.toString().replaceFirst('Exception: ', '');
    }
    if (mounted) setState(() => _loading = false);
  }

  void _submitSearch(String q) {
    _query = q.trim();
    _cat = null;
    _reload();
  }

  void _pickCat(String? c) {
    _searchCtl.clear();
    _query = '';
    _cat = c;
    _reload();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 12,
        title: TextField(
          controller: _searchCtl,
          textInputAction: TextInputAction.search,
          onSubmitted: _submitSearch,
          decoration: InputDecoration(
            hintText: 'Rechercher un produit',
            prefixIcon: const Icon(Icons.search),
            suffixIcon: _query.isEmpty
                ? null
                : IconButton(icon: const Icon(Icons.close), onPressed: () => _pickCat(null)),
            filled: true,
            isDense: true,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: BorderSide.none),
          ),
        ),
      ),
      body: Column(
        children: [
          if (_cats.isNotEmpty)
            SizedBox(
              height: 48,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                children: [
                  _chip('Tout', _cat == null && _query.isEmpty, () => _pickCat(null)),
                  for (final c in _cats) _chip(c, _cat == c, () => _pickCat(c)),
                ],
              ),
            ),
          Expanded(child: _body()),
        ],
      ),
    );
  }

  Widget _chip(String label, bool selected, VoidCallback onTap) => Padding(
        padding: const EdgeInsets.only(right: 6),
        child: ChoiceChip(label: Text(label), selected: selected, onSelected: (_) => onTap()),
      );

  Widget _body() {
    if (_items.isEmpty && _loading) return const Center(child: CircularProgressIndicator());
    if (_items.isEmpty && _error != null) {
      return Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(_error!),
          const SizedBox(height: 8),
          FilledButton(onPressed: _reload, child: const Text('Réessayer')),
        ]),
      );
    }
    if (_items.isEmpty) return const Center(child: Text('Aucun produit trouvé.'));
    return RefreshIndicator(
      onRefresh: _reload,
      child: CustomScrollView(
        controller: _scroll,
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.all(8),
            sliver: SliverGrid(
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                mainAxisSpacing: 8,
                crossAxisSpacing: 8,
                childAspectRatio: 0.66,
              ),
              delegate: SliverChildBuilderDelegate(
                (c, i) => ProductCard(
                  p: _items[i],
                  onTap: () => Navigator.of(c).push(MaterialPageRoute(builder: (_) => ProductScreen(id: _items[i].id))),
                ),
                childCount: _items.length,
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Center(
                child: _loading
                    ? const CircularProgressIndicator()
                    : _error != null
                        ? TextButton(onPressed: _more, child: Text('$_error. Réessayer'))
                        : const SizedBox.shrink(),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
