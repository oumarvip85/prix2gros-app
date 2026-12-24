import 'package:material_ui/material_ui.dart';

import '../ui.dart';

/// Écran provisoire pour les rubriques pas encore reprises de l'ancienne application.
class SoonScreen extends StatelessWidget {
  const SoonScreen({super.key, required this.title, required this.icon});
  final String title;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: p2gBg,
      appBar: redBar(title),
      body: Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 64, color: const Color(0xFFB2BEC3)),
          const SizedBox(height: 12),
          const Text('Bientôt disponible dans la nouvelle version.', style: TextStyle(color: p2gTextLight)),
        ]),
      ),
    );
  }
}
