import 'dart:convert';

import 'package:http/http.dart' as http;

/// Adresse de l'API (même serveur que l'application actuelle).
const String apiBase = String.fromEnvironment('API_BASE', defaultValue: 'https://prix2gros.fr/api/v1');

class HomeBanner {
  HomeBanner({required this.id, required this.titre, required this.url, this.lien, this.groupe = '', this.video = false});
  final int id;
  final String titre;
  final String url;
  final String? lien;
  final String groupe;
  final bool video;

  /// Identifiant produit contenu dans le lien (produit_detail.php?id=123 ou /produit/123).
  int? get productId {
    final l = lien ?? '';
    final m = RegExp(r'produit_detail\.php.*[?&]id=(\d+)', caseSensitive: false).firstMatch(l) ??
        RegExp(r'/produit/(\d+)', caseSensitive: false).firstMatch(l);
    return m == null ? null : int.tryParse(m.group(1)!);
  }
}

class Product {
  Product({
    required this.id,
    required this.nom,
    required this.prixAffiche,
    this.prixOriginal,
    this.discount = 0,
    this.imageUrl,
    this.categorie,
    this.stock = 0,
    this.unite,
    this.commandeMinimum = 1,
    this.isPromo = false,
  });

  final int id;
  final String nom;
  final double prixAffiche;
  final double? prixOriginal;
  final int discount;
  final String? imageUrl;
  final String? categorie;
  final int stock;
  final String? unite;
  final int commandeMinimum;
  final bool isPromo;

  factory Product.fromJson(Map<String, dynamic> j) => Product(
        id: _int(j['id']),
        nom: (j['nom'] ?? '').toString(),
        prixAffiche: _dbl(j['prix_affiche'] ?? j['prix']),
        prixOriginal: j['prix_original'] == null ? null : _dbl(j['prix_original']),
        discount: _int(j['discount']),
        imageUrl: j['image_url']?.toString(),
        categorie: j['categorie']?.toString(),
        stock: _int(j['stock']),
        unite: j['unite_commande']?.toString(),
        commandeMinimum: _int(j['commande_minimum'], 1),
        isPromo: j['is_promo'] == true || j['is_promo'] == 1 || j['is_promo'] == '1',
      );
}

class ProductDetail {
  ProductDetail({
    required this.base,
    required this.description,
    required this.images,
    required this.options,
    required this.similaires,
    this.fraisAvion,
    this.fraisBateau,
  });

  final Product base;
  final String description;
  final List<String> images;
  final List<OptionGroup> options;
  final List<Product> similaires;
  final double? fraisAvion;
  final double? fraisBateau;
}

class OptionGroup {
  OptionGroup(this.nom, this.valeurs);
  final String nom;
  final List<String> valeurs;
}

int _int(Object? v, [int d = 0]) => v is num ? v.toInt() : int.tryParse('${v ?? ''}') ?? d;
double _dbl(Object? v) => v is num ? v.toDouble() : double.tryParse('${v ?? ''}') ?? 0;

class ProductPage {
  ProductPage(this.items, this.page, this.totalPages);
  final List<Product> items;
  final int page;
  final int totalPages;
}

class Api {
  Api._();
  static final Api instance = Api._();
  final http.Client _c = http.Client();

  Future<Map<String, dynamic>> _get(String path, [Map<String, String>? q]) async {
    final uri = Uri.parse('$apiBase/$path').replace(queryParameters: q);
    final r = await _c.get(uri).timeout(const Duration(seconds: 25));
    if (r.statusCode != 200) throw Exception('Erreur serveur (${r.statusCode})');
    final body = jsonDecode(utf8.decode(r.bodyBytes));
    if (body is! Map<String, dynamic>) throw Exception('Réponse invalide');
    if (body['success'] == false) throw Exception((body['error'] ?? 'Erreur').toString());
    return body;
  }

  List<Product> _list(Object? raw) =>
      (raw is List ? raw : const []).whereType<Map<String, dynamic>>().map(Product.fromJson).toList();

  Future<ProductPage> products({int page = 1, String? categorie, String tri = 'recent', int limit = 20, bool promo = false}) async {
    final b = await _get('products.php', {
      'page': '$page',
      'limit': '$limit',
      'tri': tri,
      if (promo) 'promo': '1',
      if (categorie != null && categorie.isNotEmpty) 'categorie': categorie,
    });
    return ProductPage(_list(b['data']), _int(b['page'], page), _int(b['total_pages'], 1));
  }

  Future<List<HomeBanner>> banners() async {
    final b = await _get('banners.php');
    final d = b['banners'] ?? b['data'];
    return (d is List ? d : const [])
        .whereType<Map<String, dynamic>>()
        .map((m) => HomeBanner(
              id: _int(m['id']),
              titre: (m['titre'] ?? '').toString(),
              url: (m['media_url'] ?? m['image_url'] ?? '').toString(),
              lien: m['lien']?.toString(),
              groupe: (m['groupe'] ?? '').toString(),
              video: (m['media_type'] ?? '') == 'video',
            ))
        .where((x) => x.url.isNotEmpty && !x.video)
        .toList();
  }

  Future<List<Product>> search(String q) async {
    final b = await _get('search.php', {'q': q});
    final d = b['data'];
    if (d is Map) return _list(d['produits'] ?? d['products'] ?? d['results'] ?? d['items']);
    return _list(d ?? b['results'] ?? b['products']);
  }

  Future<List<String>> categories() async {
    final b = await _get('categories.php');
    final d = b['data'];
    return (d is List ? d : const [])
        .whereType<Map<String, dynamic>>()
        .map((c) => (c['nom'] ?? '').toString())
        .where((s) => s.isNotEmpty)
        .toList();
  }

  Future<ProductDetail> product(int id) async {
    final b = await _get('product.php', {'id': '$id'});
    final d = (b['data'] as Map).cast<String, dynamic>();
    final imgs = <String>[
      if ((d['image_url'] ?? '').toString().isNotEmpty) d['image_url'].toString(),
    ];
    final supp = d['images_supplementaires'];
    if (supp is List) {
      for (final s in supp) {
        final u = s is Map ? (s['url'] ?? s['image_url'])?.toString() : s?.toString();
        if (u != null && u.isNotEmpty && !imgs.contains(u)) imgs.add(u);
      }
    }
    final opts = <OptionGroup>[];
    final og = d['options'];
    if (og is List) {
      for (final o in og.whereType<Map>()) {
        final vals = (o['valeurs'] is List ? o['valeurs'] as List : const [])
            .map((v) => v is Map ? (v['valeur'] ?? v['nom'] ?? '').toString() : v.toString())
            .where((s) => s.isNotEmpty)
            .toList();
        if (vals.isNotEmpty) opts.add(OptionGroup((o['nom'] ?? '').toString(), vals));
      }
    }
    return ProductDetail(
      base: Product.fromJson(d),
      description: (d['description'] ?? '').toString(),
      images: imgs,
      options: opts,
      similaires: _list(d['similaires']),
      fraisAvion: d['prix_expedition_avion'] == null ? null : _dbl(d['prix_expedition_avion']),
      fraisBateau: d['prix_expedition_bateau'] == null ? null : _dbl(d['prix_expedition_bateau']),
    );
  }
}
