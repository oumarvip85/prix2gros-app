import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../ui.dart';
import 'common.dart';

/// Coordonnées reprises de l'ancienne application.
const _contacts = [
  (Icons.mail_outline, 'Email', 'infosprix2gros@gmail.com', 'mailto:infosprix2gros@gmail.com'),
  (Icons.chat_outlined, 'WhatsApp', '+225 07 59 26 06 52', 'https://wa.me/2250759260652'),
  (Icons.call_outlined, 'Appel — Numéro 1', '+225 07 59 26 06 52', 'tel:+2250759260652'),
  (Icons.call_outlined, 'Appel — Numéro 2', '+225 01 01 08 70 27', 'tel:+2250101087027'),
];

class ContactScreen extends StatelessWidget {
  const ContactScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: p2gBg,
      appBar: redBar('Support', back: true),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        for (final c in _contacts)
          card(onTap: () async {
            var ok = false;
            try {
              ok = await launchUrl(Uri.parse(c.$4), mode: LaunchMode.externalApplication);
            } catch (_) {}
            if (!ok && context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(c.$3)));
          }, [
            Row(children: [
              Icon(c.$1, color: p2gRed),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(c.$2, style: const TextStyle(fontSize: 13, color: p2gTextLight)),
                  Text(c.$3, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: p2gText)),
                ]),
              ),
              const Icon(Icons.chevron_right, size: 18, color: p2gTextLight),
            ]),
          ]),
      ]),
    );
  }
}
