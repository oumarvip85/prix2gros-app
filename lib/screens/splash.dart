import 'dart:math' as math;
import 'dart:ui' show PathMetric;

import 'package:material_ui/material_ui.dart';

import '../push.dart';
import 'shell.dart';

const _orange = Color(0xFFFF3901);
const _ink = Color(0xFF1C1A19);

/// Écran de démarrage animé : icônes flottantes, logo, nom lettre par lettre et trajet Chine → Côte d'Ivoire.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> with TickerProviderStateMixin {
  late final AnimationController _intro = AnimationController(vsync: this, duration: const Duration(seconds: 7));
  late final AnimationController _float = AnimationController(vsync: this, duration: const Duration(milliseconds: 2400))..repeat();
  bool _left = false;

  // position (-1..1), icône, couleur, départ de l'apparition
  static const _chips = [
    (-0.78, -0.82, Icons.shopping_bag_rounded, _orange, 0.05),
    (0.74, -0.88, Icons.local_offer_rounded, Color(0xFF5B4BD6), 0.10),
    (-0.90, -0.36, Icons.inventory_2_rounded, Color(0xFF0769B5), 0.15),
    (0.90, -0.44, Icons.directions_boat_rounded, Color(0xFF0B8F6A), 0.20),
    (-0.68, 0.30, Icons.local_shipping_rounded, Color(0xFFF39C12), 0.25),
    (0.72, 0.26, Icons.payments_rounded, Color(0xFFE84393), 0.30),
  ];

  static const _slogans = [
    (Icons.factory_rounded, 'Directement depuis la Chine'),
    (Icons.sell_rounded, 'Des prix de gros pour tous'),
    (Icons.verified_rounded, 'Payez facilement avec Wave'),
  ];

  @override
  void initState() {
    super.initState();
    _intro.forward().whenComplete(_leave);
  }

  void _leave() {
    if (_left || !mounted) return;
    _left = true;
    startPush();
    Navigator.of(context).pushReplacement(PageRouteBuilder<void>(
      transitionDuration: const Duration(milliseconds: 400),
      pageBuilder: (_, _, _) => const Shell(),
      transitionsBuilder: (_, a, _, child) => FadeTransition(opacity: a, child: child),
    ));
  }

  @override
  void dispose() {
    _intro.dispose();
    _float.dispose();
    super.dispose();
  }

  // Les apparitions gardent leur rythme (repères sur 3,8 s) alors que l'écran dure 7 s.
  double _at(double from, double to, [Curve curve = Curves.easeOut]) => Interval(from * 3.8 / 7, to * 3.8 / 7, curve: curve).transform(_intro.value);

  /// L'avion vole presque toute la durée.
  double get _flight => const Interval(0.08, 0.97, curve: Curves.easeInOutSine).transform(_intro.value);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _leave,
        child: AnimatedBuilder(
          animation: Listenable.merge([_intro, _float]),
          builder: (context, _) => Stack(children: [
            const Positioned(top: -110, right: -90, child: _Circle(280, Color(0x14FF3901))),
            const Positioned(bottom: -130, left: -100, child: _Circle(320, Color(0x14FF3901))),
            SafeArea(
              child: Column(children: [
                Expanded(flex: 7, child: _hero()),
                _name(),
                const SizedBox(height: 14),
                _slogan(),
                const SizedBox(height: 8),
                Expanded(flex: 3, child: _route()),
                Padding(
                  padding: const EdgeInsets.fromLTRB(80, 0, 80, 28),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: LinearProgressIndicator(value: _intro.value, minHeight: 5, color: _orange, backgroundColor: const Color(0x22FF3901)),
                  ),
                ),
              ]),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _hero() => Padding(
        padding: const EdgeInsets.all(20),
        child: Stack(children: [
          for (var i = 0; i < _chips.length; i++)
            Align(
              alignment: Alignment(_chips[i].$1, _chips[i].$2),
              child: Transform.translate(
                offset: Offset(0, 7 * math.sin(_float.value * 2 * math.pi + i * 1.3)),
                child: Transform.scale(
                  scale: _at(_chips[i].$5, _chips[i].$5 + 0.25, Curves.easeOutBack),
                  child: Container(
                    width: 56,
                    height: 56,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(18),
                      boxShadow: [BoxShadow(color: _chips[i].$4.withValues(alpha: 0.25), blurRadius: 16, offset: const Offset(0, 8))],
                    ),
                    child: Icon(_chips[i].$3, size: 28, color: _chips[i].$4),
                  ),
                ),
              ),
            ),
          Align(
            alignment: const Alignment(0, -0.2),
            child: Transform.scale(
              scale: 0.6 + 0.4 * _at(0, 0.3, Curves.elasticOut),
              child: DecoratedBox(
                decoration: BoxDecoration(borderRadius: BorderRadius.circular(34), boxShadow: const [BoxShadow(color: Color(0x55FF3901), blurRadius: 34, offset: Offset(0, 14))]),
                child: Image.asset('assets/logo/icon.png', width: 138, height: 138),
              ),
            ),
          ),
        ]),
      );

  Widget _name() {
    const text = 'Prix2Gros';
    return Semantics(
      label: text,
      excludeSemantics: true,
      child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        for (var i = 0; i < text.length; i++)
          Opacity(
            opacity: _at(0.18 + i * 0.035, 0.30 + i * 0.035),
            child: Transform.translate(
              offset: Offset(0, 24 * (1 - _at(0.18 + i * 0.035, 0.34 + i * 0.035, Curves.easeOutBack))),
              child: Text(text[i], style: TextStyle(fontSize: 42, fontWeight: FontWeight.w900, color: text[i] == '2' ? _orange : _ink)),
            ),
          ),
      ]),
    );
  }

  Widget _slogan() {
    final t = ((_intro.value - 0.22) / 0.78).clamp(0.0, 0.999);
    final s = _slogans[(t * _slogans.length).floor()];
    return Opacity(
      opacity: _at(0.4, 0.5),
      child: SizedBox(
        height: 28,
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 250),
          transitionBuilder: (child, a) => FadeTransition(opacity: a, child: SlideTransition(position: Tween(begin: const Offset(0, 0.6), end: Offset.zero).animate(a), child: child)),
          child: Row(key: ValueKey(s.$2), mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(s.$1, size: 20, color: _orange),
            const SizedBox(width: 8),
            Flexible(child: Text(s.$2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: _ink))),
          ]),
        ),
      ),
    );
  }

  Widget _route() => LayoutBuilder(builder: (context, c) {
        final path = _arc(c.biggest);
        final m = path.computeMetrics().first;
        final at = m.getTangentForOffset(m.length * _flight)!;
        return Stack(children: [
          Positioned.fill(child: CustomPaint(painter: _RoutePainter(_flight))),
          Positioned(
            left: at.position.dx - 15,
            top: at.position.dy - 15,
            child: Transform.rotate(angle: math.pi / 2 - at.angle, child: const Icon(Icons.flight_rounded, size: 30, color: _orange)),
          ),
          Positioned(left: 16, bottom: 4, child: _place(Icons.factory_rounded, 'Chine')),
          Positioned(right: 16, bottom: 4, child: _place(Icons.home_rounded, "Côte d'Ivoire")),
        ]);
      });

  Widget _place(IconData icon, String label) => Column(children: [
        Icon(icon, size: 24, color: _ink),
        Text(label, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: _ink)),
      ]);
}

Path _arc(Size s) => Path()
  ..moveTo(52, s.height - 46)
  ..quadraticBezierTo(s.width / 2, -s.height * 0.25, s.width - 52, s.height - 46);

class _RoutePainter extends CustomPainter {
  const _RoutePainter(this.progress);
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final PathMetric m = _arc(size).computeMetrics().first;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    for (var d = 0.0; d < m.length; d += 14) {
      paint.color = d < m.length * progress ? _orange : const Color(0x33FF3901);
      canvas.drawPath(m.extractPath(d, math.min(d + 7, m.length)), paint);
    }
  }

  @override
  bool shouldRepaint(_RoutePainter old) => old.progress != progress;
}

class _Circle extends StatelessWidget {
  const _Circle(this.size, this.color);
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(width: size, height: size, decoration: BoxDecoration(color: color, shape: BoxShape.circle));
}
