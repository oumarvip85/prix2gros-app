import 'package:material_ui/material_ui.dart';

import '../api.dart';
import '../ui.dart';
import 'product.dart';

/// Liste de produits d'une catégorie (pagination) ou résultats d'une recherche.
class ProductListScreen extends StatefulWidget {
  const ProductListScreen({super.key, this.categorie, this.query, this.results, required this.title});
  final String? categorie;
  final String? query;
  final String title;

  /// Résultats déjà obtenus (recherche par photo).
  final List<Product>? results;

  @override
  State<ProductListScreen> createState() => _ProductListScreenState();
}

class _ProductListScreenState extends State<ProductListScreen> {
  final _scroll = ScrollController();
  final List<Product> _items = [];
  int _page = 0;
  int _totalPages = 1;
  bool _loading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      if (_scroll.position.pixels > _scroll.position.maxScrollExtent - 800) _more();
    });
    final r = widget.results;
    if (r != null) {
      _items.addAll(r);
      _page = 1;
      return;
    }
    _more();
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _more() async {
    if (_loading || widget.results != null) return;
    final isSearch = widget.query != null;
    if (isSearch ? _page > 0 : _page >= _totalPages) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      if (isSearch) {
        _items.addAll(await Api.instance.search(widget.query!));
        _page = 1;
      } else {
        final r = await Api.instance.products(page: _page + 1, categorie: widget.categorie);
        _items.addAll(r.items);
        _page = r.page;
        _totalPages = r.totalPages;
      }
    } catch (e) {
      _error = e.toString().replaceFirst('Exception: ', '');
    }
    if (mounted) setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: p2gBg,
      appBar: AppBar(backgroundColor: p2gRed, foregroundColor: Colors.white, title: Text(widget.title, style: const TextStyle(fontWeight: FontWeight.w700, color: Colors.white))),
      body: _items.isEmpty
          ? Center(
              child: _loading
                  ? const CircularProgressIndicator(color: p2gRed)
                  : _error != null
                      ? Column(mainAxisSize: MainAxisSize.min, children: [
                          Text(_error!),
                          const SizedBox(height: 8),
                          FilledButton(style: FilledButton.styleFrom(backgroundColor: p2gRed), onPressed: _more, child: const Text('Réessayer')),
                        ])
                      : const Text('Aucun produit trouvé.'),
            )
          : CustomScrollView(
              controller: _scroll,
              slivers: [
                SliverGrid(
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 2, mainAxisSpacing: 2, crossAxisSpacing: 2, childAspectRatio: 0.72),
                  delegate: SliverChildBuilderDelegate(
                    (c, i) => ProductCard(p: _items[i], onTap: () => Navigator.of(c).push(MaterialPageRoute(builder: (_) => ProductScreen(id: _items[i].id, title: _items[i].nom)))),
                    childCount: _items.length,
                  ),
                ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Center(
                      child: _loading
                          ? const CircularProgressIndicator(color: p2gRed)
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
