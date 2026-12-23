import 'package:flutter_test/flutter_test.dart';
import 'package:prix2gros/api.dart';

void main() {
  test('Product.fromJson lit les champs de l\'API', () {
    final p = Product.fromJson({'id': '5', 'nom': 'Test', 'prix_affiche': 1200, 'prix_original': 1500, 'discount': 20});
    expect(p.id, 5);
    expect(p.prixAffiche, 1200);
    expect(p.prixOriginal, 1500);
    expect(p.discount, 20);
  });
}
