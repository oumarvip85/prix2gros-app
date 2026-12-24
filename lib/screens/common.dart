import 'package:material_ui/material_ui.dart';

import '../ui.dart';

double asNum(dynamic v) => v is num ? v.toDouble() : double.tryParse('$v') ?? 0;

String frDate(dynamic s) {
  final d = DateTime.tryParse('${s ?? ''}');
  if (d == null) return '—';
  const m = ['janv.', 'févr.', 'mars', 'avr.', 'mai', 'juin', 'juil.', 'août', 'sept.', 'oct.', 'nov.', 'déc.'];
  return '${d.day.toString().padLeft(2, '0')} ${m[d.month - 1]} ${d.year}';
}

/// Page qui charge des données : attente, erreur avec « Réessayer », tirer pour actualiser.
class LoadPage<T> extends StatefulWidget {
  const LoadPage({super.key, required this.title, required this.load, required this.build, this.bottom});
  final String title;
  final Future<T> Function() load;
  final List<Widget> Function(BuildContext context, T data, Future<void> Function() reload) build;

  /// Barre fixée au bas de la page (bouton de paiement, etc.).
  final Widget? Function(T data)? bottom;

  @override
  State<LoadPage<T>> createState() => _LoadPageState<T>();
}

class _LoadPageState<T> extends State<LoadPage<T>> {
  T? _data;
  String? _error;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  Future<void> _reload() async {
    try {
      final d = await widget.load();
      if (!mounted) return;
      setState(() {
        _data = d;
        _error = null;
      });
    } catch (e) {
      if (mounted) setState(() => _error = 'Impossible de charger. Vérifiez votre connexion internet.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final data = _data;
    Widget body;
    if (data != null) {
      body = RefreshIndicator(color: p2gRed, onRefresh: _reload, child: ListView(physics: const AlwaysScrollableScrollPhysics(), padding: const EdgeInsets.all(16), children: widget.build(context, data, _reload)));
    } else if (_error != null) {
      body = Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Padding(padding: const EdgeInsets.all(24), child: Text(_error!, textAlign: TextAlign.center)),
          FilledButton(style: FilledButton.styleFrom(backgroundColor: p2gRed), onPressed: _reload, child: const Text('Réessayer')),
        ]),
      );
    } else {
      body = const Center(child: CircularProgressIndicator(color: p2gRed));
    }
    final bottom = data == null ? null : widget.bottom?.call(data);
    return Scaffold(
      backgroundColor: p2gBg,
      appBar: redBar(widget.title, back: true),
      body: body,
      bottomNavigationBar: bottom == null
          ? null
          : Material(color: Colors.white, elevation: 8, child: Padding(padding: const EdgeInsets.fromLTRB(16, 10, 16, 10), child: bottom)),
    );
  }
}

Widget emptyState(IconData icon, String title, String text) => Padding(
      padding: const EdgeInsets.fromLTRB(24, 80, 24, 24),
      child: Column(children: [
        Icon(icon, size: 64, color: const Color(0xFFDDDDDD)),
        const SizedBox(height: 14),
        Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: p2gText)),
        const SizedBox(height: 8),
        Text(text, textAlign: TextAlign.center, style: const TextStyle(color: p2gTextLight, height: 1.4)),
      ]),
    );

Widget card(List<Widget> children, {VoidCallback? onTap, Color color = Colors.white}) => Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: color,
        borderRadius: BorderRadius.circular(14),
        clipBehavior: Clip.antiAlias,
        child: InkWell(onTap: onTap, child: Container(width: double.infinity, padding: const EdgeInsets.all(14), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: children))),
      ),
    );

Widget kv(String k, String v, {Color color = p2gText}) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(k, style: const TextStyle(fontSize: 13, color: p2gTextLight)),
        const SizedBox(width: 12),
        Expanded(child: Text(v, textAlign: TextAlign.right, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: color))),
      ]),
    );
