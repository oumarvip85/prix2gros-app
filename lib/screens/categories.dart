import 'package:material_ui/material_ui.dart';

import '../api.dart';
import '../ui.dart';
import 'list.dart';

class CategoriesScreen extends StatefulWidget {
  const CategoriesScreen({super.key});

  @override
  State<CategoriesScreen> createState() => _CategoriesScreenState();
}

class _CategoriesScreenState extends State<CategoriesScreen> {
  late Future<List<String>> _f = Api.instance.categories();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: p2gBg,
      appBar: redBar('Catégories'),
      body: FutureBuilder<List<String>>(
        future: _f,
        builder: (c, s) {
          if (s.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator(color: p2gRed));
          if (s.hasError) {
            return Center(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Text(s.error.toString().replaceFirst('Exception: ', '')),
                const SizedBox(height: 8),
                FilledButton(style: FilledButton.styleFrom(backgroundColor: p2gRed), onPressed: () => setState(() => _f = Api.instance.categories()), child: const Text('Réessayer')),
              ]),
            );
          }
          final cats = s.data!;
          return ListView.separated(
            itemCount: cats.length,
            separatorBuilder: (_, __) => const Divider(height: 1),
            itemBuilder: (c, i) => Material(
              color: Colors.white,
              child: ListTile(
                title: Text(cats[i], style: const TextStyle(fontWeight: FontWeight.w600)),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.of(c).push(MaterialPageRoute(builder: (_) => ProductListScreen(categorie: cats[i], title: cats[i]))),
              ),
            ),
          );
        },
      ),
    );
  }
}
