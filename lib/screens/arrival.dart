import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../ui.dart';

/// « Arrivée du colis » : même logique que l'ancienne application et le site.
class ArrivalCard extends StatefulWidget {
  const ArrivalCard({super.key, this.status, this.start, this.real, this.method, this.layaway = false, this.compact = false});
  final Object? status;
  final Object? start;
  final Object? real;
  final Object? method;
  final bool layaway;
  final bool compact;

  @override
  State<ArrivalCard> createState() => _ArrivalCardState();
}

class _ArrivalCardState extends State<ArrivalCard> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(Duration(seconds: widget.compact ? 60 : 1), (_) => setState(() {}));
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Widget _box(Color c, IconData icon, List<String> lines) => Container(
        width: double.infinity,
        padding: EdgeInsets.all(widget.compact ? 8 : 14),
        decoration: BoxDecoration(color: c.withValues(alpha: 0.06), borderRadius: BorderRadius.circular(12), border: Border.all(color: c.withValues(alpha: 0.25))),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(icon, size: widget.compact ? 15 : 18, color: c),
          const SizedBox(width: 8),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              for (final l in lines) Text(l, style: TextStyle(fontSize: widget.compact ? 11.5 : 13, fontWeight: FontWeight.w600, color: c, height: 1.4)),
            ]),
          ),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final method = '${widget.method ?? ''}'.toLowerCase();
    final realText = '${widget.real ?? ''}'.trim();
    final start = DateTime.tryParse('${widget.start ?? ''}');
    DateTime? end;
    if (realText.isNotEmpty) {
      end = DateTime.tryParse(realText);
    } else if (start != null) {
      final days = const {'avion': 25, 'express': 8, 'bateau': 70}[method];
      if (days != null) end = start.add(Duration(days: days));
    }
    final left = end?.difference(DateTime.now());
    final daysLeft = left == null ? null : (left.inSeconds / 86400).ceil();
    final status = '${widget.status ?? ''}'.toLowerCase().trim();
    final finished = widget.layaway ? (left != null && left <= Duration.zero) : (status == 'terminée' || status == 'terminee');
    if (finished) {
      return _box(const Color(0xFF27AE60), Icons.check_circle, [widget.compact ? 'Colis livré' : 'Votre colis a été livré, merci pour votre confiance. Prix2Gros !']);
    }
    if (daysLeft != null && ((method == 'bateau' && daysLeft <= 5) || (method == 'avion' && daysLeft <= 3))) {
      return _box(const Color(0xFF2980B9), Icons.business_outlined, [widget.compact ? 'En dédouanement à Abidjan' : 'Votre colis est à Abidjan et est en cours de dédouanement. Vous serez contacté une fois le dédouanement terminé.']);
    }
    if (end == null || left == null) return _box(p2gTextLight, Icons.help_outline, ['Estimation indisponible (expédition non spécifiée)']);

    const months = ['janvier', 'février', 'mars', 'avril', 'mai', 'juin', 'juillet', 'août', 'septembre', 'octobre', 'novembre', 'décembre'];
    String two(int n) => n.toString().padLeft(2, '0');
    final date = '${two(end.day)} ${months[end.month - 1]} ${end.year}';
    final countdown = left > Duration.zero
        ? '⏳ ${left.inDays}j ${two(left.inHours % 24)}h ${two(left.inMinutes % 60)}m ${widget.compact ? '' : '${two(left.inSeconds % 60)}s '}restants'
        : "Date d'estimation atteinte";
    return _box(method == 'avion' ? const Color(0xFF2980B9) : const Color(0xFF16A085), method == 'avion' ? Icons.flight : Icons.directions_boat, [
      "${realText.isNotEmpty ? "Mise à jour de la nouvelle date d'arrivée" : 'Arrivée estimée'} : $date",
      if (!widget.compact && method == 'bateau' && realText.isEmpty) "La date exacte d'arrivée vous sera communiquée dès que le bateau aura quitté la Chine. En attendant, voici une estimation :",
      countdown,
    ]);
  }
}
