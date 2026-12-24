import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../api.dart';
import 'account.dart';
import 'common.dart';
import 'flash.dart';
import 'group_buy.dart';
import 'my_lists.dart';
import 'website.dart';
import '../state.dart';
import '../ui.dart';
import 'product.dart';

/// Page d'accueil, reprise de l'ancienne application : bandeau, 3 raccourcis, sections horizontales, tous les produits.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.onGoTab});
  final void Function(int tab) onGoTab;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _scroll = ScrollController();
  List<HomeBanner> _banners = [];
  bool _updateShown = false;
  int _refresh = 0;
  List<Product> _promos = [];
  List<Product> _viewed = [];
  List<Product> _recent = [];
  final List<Product> _all = [];
  final Set<int> _seen = {};
  int _page = 0;
  int _totalPages = 1;
  bool _loading = false;
  bool _firstLoad = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      if (_scroll.position.pixels > _scroll.position.maxScrollExtent - 800) _more();
    });
    Session.instance.addListener(_loadLastViewed);
    _loadLastViewed();
    _loadCards();
    _reload();
  }

  ({String image, double prix})? _group;
  ({String image, double prix})? _pack;

  /// Images des cartes « Achats groupés » et « Packs PME ».
  Future<void> _loadCards() async {
    try {
      final l = (await Api.instance.get('group_buy.php', {'action': 'list'}))['groups'];
      if (l is List && l.isNotEmpty && mounted) {
        final m = l.first as Map;
        setState(() => _group = (image: '${m['image'] ?? ''}', prix: asNum(m['prix_groupe'])));
      }
    } catch (_) {}
    try {
      final l = (await Api.instance.get('packs_list.php'))['packs'];
      if (l is List && l.isNotEmpty && mounted) {
        final m = l.first as Map;
        setState(() => _pack = (image: '${m['image_url'] ?? ''}', prix: asNum(m['prix'])));
      }
    } catch (_) {}
  }

  Future<void> _loadLastViewed() async {
    if (!Session.instance.isLoggedIn) {
      lastViewed.value = null;
      return;
    }
    try {
      final l = (await Api.instance.get('account.php', {'action': 'history'}))['data'];
      if (l is List && l.isNotEmpty) {
        final m = l.first as Map;
        lastViewed.value = (image: '${m['image_url'] ?? ''}', prix: asNum(m['prix']));
      }
    } catch (_) {}
  }

  @override
  void dispose() {
    Session.instance.removeListener(_loadLastViewed);
    _scroll.dispose();
    super.dispose();
  }

  Future<T> _safe<T>(Future<T> f, T fallback) async {
    try {
      return await f;
    } catch (_) {
      return fallback;
    }
  }

  Future<void> _reload() async {
    unawaited(_loadConfig());
    setState(() {
      _refresh++;
      _all.clear();
      _seen.clear();
      _page = 0;
      _totalPages = 1;
      _error = null;
    });
    final api = Api.instance;
    final r = await Future.wait([
      _safe(api.banners(), <HomeBanner>[]),
      _safe(api.products(promo: true, limit: 12, tri: 'promo').then((p) => p.items), <Product>[]),
      _safe(api.products(tri: 'most_viewed', limit: 12).then((p) => p.items), <Product>[]),
      _safe(api.products(tri: 'recent', limit: 12).then((p) => p.items), <Product>[]),
    ]);
    if (!mounted) return;
    setState(() {
      _banners = r[0] as List<HomeBanner>;
      _promos = r[1] as List<Product>;
      _viewed = r[2] as List<Product>;
      _recent = r[3] as List<Product>;
      _firstLoad = false;
    });
    await _more();
  }

  Future<void> _more() async {
    if (_loading || _page >= _totalPages) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final r = await Api.instance.products(page: _page + 1, tri: 'aleatoire');
      for (final p in r.items) {
        if (_seen.add(p.id)) _all.add(p);
      }
      _page = r.page;
      _totalPages = r.totalPages;
    } catch (e) {
      _error = e.toString().replaceFirst('Exception: ', '');
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _loadConfig() async {
    final c = await _safe(Api.instance.config(), <String, String>{});
    if (!mounted || c.isEmpty) return;
    setState(() => remoteConfig = c);
    const build = int.fromEnvironment('BUILD');
    final min = int.tryParse(c['app_min_build'] ?? '') ?? 0;
    if (build == 0 || build >= min || _updateShown) return;
    _updateShown = true;
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => PopScope(
        canPop: false,
        child: AlertDialog(
          title: const Text('Mise à jour requise'),
          content: Text(c['app_message'] ?? ''),
          actions: [
            TextButton(onPressed: () => launchUrl(Uri.parse(c['app_url'] ?? ''), mode: LaunchMode.externalApplication), child: const Text('Mettre à jour')),
          ],
        ),
      ),
    );
  }

  Widget _annonce() {
    final link = remoteConfig['annonce_lien'] ?? '';
    return Material(
      color: p2gText,
      child: InkWell(
        onTap: link.startsWith('https://') ? () => launchUrl(Uri.parse(link), mode: LaunchMode.externalApplication) : null,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: Text(remoteConfig['annonce_texte'] ?? '', textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 13)),
        ),
      ),
    );
  }

  void _open(int id) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => ProductScreen(id: id)));

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: p2gBg,
      appBar: redBar('Prix2Gros', logo: true, actions: [
        IconButton(icon: const Icon(Icons.notifications_none, color: Colors.white, size: 28), onPressed: () {
          if (!Session.instance.isLoggedIn) {
            openAccount(context);
            return;
          }
          Navigator.of(context).push(MaterialPageRoute(builder: (_) => const NotificationsScreen()));
        }),
        IconButton(icon: const Icon(Icons.account_circle, color: Colors.white, size: 30), onPressed: () => openAccount(context)),
        const SizedBox(width: 6),
      ]),
      body: _firstLoad
          ? const Center(child: CircularProgressIndicator(color: p2gRed))
          : RefreshIndicator(
              color: p2gRed,
              onRefresh: _reload,
              child: CustomScrollView(
                controller: _scroll,
                slivers: [
                  if (remoteConfig['annonce_active'] == '1' && (remoteConfig['annonce_texte'] ?? '').isNotEmpty) SliverToBoxAdapter(child: _annonce()),
                  if (_banners.isNotEmpty) SliverToBoxAdapter(child: HeroSlider(banners: _banners, onOpen: _open)),
                  SliverToBoxAdapter(child: ListenableBuilder(listenable: lastViewed, builder: (_, _) => _features())),
                  SliverToBoxAdapter(child: FlashSection(key: ValueKey(_refresh), onOpen: _open)),
                  if (_promos.isNotEmpty) SliverToBoxAdapter(child: _section('🔥 Promotions', _promos, 155, mini: false, link: 'Voir tout →')),
                  if (_viewed.isNotEmpty) SliverToBoxAdapter(child: _section('🔥 Produits les plus visités', _viewed, 110)),
                  if (_recent.isNotEmpty) SliverToBoxAdapter(child: _section('🆕 Nouveaux produits', _recent, 110, link: 'Voir plus →')),
                  const SliverToBoxAdapter(
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(16, 12, 16, 8),
                      child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                        Text('🛒 Tous les produits', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: p2gText)),
                        Text('Ordre aléatoire', style: TextStyle(fontSize: 12, fontStyle: FontStyle.italic, color: p2gTextLight)),
                      ]),
                    ),
                  ),
                  SliverGrid(
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2,
                      mainAxisSpacing: 2,
                      crossAxisSpacing: 2,
                      childAspectRatio: 0.72,
                    ),
                    delegate: SliverChildBuilderDelegate(
                      (c, i) => ProductCard(p: _all[i], onTap: () => _open(_all[i].id)),
                      childCount: _all.length,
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
            ),
    );
  }

  Widget _features() {
    Widget card(({String image, double prix})? item, String asset, String label, VoidCallback onTap) => Expanded(
          child: Material(
            color: Colors.white,
            borderRadius: BorderRadius.circular(8),
            child: InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: onTap,
              child: Padding(
                padding: const EdgeInsets.all(7),
                child: Column(children: [
                  AspectRatio(
                    aspectRatio: 1,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: Stack(fit: StackFit.expand, children: [
                        if (item == null || item.image.isEmpty)
                          ColoredBox(color: const Color(0xFFF5F5F5), child: Padding(padding: const EdgeInsets.all(14), child: Image.asset(asset, fit: BoxFit.contain)))
                        else
                          ProductImage(url: item.image),
                        if (item != null && item.prix > 0)
                          Positioned(
                            left: 4,
                            right: 4,
                            bottom: 4,
                            child: Center(
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                decoration: BoxDecoration(color: const Color(0xEEFFFFFF), borderRadius: BorderRadius.circular(20)),
                                child: FittedBox(child: Text(fcfa(item.prix), style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: Color(0xFF222222)))),
                              ),
                            ),
                          ),
                      ]),
                    ),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    height: 20,
                    child: FittedBox(fit: BoxFit.scaleDown, child: Text(label, maxLines: 1, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Color(0xFF222222)))),
                  ),
                ]),
              ),
            ),
          ),
        );
    return Padding(
      padding: const EdgeInsets.all(12),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        card(lastViewed.value, 'assets/brand/historique.png', 'Historique', () {
          if (!Session.instance.isLoggedIn) {
            openAccount(context);
            return;
          }
          Navigator.of(context).push(MaterialPageRoute(builder: (_) => const HistoryScreen()));
        }),
        const SizedBox(width: 8),
        card(_group, 'assets/brand/achat_groupe.png', 'Achats groupés', () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const GroupListScreen()))),
        const SizedBox(width: 8),
        card(_pack, 'assets/brand/pack_pme.png', 'Packs PME', () => widget.onGoTab(4)),
      ]),
    );
  }


  Widget _section(String title, List<Product> items, double w, {bool mini = true, String? link}) => Container(
        color: Colors.white,
        margin: const EdgeInsets.only(top: 6),
        padding: const EdgeInsets.only(top: 14, bottom: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                Text(title, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: p2gText)),
                if (link != null) Text(link, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: p2gRed)),
              ]),
            ),
            const SizedBox(height: 10),
            SizedBox(
              height: mini ? 170 : 250,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 8),
                itemCount: items.length,
                separatorBuilder: (_, __) => const SizedBox(width: 2),
                itemBuilder: (c, i) => SizedBox(width: w, child: ProductCard(p: items[i], mini: mini, onTap: () => _open(items[i].id))),
              ),
            ),
          ],
        ),
      );
}

