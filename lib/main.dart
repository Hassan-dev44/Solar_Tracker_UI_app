import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'home.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(SystemUiOverlayStyle.light);
  runApp(const SolarTrackerApp());
}

const Color kTeal = Color(0xFF2DD4BF);
const Color kBg1 = Color(0xFF07101C);
const Color kBg2 = Color(0xFF0B2A33);

const String kUni = 'University of Engineering and Technology Lahore (New Campus)';
const String kSupervisor = 'Mr. Farhan Butt';
const List<List<String>> kTeam = [
  ['Hassan Raza', '2024-EE-302'],
  ['Sufyan', '2024-EE-335'],
  ['Gulam Qadir', '2024-EE-309'],
];

class SolarTrackerApp extends StatelessWidget {
  const SolarTrackerApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Solar Tracker Test Bench',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF0F766E),
          brightness: Brightness.dark,
        ),
        useMaterial3: true,
        scaffoldBackgroundColor: Colors.transparent,
        cardTheme: CardTheme(
          color: const Color(0xFF0D1B2A).withOpacity(0.85),
          elevation: 6,
          shadowColor: kTeal.withOpacity(0.25),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: BorderSide(color: kTeal.withOpacity(0.35)),
          ),
        ),
      ),
      home: const SplashPage(),
    );
  }
}

class GradientBg extends StatelessWidget {
  final Widget child;
  const GradientBg({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [kBg1, kBg2, kBg1],
        ),
      ),
      child: child,
    );
  }
}

class Reveal extends StatelessWidget {
  final int index;
  final Widget child;
  const Reveal({super.key, required this.index, required this.child});

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: 500 + index * 150),
      curve: Curves.easeOutCubic,
      builder: (_, v, c) => Opacity(
        opacity: v,
        child: Transform.translate(offset: Offset(0, 40 * (1 - v)), child: c),
      ),
      child: child,
    );
  }
}

class SolarLogo extends StatelessWidget {
  final double size;
  const SolarLogo({super.key, required this.size});

  @override
  Widget build(BuildContext context) {
    return CustomPaint(size: Size(size, size), painter: _LogoPainter());
  }
}

class _LogoPainter extends CustomPainter {
  @override
  void paint(Canvas c, Size s) {
    final w = s.width, h = s.height;
    final rect = Offset.zero & s;
    final center = Offset(w / 2, h / 2);

    c.drawCircle(
      center,
      w / 2,
      Paint()
        ..shader = const RadialGradient(
          colors: [Color(0xFF0E4450), Color(0xFF07101C)],
        ).createShader(rect),
    );
    c.drawCircle(
      center,
      w / 2 - 2,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = w * 0.012
        ..color = kTeal,
    );

    final trace = Paint()
      ..color = kTeal
      ..strokeWidth = w * 0.014
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    final dot = Paint()..color = kTeal;
    final paths = [
      [Offset(w * 0.12, h * 0.86), Offset(w * 0.30, h * 0.86), Offset(w * 0.36, h * 0.80)],
      [Offset(w * 0.88, h * 0.86), Offset(w * 0.70, h * 0.86), Offset(w * 0.64, h * 0.80)],
      [Offset(w * 0.08, h * 0.68), Offset(w * 0.18, h * 0.68), Offset(w * 0.24, h * 0.62)],
      [Offset(w * 0.92, h * 0.68), Offset(w * 0.82, h * 0.68), Offset(w * 0.76, h * 0.62)],
    ];
    for (final p in paths) {
      final path = Path()..moveTo(p[0].dx, p[0].dy);
      for (final pt in p.skip(1)) {
        path.lineTo(pt.dx, pt.dy);
      }
      c.drawPath(path, trace);
      c.drawCircle(p[0], w * 0.018, dot);
    }

    final sunC = Offset(w * 0.70, h * 0.27);
    final sunR = w * 0.10;
    c.drawCircle(
      sunC,
      sunR * 1.8,
      Paint()
        ..color = const Color(0xFFFDE047).withOpacity(0.45)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, w * 0.06),
    );
    final yellow = Paint()
      ..color = const Color(0xFFFDE047)
      ..strokeWidth = w * 0.016
      ..strokeCap = StrokeCap.round;
    c.drawCircle(sunC, sunR, yellow);
    for (int i = 0; i < 12; i++) {
      final a = i * math.pi / 6;
      c.drawLine(
        sunC + Offset(math.cos(a), math.sin(a)) * (sunR * 1.3),
        sunC + Offset(math.cos(a), math.sin(a)) * (sunR * 1.8),
        yellow,
      );
    }

