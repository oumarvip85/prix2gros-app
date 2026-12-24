import 'dart:async';
import 'dart:convert';

import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../api.dart';
import '../ui.dart';
import 'list.dart';

/// Recherche par texte (suggestions de titres) ou par photo.
class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final _ctl = TextEditingController();
  Timer? _debounce;
  List<String> _titles = [];
  bool _analysing = false;

  @override
  void dispose() {
    _debounce?.cancel();
    _ctl.dispose();
    super.dispose();
  }

  void _typed(String v) {
    _debounce?.cancel();
    final t = v.trim();
    if (t.length < 2) {
      setState(() => _titles = []);
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 300), () async {
      try {
        final l = await Api.instance.titleSuggestions(t);
        // Ignore une réponse arrivée après une nouvelle saisie.
        if (mounted && _ctl.text.trim() == t) setState(() => _titles = l);
      } catch (_) {}
    });
  }

  void _go(String q) {
    final t = q.trim();
    if (t.isEmpty) return;
    FocusScope.of(context).unfocus();
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => ProductListScreen(query: t, title: 'Résultats pour "$t"')));
  }

  Future<void> _photo() async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (c) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(leading: const Icon(Icons.photo_camera, color: p2gRed), title: const Text('Prendre une photo'), onTap: () => Navigator.pop(c, ImageSource.camera)),
          ListTile(leading: const Icon(Icons.photo_library, color: p2gRed), title: const Text('Choisir dans la galerie'), onTap: () => Navigator.pop(c, ImageSource.gallery)),
        ]),
      ),
    );
    if (source == null) return;
    try {
      final file = await ImagePicker().pickImage(source: source, maxWidth: 1280, maxHeight: 1280, imageQuality: 80);
      if (file == null || !mounted) return;
      setState(() => _analysing = true);
      final bytes = await file.readAsBytes();
      final png = bytes.length > 3 && bytes[0] == 0x89 && bytes[1] == 0x50;
      final found = await Api.instance.imageSearch(base64Encode(bytes), png ? 'image/png' : 'image/jpeg');
      if (!mounted) return;
      setState(() => _analysing = false);
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => ProductListScreen(results: found, title: 'Recherche par photo')));
    } catch (e) {
      if (!mounted) return;
      setState(() => _analysing = false);
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Recherche par photo indisponible pour le moment.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: p2gBg,
      appBar: redBar('Recherche'),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: TextField(
            controller: _ctl,
            textInputAction: TextInputAction.search,
            onChanged: _typed,
            onSubmitted: _go,
            decoration: InputDecoration(
              hintText: 'Rechercher un produit',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: IconButton(icon: const Icon(Icons.photo_camera, color: p2gRed), onPressed: _analysing ? null : _photo),
              filled: true,
              fillColor: Colors.white,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: BorderSide.none),
            ),
          ),
        ),
        if (_analysing)
          const Padding(
            padding: EdgeInsets.all(24),
            child: Column(children: [CircularProgressIndicator(color: p2gRed), SizedBox(height: 10), Text('Analyse de la photo…')]),
          )
        else
          Expanded(
            child: ListView(children: [
              for (final t in _titles)
                Material(
                  color: Colors.white,
                  child: ListTile(
                    dense: true,
                    leading: const Icon(Icons.search, size: 18, color: p2gTextLight),
                    title: Text(t, maxLines: 2, overflow: TextOverflow.ellipsis),
                    onTap: () {
                      _ctl.text = t;
                      _go(t);
                    },
                  ),
                ),
            ]),
          ),
      ]),
    );
  }
}
