import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../api.dart';
import '../state.dart';
import '../ui.dart';

const _border = Color(0xFFE9ECEF);

class Pays {
  Pays(this.label, this.flag, this.code);
  final String label;
  final String flag;
  final String code;
}

List<Pays>? _paysCache;

Future<List<Pays>> loadPays(BuildContext context) async {
  if (_paysCache != null) return _paysCache!;
  final raw = await DefaultAssetBundle.of(context).loadString('assets/data/pays.txt');
  _paysCache = raw
      .split('\n')
      .where((l) => l.trim().isNotEmpty)
      .map((l) {
        final p = l.split('|');
        return Pays(p[0], p[1], p[2]);
      })
      .toList();
  return _paysCache!;
}

/// Écran Connexion / Inscription / Mot de passe oublié. Renvoie true à la fermeture si connecté.
class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

enum _Mode { login, register, forgot1, forgot2, forgot3 }

class _AuthScreenState extends State<AuthScreen> {
  _Mode _mode = _Mode.login;
  bool _busy = false;
  bool _showPw = false;

  final _identifier = TextEditingController();
  final _nom = TextEditingController();
  final _tel = TextEditingController();
  final _email = TextEditingController();
  final _pw = TextEditingController();
  final _pw2 = TextEditingController();
  final _parrain = TextEditingController();
  final _gameRef = TextEditingController();
  final _code = TextEditingController();
  String _indicatif = '+225';

  // Mot de passe oublié
  bool _forgotPhone = true;
  String _forgotIndicatif = '+225';
  String _resetIdentifier = '';
  String _maskedInfo = '';

  @override
  void dispose() {
    for (final c in [_identifier, _nom, _tel, _email, _pw, _pw2, _parrain, _gameRef, _code]) {
      c.dispose();
    }
    super.dispose();
  }

  void _err(String title, String msg) {
    showDialog<void>(
      context: context,
      builder: (c) => AlertDialog(title: Text(title), content: Text(msg), actions: [TextButton(onPressed: () => Navigator.pop(c), child: const Text('OK'))]),
    );
  }

  void _done() {
    if (mounted) Navigator.of(context).pop(true);
  }

  Future<void> _login() async {
    if (_identifier.text.trim().isEmpty || _pw.text.isEmpty) return _err('Erreur', 'Identifiant et mot de passe requis');
    setState(() => _busy = true);
    final e = await Session.instance.login(_identifier.text.trim(), _pw.text);
    if (!mounted) return;
    setState(() => _busy = false);
    e == null ? _done() : _err('Connexion échouée', e);
  }

  Future<void> _register() async {
    if (_nom.text.trim().isEmpty || _email.text.trim().isEmpty || _pw.text.isEmpty) return _err('Erreur', 'Nom, email et mot de passe requis');
    if (_tel.text.trim().isEmpty) return _err('Erreur', 'Le numéro de téléphone est obligatoire');
    if (_pw.text != _pw2.text) return _err('Erreur', 'Les mots de passe ne correspondent pas');
    if (_pw.text.length < 8) return _err('Erreur', 'Mot de passe minimum 8 caractères');
    setState(() => _busy = true);
    final e = await Session.instance.register({
      'nom': _nom.text.trim(),
      'email': _email.text.trim(),
      'telephone': _tel.text.trim(),
      'indicatif': _indicatif,
      'password': _pw.text,
      'confirm_password': _pw2.text,
      'code_parrain': _parrain.text.toUpperCase(),
      'game_ref': _gameRef.text.toUpperCase(),
    });
    if (!mounted) return;
    setState(() => _busy = false);
    e == null ? _done() : _err('Inscription échouée', e);
  }

  Future<void> _forgot1() async {
    String ident;
    if (_forgotPhone) {
      final t = _tel.text.trim();
      if (t.isEmpty) return _err('Erreur', 'Saisissez votre numéro de téléphone');
      ident = _forgotIndicatif + t;
    } else {
      ident = _identifier.text.trim();
      if (ident.isEmpty) return _err('Erreur', 'Saisissez votre email');
    }
    setState(() => _busy = true);
    final r = await Api.instance.auth({'action': 'forgot_password', 'identifier': ident});
    if (!mounted) return;
    setState(() => _busy = false);
    if (r['success'] == true) {
      _resetIdentifier = ident;
      final phone = (r['phone_masked'] ?? '').toString();
      final mail = (r['email_masked'] ?? '').toString();
      _maskedInfo = r['via_whatsapp'] == true && phone.isNotEmpty ? 'WhatsApp $phone' : (mail.isNotEmpty ? mail : phone);
      _code.clear();
      setState(() => _mode = _Mode.forgot2);
    } else {
      _err('Erreur', (r['error'] ?? "Impossible d'envoyer le code").toString());
    }
  }

