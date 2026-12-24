import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'api.dart';

/// Dernier produit consulté (carte « Historique » de l'accueil).
final lastViewed = ValueNotifier<({String image, double prix})?>(null);

/// Dernière configuration reçue du serveur (annonce, contacts, version).
Map<String, String> remoteConfig = {};

/// Session utilisateur (connexion), conservée sur le téléphone.
class Session extends ChangeNotifier {
  Session._();
  static final Session instance = Session._();

  Map<String, dynamic>? user;
  String? token;
  bool get isLoggedIn => token != null && user != null;
  bool get isAdmin => isLoggedIn && ('${user!['est_admin']}' == '1' || user!['est_admin'] == true);
  String get name => (user?['nom'] ?? user?['name'] ?? '').toString();

  Future<void> restore() async {
    final p = await SharedPreferences.getInstance();
    final t = p.getString('auth_token');
    final u = p.getString('user');
    if (t != null && u != null) {
      try {
        token = t;
        user = (jsonDecode(u) as Map).cast<String, dynamic>();
        Api.instance.token = t;
      } catch (_) {
        token = null;
        user = null;
      }
    }
    notifyListeners();
  }

  Future<String?> _store(Map<String, dynamic> res) async {
    final t = res['token']?.toString();
    final u = res['user'];
    if (t == null || u is! Map) return 'Réponse invalide du serveur';
    token = t;
    user = u.cast<String, dynamic>();
    Api.instance.token = t;
    final p = await SharedPreferences.getInstance();
    await p.setString('auth_token', t);
    await p.setString('user', jsonEncode(user));
    notifyListeners();
    return null;
  }

  /// Renvoie null si OK, sinon le message d'erreur.
  Future<String?> login(String identifier, String password) async {
    final r = await Api.instance.auth({'action': 'login', 'identifier': identifier, 'email': identifier, 'password': password});
    if (r['success'] != true) return (r['error'] ?? 'Erreur de connexion').toString();
    return _store(r);
  }

  Future<String?> register(Map<String, Object?> payload) async {
    final r = await Api.instance.auth({'action': 'register', ...payload});
    if (r['success'] != true) return (r['error'] ?? "Erreur d'inscription").toString();
    return _store(r);
  }

  Future<String?> resetPassword(String identifier, String code, String newPassword) async {
    final r = await Api.instance.auth({'action': 'reset_password', 'identifier': identifier, 'code': code, 'new_password': newPassword});
    if (r['success'] != true) return (r['error'] ?? 'Impossible de réinitialiser').toString();
    if (r['token'] != null && r['user'] is Map) return _store(r);
    return null;
  }

  Future<void> logout() async {
    token = null;
    user = null;
    Api.instance.token = null;
    final p = await SharedPreferences.getInstance();
    await p.remove('auth_token');
    await p.remove('user');
    notifyListeners();
  }
}

/// Une ligne du panier (mêmes champs que l'ancienne application).
class CartItem {
  CartItem({
    required this.cartKey,
    required this.id,
    required this.nom,
    required this.prixProduit,
    required this.prixExpedition,
    this.image,
    required this.quantite,
    this.commandeMinimum = 1,
    this.uniteCommande,
    this.shippingMethod,
    this.variations = const {},
    this.isPromo = false,
    this.variationId,
  });

  final int? variationId;
  final String cartKey;
  final int id;
  final String nom;
  final double prixProduit;
  final double prixExpedition;
  final String? image;
  int quantite;
  final int commandeMinimum;
  final String? uniteCommande;
  final String? shippingMethod;
  final Map<String, String> variations;
  final bool isPromo;

  Map<String, dynamic> toJson() => {
        'cartKey': cartKey,
        'id': id,
        'nom': nom,
        'prix_produit': prixProduit,
        'prix_expedition': prixExpedition,
        'prix': prixProduit + prixExpedition,
        'image': image,
        'quantite': quantite,
        'commande_minimum': commandeMinimum,
        'unite_commande': uniteCommande,
        'shipping_method': shippingMethod,
        'variations': variations,
        'is_promo': isPromo,
        if (variationId != null) 'variation_id': variationId,
      };

