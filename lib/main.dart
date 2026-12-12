import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bluetooth_serial/flutter_bluetooth_serial.dart';
import 'package:syncfusion_flutter_pdfviewer/pdfviewer.dart';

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

// ---------------------------------------------------------------------------
// Background + Logo
// ---------------------------------------------------------------------------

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

    // background disc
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

    // circuit traces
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

    // sun glow + sun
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

    // solar panel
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

// ---------------------------------------------------------------------------
// Splash screen with animations
// ---------------------------------------------------------------------------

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
                  child: Column(
                    children: [
                      const SizedBox(
                        width: 140,
                        child: LinearProgressIndicator(color: kTeal, minHeight: 3),
                      ),
                      const SizedBox(height: 22),
                      const Text('UET Lahore (New Campus)',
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

// ---------------------------------------------------------------------------
// Reveal animation helper
// ---------------------------------------------------------------------------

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

// ---------------------------------------------------------------------------
// Home page
// ---------------------------------------------------------------------------

class TrackerHomePage extends StatefulWidget {
  const TrackerHomePage({super.key});

  @override
  State<TrackerHomePage> createState() => _TrackerHomePageState();
}

class _TrackerHomePageState extends State<TrackerHomePage> {
  BluetoothConnection? _connection;
  bool _isConnecting = false;
  String _rxBuffer = '';

  String _mode = 'MANUAL';
  String _fsmState = 'IDLE';
  double _tiltDeg = 0.0;
  double _targetTiltDeg = 0.0;
  double _azDeg = 0.0;
  double _targetAzDeg = 0.0;
  double _pwmDuty = 60;

  bool _gpsFix = false;
  String _lat = '30.6700';
  String _lon = '73.1100';
  String _pktTime = '--:--:--';

  double _accDeg = 0.0;
  double _tempC = 0.0;
  String _rawAcc = '0, 0, 0';

  Timer? _pollTimer;

  bool get _isConnected => _connection != null && _connection!.isConnected;

  @override
  void initState() {
    super.initState();
    _pollTimer = Timer.periodic(const Duration(seconds: 2), (_) {
      if (_isConnected) {
        _sendCmd('GET_ALL');
      }
    });
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    _connection?.dispose();
    super.dispose();
  }

  Future<void> _pickAndConnect() async {
    final BluetoothDevice? selected =
        await Navigator.of(context).push<BluetoothDevice>(
      MaterialPageRoute(builder: (_) => const BondedDevicesPage()),
    );
    if (selected == null) return;

    setState(() => _isConnecting = true);
    try {
      _connection?.dispose();
      final conn = await BluetoothConnection.toAddress(selected.address);
      if (!mounted) return;
      setState(() {
        _connection = conn;
        _isConnecting = false;
      });

      conn.input?.listen(
        (Uint8List data) {
          _rxBuffer += ascii.decode(data, allowInvalid: true);
          while (_rxBuffer.contains('\n')) {
            final idx = _rxBuffer.indexOf('\n');
            final line = _rxBuffer.substring(0, idx).trim();
            _rxBuffer = _rxBuffer.substring(idx + 1);
            if (line.isNotEmpty) {
              _parseLine(line);
            }
          }
        },
        onDone: () {
          if (mounted) setState(() => _connection = null);
        },
      );

      _sendCmd('GET_ALL');
    } catch (e) {
      if (mounted) {
        setState(() => _isConnecting = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Connect nahi ho saka: $e')),
        );
      }
    }
  }

  void _sendCmd(String cmd) {
    if (!_isConnected) return;
    final bytes = Uint8List.fromList(utf8.encode('$cmd\n'));
    _connection!.output.add(bytes);
  }

  void _setMode(String mode) {
    setState(() => _mode = mode);
    _sendCmd('MODE,$mode');
  }

  void _manualMotor(String axis, String dir) {
    if (_mode != 'MANUAL') {
      setState(() => _mode = 'MANUAL');
      _sendCmd('MODE,MANUAL');
    }
    final duty = dir == 'STOP' ? 0 : _pwmDuty.round();
    _sendCmd('$axis,$dir,$duty');
  }

  void _parseLine(String line) {
    final parts = line.split(',');
    if (parts.isEmpty) return;

    final map = <String, String>{};
    for (final p in parts.skip(1)) {
      final kv = p.split(':');
      if (kv.length >= 2) {
        map[kv[0]] = kv.sublist(1).join(':');
      }
    }

    setState(() {
      if (parts[0] == 'STAT') {
        _mode = map['MODE'] ?? _mode;
        _fsmState = map['ST'] ?? _fsmState;
        _tiltDeg = double.tryParse(map['TILT'] ?? '') ?? _tiltDeg;
        _targetTiltDeg = double.tryParse(map['TGT_TILT'] ?? '') ?? _targetTiltDeg;
        _azDeg = double.tryParse(map['AZ'] ?? '') ?? _azDeg;
        _targetAzDeg = double.tryParse(map['TGT_AZ'] ?? '') ?? _targetAzDeg;
      } else if (parts[0] == 'GPS') {
        _gpsFix = (map['FIX'] ?? '0') == '1';
        _lat = map['LAT'] ?? _lat;
        _lon = map['LON'] ?? _lon;
        _pktTime = map['PKT'] ?? _pktTime;
      } else if (parts[0] == 'MPU') {
        _tiltDeg = double.tryParse(map['TILT'] ?? '') ?? _tiltDeg;
        _accDeg = double.tryParse(map['ACC'] ?? '') ?? _accDeg;
        _tempC = double.tryParse(map['TEMP'] ?? '') ?? _tempC;
        final ax = map['AX'] ?? '0';
        final ay = map['AY'] ?? '0';
        final az = map['AZ'] ?? '0';
        _rawAcc = '$ax, $ay, $az';
      }
    });
  }

  void _openPage(Widget page) {
    Navigator.of(context).pop(); // close drawer
    Navigator.of(context).push(
      PageRouteBuilder(
        transitionDuration: const Duration(milliseconds: 450),
        pageBuilder: (_, __, ___) => page,
        transitionsBuilder: (_, anim, __, child) => SlideTransition(
          position: Tween<Offset>(begin: const Offset(1, 0), end: Offset.zero)
              .animate(CurvedAnimation(parent: anim, curve: Curves.easeOutCubic)),
          child: FadeTransition(opacity: anim, child: child),
        ),
      ),
    );
  }

  Widget _buildDrawer() {
    return Drawer(
      backgroundColor: const Color(0xFF08131F),
      child: ListView(
        padding: EdgeInsets.zero,
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(20, 56, 20, 20),
            decoration: const BoxDecoration(
              gradient: LinearGradient(colors: [Color(0xFF0E4450), Color(0xFF07101C)]),
            ),
            child: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SolarLogo(size: 84),
                SizedBox(height: 12),
                Text('Solar Tracker Lab',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
                Text('Test Bench Controller',
                    style: TextStyle(color: Colors.white60)),
              ],
            ),
          ),
          ListTile(
            leading: const Icon(Icons.dashboard, color: kTeal),
            title: const Text('Dashboard'),
            onTap: () => Navigator.of(context).pop(),
          ),
          ListTile(
            leading: const Icon(Icons.description, color: kTeal),
            title: const Text('Project Report'),
            onTap: () => _openPage(
                const PdfPage(title: 'Project Report', asset: 'assets/docs/report.pdf')),
          ),
          ListTile(
            leading: const Icon(Icons.article, color: kTeal),
            title: const Text('Project Synopsis'),
            onTap: () => _openPage(
                const PdfPage(title: 'Project Synopsis', asset: 'assets/docs/synopsis.pdf')),
          ),
          ListTile(
            leading: const Icon(Icons.groups, color: kTeal),
            title: const Text('Developed By'),
            onTap: () => _openPage(const AboutPage()),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return GradientBg(
      child: Scaffold(
        drawer: _buildDrawer(),
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          title: const Text('Solar Tracker Lab',
              style: TextStyle(fontWeight: FontWeight.w800)),
          actions: [
            IconButton(
              onPressed: _isConnected ? () => _sendCmd('GET_ALL') : null,
              icon: const Icon(Icons.refresh),
              tooltip: 'Refresh Data',
            ),
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: FilledButton.tonalIcon(
                onPressed: _isConnecting ? null : _pickAndConnect,
                icon: Icon(
                  _isConnected ? Icons.b
