import 'package:material_ui/material_ui.dart';

import '../api.dart';
import '../state.dart';
import '../ui.dart';
import 'auth.dart';
import 'product.dart';

/// Messagerie avec le support (api/v1/messages.php).
class MessagesScreen extends StatefulWidget {
  const MessagesScreen({super.key, this.back = false});
  final bool back;

  @override
  State<MessagesScreen> createState() => _MessagesScreenState();
}

class _MessagesScreenState extends State<MessagesScreen> {
  final _text = TextEditingController();
  List<Map> _messages = [];
  bool _loading = false;
  bool _sending = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    Session.instance.addListener(_load);
    _load();
  }

  @override
  void dispose() {
    Session.instance.removeListener(_load);
    _text.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    if (!Session.instance.isLoggedIn) {
      if (mounted) setState(() => _messages = []);
      return;
    }
    setState(() => _loading = true);
    try {
      final r = await Api.instance.get('messages.php');
      if (!mounted) return;
      setState(() {
        _messages = (r['messages'] is List ? r['messages'] as List : const []).whereType<Map>().toList();
        _error = null;
      });
    } catch (e) {
      if (mounted) setState(() => _error = e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _send() async {
    final t = _text.text.trim();
    if (t.isEmpty || _sending) return;
    setState(() => _sending = true);
    try {
      final r = await Api.instance.post('messages.php', {'message': t});
      _text.clear();
      if (mounted) setState(() => _messages = [..._messages, if (r['user_message'] is Map) r['user_message'] as Map, if (r['ai_reply'] is Map) r['ai_reply'] as Map]);
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Widget _bubble(Map m) {
    final mine = m['is_mine'] == true;
    final product = m['product'];
    Widget child;
    if (product is Map) {
      child = Text('🛒 ${product['nom']}', style: TextStyle(color: mine ? Colors.white : p2gText, decoration: TextDecoration.underline));
    } else if (m['image_url'] != null) {
      child = SizedBox(width: 200, height: 200, child: ProductImage(url: '${m['image_url']}', fit: BoxFit.contain));
    } else {
      child = Text('${m['content'] ?? ''}', style: TextStyle(color: mine ? Colors.white : p2gText));
    }
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: GestureDetector(
        onTap: product is Map ? () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => ProductScreen(id: (product['id'] as num).toInt(), title: '${product['nom']}'))) : null,
        child: Container(
          constraints: const BoxConstraints(maxWidth: 280),
          margin: const EdgeInsets.symmetric(vertical: 4),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          decoration: BoxDecoration(color: mine ? p2gRed : Colors.white, borderRadius: BorderRadius.circular(14)),
          child: child,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Session.instance,
      builder: (context, _) {
        Widget body;
        if (!Session.instance.isLoggedIn) {
          body = Center(
            child: FilledButton(
              style: FilledButton.styleFrom(backgroundColor: p2gRed),
              onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AuthScreen())),
              child: const Text('Se connecter pour écrire'),
            ),
          );
        } else {
          body = Column(children: [
            Expanded(
              child: _loading && _messages.isEmpty
                  ? const Center(child: CircularProgressIndicator(color: p2gRed))
                  : ListView(
                      reverse: true,
                      padding: const EdgeInsets.all(12),
                      children: [
                        for (final m in _messages.reversed) _bubble(m),
                        if (_error != null) Center(child: TextButton(onPressed: _load, child: Text('$_error — Réessayer'))),
                      ],
                    ),
            ),
            Container(
              color: Colors.white,
              padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
              child: Row(children: [
                Expanded(child: TextField(controller: _text, minLines: 1, maxLines: 4, decoration: const InputDecoration(hintText: 'Votre message', border: OutlineInputBorder(), isDense: true))),
                IconButton(onPressed: _sending ? null : _send, icon: const Icon(Icons.send, color: p2gRed)),
              ]),
            ),
          ]);
        }
        return Scaffold(
          backgroundColor: p2gBg,
          appBar: redBar('Messages', back: widget.back, actions: [IconButton(onPressed: _load, icon: const Icon(Icons.refresh))]),
          body: body,
        );
      },
    );
  }
}