  static CartItem fromJson(Map<String, dynamic> j) {
    double d(Object? v) => v is num ? v.toDouble() : double.tryParse('${v ?? ''}') ?? 0;
    final vr = <String, String>{};
    if (j['variations'] is Map) (j['variations'] as Map).forEach((k, v) => vr['$k'] = '$v');
    return CartItem(
      cartKey: (j['cartKey'] ?? '').toString(),
      id: (j['id'] as num?)?.toInt() ?? 0,
      nom: (j['nom'] ?? '').toString(),
      prixProduit: d(j['prix_produit'] ?? j['prix']),
      prixExpedition: d(j['prix_expedition']),
      image: j['image']?.toString(),
      quantite: (j['quantite'] as num?)?.toInt() ?? 1,
      commandeMinimum: (j['commande_minimum'] as num?)?.toInt() ?? 1,
      uniteCommande: j['unite_commande']?.toString(),
      shippingMethod: j['shipping_method']?.toString(),
      variations: vr,
      isPromo: j['is_promo'] == true,
      variationId: (j['variation_id'] as num?)?.toInt(),
    );
  }
}

/// Panier, conservé sur le téléphone et synchronisé avec le serveur quand on est connecté.
class Cart extends ChangeNotifier {
  Cart._();
  static final Cart instance = Cart._();

  final List<CartItem> items = [];
  bool _loaded = false;

  int get count => items.fold(0, (s, i) => s + i.quantite);
  double get subtotal => items.fold(0.0, (s, i) => s + i.prixProduit * i.quantite);
  double get shipping => items.fold(0.0, (s, i) => s + i.prixExpedition * i.quantite);
  double get total => subtotal + shipping;
  bool get hasPromo => items.any((i) => i.isPromo);

  Future<void> restore() async {
    final p = await SharedPreferences.getInstance();
    final raw = p.getString('cart');
    if (raw != null) {
      try {
        items
          ..clear()
          ..addAll((jsonDecode(raw) as List).whereType<Map>().map((m) => CartItem.fromJson(m.cast<String, dynamic>())));
      } catch (_) {}
    }
    _loaded = true;
    notifyListeners();
  }

  Future<void> _save() async {
    notifyListeners();
    if (!_loaded) return;
    final p = await SharedPreferences.getInstance();
    await p.setString('cart', jsonEncode(items.map((e) => e.toJson()).toList()));
    if (Session.instance.isLoggedIn) {
      Api.instance.post('behavior_track.php', {'action': 'sync_cart', 'items': items.map((e) => e.toJson()).toList()}).catchError((_) => <String, dynamic>{});
    }
  }

  static String keyFor(int productId, String? shipping, Map<String, String> variations) {
    final vk = variations.isEmpty ? '' : '_${variations.entries.map((e) => '${e.key}:${e.value}').join('|')}';
    return '$productId${shipping != null ? '_$shipping' : ''}$vk';
  }

  /// Ajoute une ligne ; si la même (produit + expédition + variation) existe, additionne les quantités.
  Future<void> add({
    required int id,
    required String nom,
    required double prixProduit,
    required double prixExpedition,
    String? image,
    required int quantite,
    int commandeMinimum = 1,
    String? unite,
    String? shipping,
    Map<String, String> variations = const {},
    bool isPromo = false,
    int? variationId,
  }) async {
    final key = keyFor(id, shipping, variations);
    final i = items.indexWhere((e) => e.cartKey == key);
    if (i >= 0) {
      items[i].quantite += quantite;
    } else {
      items.add(CartItem(
        cartKey: key,
        variationId: variationId,
        id: id,
        nom: nom,
        prixProduit: prixProduit,
        prixExpedition: prixExpedition,
        image: image,
        quantite: quantite,
        commandeMinimum: commandeMinimum,
        uniteCommande: unite,
        shippingMethod: shipping,
        variations: variations,
        isPromo: isPromo,
      ));
    }
    await _save();
  }

  Future<void> remove(String key) async {
    items.removeWhere((e) => e.cartKey == key);
    await _save();
  }

  Future<void> setQty(String key, int q) async {
    if (q <= 0) return remove(key);
    final i = items.indexWhere((e) => e.cartKey == key);
    if (i >= 0) items[i].quantite = q;
    await _save();
  }

  Future<void> clear() async {
    items.clear();
    await _save();
  }
}

/// Onglet affiché par la barre du bas (0 Accueil … 5 Messages), modifiable depuis n'importe quel écran.
final ValueNotifier<int> shellTab = ValueNotifier<int>(0);
