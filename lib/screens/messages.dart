import 'dart:async';
import 'dart:convert';

import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../api.dart';
import '../state.dart';
import '../ui.dart';
import 'auth.dart';
import 'chat_links.dart';

/// Messagerie avec le support (api/v1/messages.php).
class MessagesScreen extends StatefulWidget {
  const MessagesScreen({super.key, this.back = false, this.clientId, this.clientName});
  final bool back;

  /// Renseigné quand l'administrateur répond à un client.
  final int? clientId;
  final String? clientName;

  @override
  State<MessagesScreen> createState() => _MessagesScreenState();
}

class _MessagesScreenState extends State<MessagesScreen> {
  final _text = TextEditingController();
  List<Map> _messages = [];
  bool _loading = false;
  bool _sending = false;
  String? _error;
  Timer? _timer;

  void _reload() => _load();

  bool get _adminList => Session.instance.isAdmin && widget.clientId == null;

  @override
  void initState() {
    super.initState();
    Session.instance.addListener(_reload);
    _timer = Timer.periodic(const Duration(seconds: 10), (_) {
      if (!_loading && !_sending) _load(silent: true);
    });
    _load();
  }

  @override
  void dispose() {
    _timer?.cancel();
    Session.instance.removeListener(_reload);
    _text.dispose();
    super.dispose();
  }

  Future<void> _load({bool silent = false}) async {
    if (!Session.instance.isLoggedIn) {
      if (mounted) setState(() => _messages = []);
      return;
    }
    if (!silent) setState(() => _loading = true);
    try {
      final list = _adminList;
      final r = await Api.instance.get('messages.php', list ? {'action': 'conversations'} : widget.clientId != null ? {'user_id': '${widget.clientId}'} : null);
      if (!mounted) return;
      final data = r[list ? 'conversations' : 'messages'];
      setState(() {
        _messages = (data is List ? data : const []).whereType<Map>().toList();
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
      final r = await Api.instance.post('messages.php', {'message': t, if (widget.clientId != null) 'user_id': widget.clientId});
      _text.clear();
      if (mounted) setState(() => _messages = [..._messages, if (r['user_message'] is Map) r['user_message'] as Map, if (r['ai_reply'] is Map) r['ai_reply'] as Map, if (r['message'] is Map) r['message'] as Map]);
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  /// Envoie des photos de la galerie (plusieurs possibles) ou de l'appareil photo.
  Future<void> _sendImages() async {
    final camera = await showModalBottomSheet<bool>(
      context: context,
      builder: (c) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(leading: const Icon(Icons.photo_library), title: const Text('Galerie'), onTap: () => Navigator.pop(c, false)),
          ListTile(leading: const Icon(Icons.photo_camera), title: const Text('Appareil photo'), onTap: () => Navigator.pop(c, true)),
        ]),
      ),
    );
    if (camera == null || !mounted) return;
    try {
      final picker = ImagePicker();
      final files = camera
          ? [await picker.pickImage(source: ImageSource.camera, maxWidth: 1600, imageQuality: 80)].nonNulls.toList()
          : await picker.pickMultiImage(maxWidth: 1600, imageQuality: 80);
      if (files.isEmpty || !mounted) return;
      setState(() => _sending = true);
      for (final f in files) {
        final r = await Api.instance.post('messages.php', {'action': 'send_image', 'image': base64Encode(await f.readAsBytes()), if (widget.clientId != null) 'user_id': widget.clientId});
        if (mounted && r['message'] is Map) setState(() => _messages = [..._messages, r['message'] as Map]);
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Widget _conversation(Map c) {
    final name = '${c['user_nom'] ?? c['nom'] ?? 'Client'}';
    final unread = int.tryParse('${c['unread_count']}') ?? 0;
    return Material(
      color: Colors.white,
      child: ListTile(
        leading: CircleAvatar(backgroundColor: p2gRed, child: Text(name.isEmpty ? 'C' : name[0].toUpperCase(), style: const TextStyle(color: Colors.white))),
        title: Text(name, style: TextStyle(fontWeight: unread > 0 ? FontWeight.w900 : FontWeight.w600)),
        subtitle: Text('${c['last_preview'] ?? ''}', maxLines: 1, overflow: TextOverflow.ellipsis),
        trailing: unread > 0 ? CircleAvatar(radius: 11, backgroundColor: p2gRed, child: Text('$unread', style: const TextStyle(fontSize: 11, color: Colors.white))) : null,
        onTap: () async {
          await Navigator.of(context).push(MaterialPageRoute(builder: (_) => MessagesScreen(back: true, clientId: int.parse('${c['user_id']}'), clientName: name)));
          if (mounted) _load(silent: true);
        },
      ),
    );
  }

  Widget _bubble(Map m) {
    final mine = m['is_mine'] == true;
    final product = m['product'];
    Widget child;
    if (product is Map) {
      child = ItemPreview(link: (pack: false, id: int.tryParse('${product['id']}') ?? 0), titre: '${product['nom']}');
    } else if (m['image_url'] != null) {
      final url = '${m['image_url']}';
      child = GestureDetector(
        onTap: () => showDialog<void>(context: context, builder: (c) => GestureDetector(onTap: () => Navigator.pop(c), child: InteractiveViewer(child: ProductImage(url: url, fit: BoxFit.contain)))),
        child: SizedBox(width: 200, height: 200, child: ProductImage(url: url, fit: BoxFit.contain)),
      );
    } else {
      child = MessageText(text: '${m['content'] ?? ''}', mine: mine);
    }
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: const BoxConstraints(maxWidth: 280),
        margin: const EdgeInsets.symmetric(vertical: 4),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        decoration: BoxDecoration(color: mine ? p2gRed : Colors.white, borderRadius: BorderRadius.circular(14)),
        child: child,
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
        } else if (_adminList) {
          body = _loading && _messages.isEmpty
              ? const Center(child: CircularProgressIndicator(color: p2gRed))
              : RefreshIndicator(
                  color: p2gRed,
                  onRefresh: () => _load(),
                  child: ListView(physics: const AlwaysScrollableScrollPhysics(), children: [
                    if (_error != null) Center(child: TextButton(onPressed: () => _load(), child: Text('$_error — Réessayer'))),
                    if (_messages.isEmpty && _error == null) const Padding(padding: EdgeInsets.all(40), child: Center(child: Text('Aucune conversation.'))),
                    for (final c in _messages) _conversation(c),
                  ]),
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
                        if (_error != null) Center(child: TextButton(onPressed: () => _load(), child: Text('$_error — Réessayer'))),
                      ],
                    ),
            ),
            Container(
              color: Colors.white,
              padding: const EdgeInsets.fromLTRB(4, 8, 4, 8),
              child: Row(children: [
                IconButton(onPressed: _sending ? null : _sendImages, icon: const Icon(Icons.add_photo_alternate_outlined, color: p2gRed)),
                Expanded(child: TextField(controller: _text, minLines: 1, maxLines: 4, decoration: const InputDecoration(hintText: 'Votre message', border: OutlineInputBorder(), isDense: true))),
                IconButton(onPressed: _sending ? null : _send, icon: const Icon(Icons.send, color: p2gRed)),
              ]),
            ),
          ]);
        }
        return Scaffold(
          backgroundColor: p2gBg,
          appBar: redBar(widget.clientName ?? (_adminList ? 'Conversations' : 'Messages'), back: widget.back, actions: [IconButton(onPressed: () => _load(), icon: const Icon(Icons.refresh))]),
          body: body,
        );
      },
    );
  }
}