/// Bandeau défilant des bannières (changement automatique toutes les 4 secondes).
class HeroSlider extends StatefulWidget {
  const HeroSlider({super.key, required this.banners, required this.onOpen});
  final List<HomeBanner> banners;
  final void Function(int productId) onOpen;

  @override
  State<HeroSlider> createState() => _HeroSliderState();
}

class _HeroSliderState extends State<HeroSlider> {
  final _ctl = PageController();
  Timer? _timer;
  int _i = 0;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 4), (_) {
      if (!mounted || widget.banners.length < 2 || !_ctl.hasClients) return;
      _ctl.animateToPage((_i + 1) % widget.banners.length, duration: const Duration(milliseconds: 400), curve: Curves.easeOut);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _ctl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final h = MediaQuery.of(context).size.width * 0.42;
    return SizedBox(
      height: h,
      child: Stack(
        children: [
          PageView.builder(
            controller: _ctl,
            itemCount: widget.banners.length,
            onPageChanged: (i) => setState(() => _i = i),
            itemBuilder: (c, i) {
              final b = widget.banners[i];
              return GestureDetector(
                onTap: () {
                  final id = b.productId;
                  if (id != null) widget.onOpen(id);
                },
                child: Image.network(b.url, fit: BoxFit.cover, width: double.infinity, errorBuilder: (c, e, s) => const ColoredBox(color: Color(0xFFEEEEEE))),
              );
            },
          ),
          if (widget.banners.length > 1)
            Positioned(
              bottom: 8,
              left: 0,
              right: 0,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var i = 0; i < widget.banners.length; i++)
                    Container(
                      width: i == _i ? 18 : 7,
                      height: 7,
                      margin: const EdgeInsets.symmetric(horizontal: 2),
                      decoration: BoxDecoration(borderRadius: BorderRadius.circular(4), color: i == _i ? p2gRed : const Color(0x99FFFFFF)),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
