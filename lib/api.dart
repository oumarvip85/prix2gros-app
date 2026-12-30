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
    this.ventes = 0,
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
  final int ventes;

  factory Product.fromJson(Map<String, dynamic> j) => Product(
        ventes: _int(j['ventes']),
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

class Variation {
  Variation({required this.id, required this.attrs, required this.prix, this.prixOriginal, this.stock = 0, this.expAvion = 0, this.expBateau = 0, this.image});
  final int id;
  final Map<String, String> attrs;
  final double prix;
  final double? prixOriginal;
  final int stock;
  final double expAvion;
  final double expBateau;
  final String? image;
}

class Review {
  Review({required this.nom, required this.note, required this.commentaire, required this.date});
  final String nom;
  final int note;
  final String commentaire;
  final String date;
}

class ReviewsResult {
  ReviewsResult(this.items, this.moyenne, this.total);
  final List<Review> items;
  final double moyenne;
  final int total;
}

class ProductDetail {
  ProductDetail({
    required this.base,
    required this.description,
    required this.caracteristiques,
    required this.images,
    required this.variations,
    required this.similaires,
    required this.typeProduit,
    this.categorie,
    this.ventes = 0,
    this.vues = 0,
    this.expAvion = 0,
    this.expBateau = 0,
  });

  final Product base;
  final String description;
  final List<String> caracteristiques;
  final List<String> images;
  final List<Variation> variations;
  final List<Product> similaires;
  final String typeProduit;
  final String? categorie;
  final int ventes;
  final int vues;
  final double expAvion;
  final double expBateau;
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

  /// Jeton de connexion (rempli par Session après login).
  String? token;

  Map<String, String> get _headers => {
        'Content-Type': 'application/json',
        if (token != null) 'Authorization': 'Bearer $token',
      };

  Map<String, dynamic> _decode(http.Response r, {bool throwOnFail = true}) {
    Object? body;
    try {
      body = jsonDecode(utf8.decode(r.bodyBytes));
    } catch (_) {}
    if (body is! Map<String, dynamic>) throw Exception('Erreur serveur (${r.statusCode})');
    if (throwOnFail && body['success'] == false) throw Exception((body['error'] ?? 'Erreur').toString());
    return body;
  }

  Future<Map<String, dynamic>> _get(String path, [Map<String, String>? q]) async {
    final uri = Uri.parse('$apiBase/$path').replace(queryParameters: q);
    final r = await _c.get(uri, headers: _headers).timeout(const Duration(seconds: 25));
    return _decode(r);
  }

  Future<Map<String, dynamic>> get(String path, [Map<String, String>? q]) => _get(path, q);

  Future<Map<String, dynamic>> post(String path, Map<String, Object?> body) async {
    final uri = Uri.parse('$apiBase/$path');
    final r = await _c.post(uri, headers: _headers, body: jsonEncode(body)).timeout(const Duration(seconds: 30));
    return _decode(r);
  }

  /// Appels auth.php : renvoie la réponse (success/error) sans lever d'exception.
  Future<Map<String, dynamic>> auth(Map<String, Object?> body) async {
    try {
      final uri = Uri.parse('$apiBase/auth.php');
      final r = await _c.post(uri, headers: _headers, body: jsonEncode(body)).timeout(const Duration(seconds: 30));
      return _decode(r, throwOnFail: false);
    } catch (e) {
      return {'success': false, 'error': 'Connexion impossible. Vérifiez votre connexion internet.'};
    }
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

  /// Réglages publiés depuis le tableau de pilotage.
  Future<Map<String, String>> config() async {
    final b = await _get('config.php');
    return {for (final e in b.entries) e.key: '${e.value}'};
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

  /// search.php et image_search.php n'envoient pas tous les champs des listes : on les complète.
  List<Product> _found(Object? raw) => (raw is List ? raw : const []).whereType<Map<String, dynamic>>().map((m) {
        final prix = _dbl(m['prix']);
        final reduit = _dbl(m['prix_reduit']);
        final promo = reduit > 0 && reduit < prix;
        return Product.fromJson({
          ...m,
          'prix_affiche': m['prix_affiche'] ?? (promo ? reduit : prix),
          'prix_original': m['prix_original'] ?? (promo ? prix : null),
          'stock': m['stock'] ?? 99,
        });
      }).toList();

  Future<List<Product>> search(String q) async => _found((await _get('search.php', {'q': q}))['products']);

  /// Mots-clés proposés pendant la saisie.
  Future<List<String>> keywordSuggestions(String q) async {
    final l = (await _get('title_suggestions.php', {'q': q}))['keywords'];
    return (l is List ? l : const []).map((e) => '$e').toList();
  }

  /// Recherche par photo (analyse par Claude côté serveur, jusqu'à 60 s).
  Future<List<Product>> imageSearch(String base64, String mime) async {
    final r = await _c
        .post(Uri.parse('$apiBase/image_search.php'), headers: _headers, body: jsonEncode({'image': base64, 'mime': mime}))
        .timeout(const Duration(seconds: 60));
    return _found(_decode(r)['products']);
  }

  /// Catégories avec image (si le serveur en fournit une).
  Future<List<({String nom, int nb, String? image})>> categoryCards() async {
    final l = (await _get('categories.php'))['data'];
    return (l is List ? l : const []).whereType<Map>().map((m) {
      final img = m['image_url']?.toString();
      return (nom: '${m['nom'] ?? ''}', nb: _int(m['nb_produits']), image: img == null || img.isEmpty ? null : img);
    }).where((c) => c.nom.isNotEmpty).toList();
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
    void addImg(Object? u) {
      final t = u is Map ? (u['url'] ?? u['image_url'])?.toString() : u?.toString();
      if (t != null && t.isNotEmpty && !imgs.contains(t)) imgs.add(t);
    }

    final supp = d['images_supplementaires'];
    if (supp is List) supp.forEach(addImg);
    try {
      final im = await _get('images.php', {'id': '$id'});
      final l = im['images'];
      if (l is List) l.forEach(addImg);
    } catch (_) {}

    final vars = <Variation>[];
    final vr = d['variations'];
    if (vr is List) {
      for (final v in vr.whereType<Map>()) {
        final attrsRaw = v['attrs'];
        final attrs = <String, String>{};
        if (attrsRaw is Map) attrsRaw.forEach((k, val) => attrs['$k'] = '$val');
        vars.add(Variation(
          id: _int(v['id']),
          attrs: attrs,
          prix: _dbl(v['prix']),
          prixOriginal: v['prix_original'] == null || _dbl(v['prix_original']) == 0 ? null : _dbl(v['prix_original']),
          stock: _int(v['stock']),
          expAvion: _dbl(v['prix_expedition_avion']),
          expBateau: _dbl(v['prix_expedition_bateau']),
          image: (v['image'] ?? '').toString().isEmpty ? null : v['image'].toString(),
        ));
      }
    }

    final carac = <String>[];
    final cr = d['caracteristiques'];
    if (cr is List) {
      for (final c in cr.whereType<Map>()) {
        final t = (c['titre'] ?? '').toString();
        final val = (c['valeur'] ?? '').toString();
        if (t.isEmpty && val.isEmpty) continue;
        carac.add(val.isNotEmpty ? '$t : $val' : t);
      }
    }

    return ProductDetail(
      base: Product.fromJson(d),
      description: (d['description'] ?? '').toString(),
      caracteristiques: carac,
      images: imgs,
      variations: vars,
      similaires: _list(d['similaires']),
      typeProduit: (d['type_produit'] ?? '').toString(),
      categorie: d['categorie']?.toString(),
      ventes: _int(d['ventes']),
      vues: _int(d['vues']),
      expAvion: _dbl(d['prix_expedition_avion']),
      expBateau: _dbl(d['prix_expedition_bateau']),
    );
  }

  Future<ReviewsResult> reviews(int productId) async {
    final b = await _get('avis.php', {'produit_id': '$productId'});
    final l = b['avis'];
    final items = (l is List ? l : const [])
        .whereType<Map>()
        .map((m) => Review(
              nom: (m['nom'] ?? '').toString(),
              note: _int(m['note']),
              commentaire: (m['commentaire'] ?? '').toString(),
              date: (m['date_ajout'] ?? '').toString(),
            ))
        .toList();
    return ReviewsResult(items, _dbl(b['note_moyenne']), _int(b['total']));
  }
}