  Future<void> _forgot2() async {
    if (_code.text.length != 6) return _err('Erreur', 'Saisissez le code à 6 chiffres');
    setState(() => _busy = true);
    final r = await Api.instance.auth({'action': 'verify_reset_code', 'identifier': _resetIdentifier, 'code': _code.text});
    if (!mounted) return;
    setState(() => _busy = false);
    if (r['success'] == true) {
      _pw.clear();
      _pw2.clear();
      setState(() => _mode = _Mode.forgot3);
    } else {
      _err('Code invalide', (r['error'] ?? 'Code incorrect ou expiré').toString());
    }
  }

  Future<void> _forgot3() async {
    if (_pw.text.length < 8) return _err('Erreur', 'Mot de passe minimum 8 caractères');
    if (_pw.text != _pw2.text) return _err('Erreur', 'Les mots de passe ne correspondent pas');
    setState(() => _busy = true);
    final e = await Session.instance.resetPassword(_resetIdentifier, _code.text, _pw.text);
    if (!mounted) return;
    setState(() => _busy = false);
    if (e != null) return _err('Erreur', e);
    if (Session.instance.isLoggedIn) {
      _done();
    } else {
      setState(() => _mode = _Mode.login);
    }
  }

  Future<String?> _pickPays(String current) async {
    final all = await loadPays(context);
    if (!mounted) return null;
    return showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (c) => _PaysSheet(all: all, current: current),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: p2gRed,
        foregroundColor: Colors.white,
        title: Text(_mode == _Mode.login || _mode == _Mode.register ? 'Connexion' : 'Mot de passe oublié', style: const TextStyle(fontWeight: FontWeight.w800, color: Colors.white)),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 40, 24, 60),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        child: Column(children: [
          if (_mode == _Mode.login || _mode == _Mode.register) ...[
            Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(color: p2gRed, borderRadius: BorderRadius.circular(20)),
              child: const Icon(Icons.storefront, size: 32, color: Colors.white),
            ),
            const SizedBox(height: 12),
            const Text('Prix2Gros', style: TextStyle(fontSize: 28, fontWeight: FontWeight.w900, color: p2gRed)),
            const Text('Votre boutique en ligne', style: TextStyle(fontSize: 13, color: p2gTextLight)),
            const SizedBox(height: 32),
            _tabs(),
            const SizedBox(height: 20),
          ],
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), boxShadow: const [BoxShadow(color: Color(0x1A000000), blurRadius: 6, offset: Offset(0, 2))]),
            child: switch (_mode) {
              _Mode.login => _loginForm(),
              _Mode.register => _registerForm(),
              _Mode.forgot1 => _forgot1Form(),
              _Mode.forgot2 => _forgot2Form(),
              _Mode.forgot3 => _forgot3Form(),
            },
          ),
        ]),
      ),
    );
  }

  Widget _tabs() {
    Widget tab(String t, _Mode m) {
      final on = _mode == m;
      return Expanded(
        child: GestureDetector(
          onTap: () => setState(() => _mode = m),
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 10),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: on ? Colors.white : Colors.transparent,
              borderRadius: BorderRadius.circular(10),
              boxShadow: on ? const [BoxShadow(color: Color(0x1A000000), blurRadius: 3, offset: Offset(0, 1))] : null,
            ),
            child: Text(t, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: on ? p2gRed : p2gTextLight)),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(color: p2gBg, borderRadius: BorderRadius.circular(12)),
      child: Row(children: [tab('Connexion', _Mode.login), tab('Inscription', _Mode.register)]),
    );
  }

  Widget _label(String t) => Padding(padding: const EdgeInsets.only(top: 12, bottom: 5), child: Align(alignment: Alignment.centerLeft, child: Text(t, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: p2gTextLight))));

  InputDecoration _dec(String hint) => InputDecoration(
        hintText: hint,
        hintStyle: const TextStyle(color: p2gTextLight),
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: _border, width: 1.5)),
        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: p2gRed, width: 1.5)),
      );

  Widget _field(TextEditingController c, String hint, {TextInputType? type, bool obscure = false, TextCapitalization cap = TextCapitalization.none, int? maxLen}) =>
      TextField(controller: c, decoration: _dec(hint).copyWith(counterText: ''), keyboardType: type, obscureText: obscure, textCapitalization: cap, maxLength: maxLen, autocorrect: false);

  Widget _pwField(TextEditingController c) => Row(children: [
        Expanded(child: _field(c, '••••••••', obscure: !_showPw)),
        const SizedBox(width: 8),
        InkWell(
          onTap: () => setState(() => _showPw = !_showPw),
          child: Container(padding: const EdgeInsets.all(12), decoration: BoxDecoration(border: Border.all(color: _border, width: 1.5), borderRadius: BorderRadius.circular(10)), child: Icon(_showPw ? Icons.visibility_off : Icons.visibility, size: 20, color: p2gTextLight)),
        ),
      ]);

  Widget _phoneRow(TextEditingController c, String indicatif, ValueChanged<String> onPick) {
    return Row(children: [
      InkWell(
        onTap: () async {
          final r = await _pickPays(indicatif);
          if (r != null) onPick(r);
        },
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
          decoration: BoxDecoration(border: Border.all(color: _border, width: 1.5), borderRadius: BorderRadius.circular(10)),
          child: Row(children: [
            FutureBuilder<List<Pays>>(
              future: loadPays(context),
              builder: (c, s) {
                final p = s.data?.where((x) => x.code == indicatif).toList();
                return Text(p != null && p.isNotEmpty ? p.first.flag : '🏳️', style: const TextStyle(fontSize: 20));
              },
            ),
            const SizedBox(width: 4),
            Text(indicatif, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: p2gText)),
            const Icon(Icons.keyboard_arrow_down, size: 14, color: p2gTextLight),
          ]),
        ),
      ),
      const SizedBox(width: 8),
      Expanded(child: _field(c, '0700000000', type: TextInputType.phone)),
    ]);
  }

  Widget _submit(String t, VoidCallback onTap) => Padding(
        padding: const EdgeInsets.only(top: 20),
        child: SizedBox(
          width: double.infinity,
          child: FilledButton(
            style: FilledButton.styleFrom(backgroundColor: p2gRed, padding: const EdgeInsets.symmetric(vertical: 15), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
            onPressed: _busy ? null : onTap,
            child: _busy ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : Text(t, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
          ),
        ),
      );

  Widget _linkBtn(String t, VoidCallback onTap) => Padding(
        padding: const EdgeInsets.only(top: 12),
        child: GestureDetector(onTap: onTap, child: Text(t, style: const TextStyle(color: p2gRed, fontSize: 13, fontWeight: FontWeight.w600))),
      );

  Widget _loginForm() => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _label('Email ou téléphone *'),
        _field(_identifier, 'email@exemple.com ou +2250700000000', type: TextInputType.emailAddress),
        _label('Mot de passe *'),
        _pwField(_pw),
        _submit('Se connecter', _login),
        Center(child: _linkBtn('Mot de passe oublié ?', () => setState(() => _mode = _Mode.forgot1))),
      ]);

  Widget _registerForm() => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _label('Nom complet *'),
        _field(_nom, 'Jean Dupont', cap: TextCapitalization.words),
        _label('Téléphone (WhatsApp) *'),
        _phoneRow(_tel, _indicatif, (v) => setState(() => _indicatif = v)),
        _label('Email *'),
        _field(_email, 'votre@email.com', type: TextInputType.emailAddress),
        _label('Mot de passe *'),
        _pwField(_pw),
        const Padding(padding: EdgeInsets.only(top: 3), child: Text('Minimum 8 caractères', style: TextStyle(fontSize: 11, color: p2gTextLight))),
        _label('Confirmer le mot de passe *'),
        _field(_pw2, '••••••••', obscure: !_showPw),
        _label('Code parrainage (facultatif)'),
        _field(_parrain, 'Ex: AB12CD34', cap: TextCapitalization.characters),
        _label('Code parrainage jeu (facultatif)'),
        _field(_gameRef, 'Ex: AB12CD34', cap: TextCapitalization.characters),
        _submit("S'inscrire", _register),
      ]);

  Widget _forgot1Form() => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Center(child: Text('Mot de passe oublié', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: p2gText))),
        const SizedBox(height: 8),
        const Center(child: Text('Choisissez comment recevoir votre code', style: TextStyle(fontSize: 13, color: p2gTextLight))),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(color: p2gBg, borderRadius: BorderRadius.circular(10)),
          child: Row(children: [
            for (final e in [(true, 'WhatsApp'), (false, 'Email')])
              Expanded(
                child: GestureDetector(
                  onTap: () => setState(() => _forgotPhone = e.$1),
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 9),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: _forgotPhone == e.$1 ? Colors.white : Colors.transparent, borderRadius: BorderRadius.circular(8)),
                    child: Text(e.$2, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: _forgotPhone == e.$1 ? p2gRed : p2gTextLight)),
                  ),
                ),
              ),
          ]),
        ),
        if (_forgotPhone) ...[
          _label('Numéro de téléphone (WhatsApp) *'),
          _phoneRow(_tel, _forgotIndicatif, (v) => setState(() => _forgotIndicatif = v)),
        ] else ...[
          _label('Email *'),
          _field(_identifier, 'email@exemple.com', type: TextInputType.emailAddress),
        ],
        _submit('Envoyer le code', _forgot1),
        Center(child: _linkBtn('← Retour à la connexion', () => setState(() => _mode = _Mode.login))),
      ]);

  Widget _forgot2Form() => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Center(child: Text('Vérification', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: p2gText))),
        const SizedBox(height: 8),
        Center(child: Text('Un code à 6 chiffres a été envoyé sur $_maskedInfo', textAlign: TextAlign.center, style: const TextStyle(fontSize: 13, color: p2gTextLight, height: 1.5))),
        _label('Code de vérification *'),
        TextField(
          controller: _code,
          decoration: _dec('000000').copyWith(counterText: ''),
          keyboardType: TextInputType.number,
          maxLength: 6,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w900, letterSpacing: 12, color: p2gRed),
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        ),
        Center(
          child: TextButton.icon(
            onPressed: () async {
              final d = await Clipboard.getData('text/plain');
              final t = (d?.text ?? '').replaceAll(RegExp(r'\D'), '');
              if (t.length >= 6) {
                setState(() => _code.text = t.substring(0, 6));
              } else if (mounted) {
                _err('Presse-papiers vide', 'Aucun code trouvé dans le presse-papiers.');
              }
            },
            icon: const Icon(Icons.content_paste, size: 16, color: p2gRed),
            label: const Text('Coller le code', style: TextStyle(color: p2gRed, fontWeight: FontWeight.w600)),
          ),
        ),
        _submit('Vérifier le code', _forgot2),
        Center(child: _linkBtn('Renvoyer le code', _forgot1)),
        Center(child: _linkBtn('← Retour', () => setState(() => _mode = _Mode.forgot1))),
      ]);

  Widget _forgot3Form() => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Center(child: Text('Nouveau mot de passe', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: p2gText))),
        const SizedBox(height: 8),
        const Center(child: Text('Choisissez un nouveau mot de passe sécurisé', style: TextStyle(fontSize: 13, color: p2gTextLight))),
        _label('Nouveau mot de passe *'),
        _pwField(_pw),
        const Padding(padding: EdgeInsets.only(top: 3), child: Text('Minimum 8 caractères', style: TextStyle(fontSize: 11, color: p2gTextLight))),
        _label('Confirmer le mot de passe *'),
        _field(_pw2, '••••••••', obscure: !_showPw),
        _submit('Réinitialiser', _forgot3),
      ]);
}