    final bl = Offset(w * 0.22, h * 0.78);
    final br = Offset(w * 0.78, h * 0.78);
    final tr = Offset(w * 0.70, h * 0.44);
    final tl = Offset(w * 0.30, h * 0.44);
    final panel = Path()
      ..moveTo(bl.dx, bl.dy)
      ..lineTo(br.dx, br.dy)
      ..lineTo(tr.dx, tr.dy)
      ..lineTo(tl.dx, tl.dy)
      ..close();
    c.drawPath(
      panel,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF2563EB), Color(0xFF1E3A8A)],
        ).createShader(rect),
    );
    final grid = Paint()
      ..color = const Color(0xFFA5D8FF)
      ..strokeWidth = w * 0.01;
    for (int i = 1; i < 4; i++) {
      final t = i / 4;
      c.drawLine(Offset.lerp(tl, tr, t)!, Offset.lerp(bl, br, t)!, grid);
    }
    for (int i = 1; i < 3; i++) {
      final t = i / 3;
      c.drawLine(Offset.lerp(tl, bl, t)!, Offset.lerp(tr, br, t)!, grid);
    }
    c.drawPath(
      panel,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = w * 0.014
        ..color = const Color(0xFFD6F0FF),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class SplashPage extends StatefulWidget {
  const SplashPage({super.key});

  @override
  State<SplashPage> createState() => _SplashPageState();
}

class _SplashPageState extends State<SplashPage> with TickerProviderStateMixin {
  late final AnimationController _ctrl;
  late final AnimationController _pulse;
  late final Animation<double> _logoScale;
  late final Animation<double> _logoFade;
  late final Animation<double> _titleFade;
  late final Animation<Offset> _titleSlide;
  late final Animation<double> _subFade;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 2600));
    _pulse = AnimationController(vsync: this, duration: const Duration(seconds: 2))
      ..repeat(reverse: true);

    _logoScale = Tween<double>(begin: 0.2, end: 1.0).animate(
      CurvedAnimation(parent: _ctrl, curve: const Interval(0.0, 0.5, curve: Curves.elasticOut)),
    );
    _logoFade = CurvedAnimation(parent: _ctrl, curve: const Interval(0.0, 0.3));
    _titleFade = CurvedAnimation(parent: _ctrl, curve: const Interval(0.45, 0.75));
    _titleSlide = Tween<Offset>(begin: const Offset(0, 0.6), end: Offset.zero).animate(
      CurvedAnimation(parent: _ctrl, curve: const Interval(0.45, 0.75, curve: Curves.easeOutCubic)),
    );
    _subFade = CurvedAnimation(parent: _ctrl, curve: const Interval(0.7, 1.0));

    _ctrl.forward();
    Timer(const Duration(milliseconds: 3600), _goHome);
  }

  void _goHome() {
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      PageRouteBuilder(
        transitionDuration: const Duration(milliseconds: 900),
        pageBuilder: (_, __, ___) => const TrackerHomePage(),
        transitionsBuilder: (_, anim, __, child) {
          final curved = CurvedAnimation(parent: anim, curve: Curves.easeInOutCubic);
          return FadeTransition(
            opacity: curved,
            child: ScaleTransition(
              scale: Tween<double>(begin: 1.15, end: 1.0).animate(curved),
              child: child,
            ),
          );
        },
      ),
    );
  }

  @override
  void dispose() {
    _ctrl.dispose();
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: GradientBg(
        child: SafeArea(
          child: Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                AnimatedBuilder(
                  animation: Listenable.merge([_ctrl, _pulse]),
                  builder: (_, __) {
                    return FadeTransition(
                      opacity: _logoFade,
                      child: Transform.scale(
                        scale: _logoScale.value,
                        child: Container(
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(
                                color: kTeal.withOpacity(0.25 + 0.35 * _pulse.value),
                                blurRadius: 30 + 40 * _pulse.value,
                                spreadRadius: 4 + 10 * _pulse.value,
                              ),
                            ],
                          ),
                          child: const SolarLogo(size: 190),
                        ),
                      ),
                    );
                  },
                ),
                const SizedBox(height: 36),
                SlideTransition(
                  position: _titleSlide,
                  child: FadeTransition(
                    opacity: _titleFade,
                    child: Column(
                      children: [
                        ShaderMask(
                          shaderCallback: (r) => const LinearGradient(
                            colors: [kTeal, Color(0xFFFDE047)],
                          ).createShader(r),
                          child: const Text(
                            'SOLAR TRACKER',
                            style: TextStyle(
                              fontSize: 32,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 5,
                              color: Colors.white,
                            ),
                          ),
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          'TEST BENCH  •  BLUETOOTH CONTROL',
                          style: TextStyle(fontSize: 12, letterSpacing: 3, color: Colors.white70),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 40),
                FadeTransition(
                  opacity: _subFade,
                  child: const Column(
                    children: [
                      SizedBox(
                        width: 140,
                        child: LinearProgressIndicator(color: kTeal, minHeight: 3),
                      ),
                      SizedBox(height: 22),
                      Text('UET Lahore (New Campus)',
                          style: TextStyle(color: Colors.white60, fontSize: 12)),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
