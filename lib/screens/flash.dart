import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../api.dart';
import '../state.dart';
import '../ui.dart';

/// Section « Ventes flash » de l'accueil, avec compte à rebours.
class FlashSection extends StatefulWidget {
  const FlashSection({super.key, required this.onOpen});
  final void Function(int productId) onOpen;

  @override
  State<FlashSection> createState() => _FlashSectionState();
}

class _FlashSectionState extends State<FlashSection> {
  List<Map> _items = [];
  final _since = Stopwatch();
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final l = (await Api.instance.get('flash.php'))['data'];
      if (l is! List || !mounted) return;
      _since
        ..reset()
        ..start();
      setState(() => _items = l.whereType<Map>().toList());
      _timer?.cancel();
      if (_items.isNotEmpty) {
        _timer = Timer.periodic(const Duration(seconds: 1), (_) {
          if (mounted) setState(() {});
        });
      }
    } catch (_) {}
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  int _left(Map m) => asNum(m['reste']).toInt() - _since.elapsed.inSeconds;

  String _clock(int s) => [s ~/ 3600, s % 3600 ~/ 60, s % 60].map((v) => v.toString().padLeft(2, '0')).join(':');

  @override
  Widget build(BuildContext context) {
    final live = _items.where((m) => _left(m) > 0).toList();
    if (live.isEmpty) return const SizedBox.shrink();
    return Container(
      color: Colors.white,
      margin: const EdgeInsets.only(top: 6),
      padding: const EdgeInsets.fromLTRB(0, 14, 0, 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 16),
          child: Text('⚡ Ventes flash', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: p2gRed)),
        ),
        const SizedBox(height: 10),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            for (final m in live)
              GestureDetector(
                onTap: () => widget.onOpen(asNum(m['id']).toInt()),
                child: Container(
                  width: 140,
                  margin: const EdgeInsets.only(right: 10),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    ClipRRect(borderRadius: BorderRadius.circular(10), child: SizedBox(width: 140, height: 140, child: ProductImage(url: '${m['image_url'] ?? ''}'))),
                    const SizedBox(height: 6),
                    Text('${m['nom']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, color: p2gText)),
                    Text(fcfa(asNum(m['prix'])), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: p2gRed)),
                    Text(fcfa(asNum(m['prix_original'])), style: const TextStyle(fontSize: 11, color: p2gTextLight, decoration: TextDecoration.lineThrough)),
                    const SizedBox(height: 4),
                    Container(
                      width: 140,
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      decoration: BoxDecoration(color: p2gText, borderRadius: BorderRadius.circular(6)),
                      child: Text(_clock(_left(m)), textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 13)),
                    ),
                  ]),
                ),
              ),
          ]),
        ),
      ]),
    );
  }
}