class _PaysSheet extends StatefulWidget {
  const _PaysSheet({required this.all, required this.current});
  final List<Pays> all;
  final String current;

  @override
  State<_PaysSheet> createState() => _PaysSheetState();
}

class _PaysSheetState extends State<_PaysSheet> {
  String _q = '';

  @override
  Widget build(BuildContext context) {
    final q = _q.toLowerCase();
    final list = q.isEmpty ? widget.all : widget.all.where((p) => p.label.toLowerCase().contains(q) || p.code.contains(q)).toList();
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SizedBox(
        height: MediaQuery.of(context).size.height * 0.85,
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(children: [
            const Text('Choisir le pays', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: p2gText)),
            const SizedBox(height: 12),
            TextField(
              decoration: InputDecoration(
                hintText: 'Rechercher un pays...',
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: _border, width: 1.5)),
                focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: p2gRed, width: 1.5)),
              ),
              onChanged: (v) => setState(() => _q = v),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: ListView.builder(
                itemCount: list.length,
                itemBuilder: (c, i) {
                  final p = list[i];
                  final on = p.code == widget.current;
                  return InkWell(
                    onTap: () => Navigator.pop(context, p.code),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 12),
                      decoration: BoxDecoration(color: on ? const Color(0x26F42906) : null, borderRadius: BorderRadius.circular(10)),
                      child: Row(children: [
                        Text(p.flag, style: const TextStyle(fontSize: 22)),
                        const SizedBox(width: 10),
                        Expanded(child: Text(p.label, style: TextStyle(fontSize: 15, color: on ? p2gRed : p2gText, fontWeight: on ? FontWeight.w700 : FontWeight.w400))),
                        Text(p.code, style: const TextStyle(fontSize: 13, color: p2gTextLight, fontWeight: FontWeight.w600)),
                      ]),
                    ),
                  );
                },
              ),
            ),
            SizedBox(
              width: double.infinity,
              child: TextButton(style: TextButton.styleFrom(backgroundColor: p2gBg, padding: const EdgeInsets.symmetric(vertical: 12)), onPressed: () => Navigator.pop(context), child: const Text('Fermer', style: TextStyle(color: p2gRed, fontWeight: FontWeight.w700, fontSize: 15))),
            ),
          ]),
        ),
      ),
    );
  }
}
