import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'main.dart';

// ====== CALIBRATION (apne hardware ke mutabiq badlein) ======
// Convention: tilt 0 = panel zameen ke barabar (flat), 90 = seedha khara.
// Azimuth: 0 = North, 90 = East, 180 = South, 270 = West.
// Agar STM32 ka 0 degree is se alag jagah ho to offset se theek karein.
const double kTiltOffsetDeg = 0; // world = STM32 + offset
const double kAzOffsetDeg = 0;
const double kMinTilt = 0, kMaxTilt = 90; // panel ki physical limits (world frame)
const double kMinAz = 0, kMaxAz = 360;
const double kParkTilt = 0, kParkAz = 90; // raat ko panel yahan park hoga
const double kDefaultLat = 30.67, kDefaultLon = 73.11;

double _rad(double d) => d * math.pi / 180;
double _deg(double r) => r * 180 / math.pi;
double _cl(double v, double a, double b) => v < a ? a : (v > b ? b : v);
double _angDiff(double to, double from) => ((to - from + 540) % 360) - 180;

class TrackerSnapshot {
  final double tilt, tgtTilt, az, tgtAz;
  final double? lat, lon;
  final bool gpsFix;
  final String mode, fsm;
  const TrackerSnapshot({
    required this.tilt,
    required this.tgtTilt,
    required this.az,
    required this.tgtAz,
    required this.lat,
    required this.lon,
    required this.gpsFix,
    required this.mode,
    required this.fsm,
  });
}

class V3 {
  final double x, y, z;
  const V3(this.x, this.y, this.z);
  V3 operator +(V3 o) => V3(x + o.x, y + o.y, z + o.z);
  V3 operator *(double k) => V3(x * k, y * k, z * k);
}

class SunPos {
  final double elev, az;
  const SunPos(this.elev, this.az);
}

class Ideal {
  final double tilt, az;
  final bool night;
  const Ideal(this.tilt, this.az, this.night);
}

/// NOAA simplified solar position. utc = UTC waqt.
SunPos sunPosition(DateTime utc, double lat, double lon) {
  final doy = utc.difference(DateTime.utc(utc.year, 1, 1)).inDays + 1;
  final hour = utc.hour + utc.minute / 60 + utc.second / 3600;
  final g = 2 * math.pi / 365 * (doy - 1 + (hour - 12) / 24);
  final eqt = 229.18 *
      (0.000075 +
          0.001868 * math.cos(g) -
          0.032077 * math.sin(g) -
          0.014615 * math.cos(2 * g) -
          0.040849 * math.sin(2 * g));
  final decl = 0.006918 -
      0.399912 * math.cos(g) +
      0.070257 * math.sin(g) -
      0.006758 * math.cos(2 * g) +
      0.000907 * math.sin(2 * g) -
      0.002697 * math.cos(3 * g) +
      0.00148 * math.sin(3 * g);
  final tst = (hour * 60 + eqt + 4 * lon) % 1440;
  final ha = _rad(tst / 4 - 180);
  final latR = _rad(lat);
  final cosZ = math.sin(latR) * math.sin(decl) +
      math.cos(latR) * math.cos(decl) * math.cos(ha);
  final zen = math.acos(_cl(cosZ, -1, 1));
  final elev = 90 - _deg(zen);
  final aSouth = math.atan2(math.sin(ha),
      math.cos(ha) * math.sin(latR) - math.tan(decl) * math.cos(latR));
  final az = (_deg(aSouth) + 180) % 360;
  return SunPos(elev, az);
}

Ideal idealFor(SunPos s) {
  if (s.elev <= 0) return const Ideal(kParkTilt, kParkAz, true);
  return Ideal(
    _cl(90 - s.elev, kMinTilt, kMaxTilt),
    _cl(s.az, kMinAz, kMaxAz),
    false,
  );
}

// ---------------------------------------------------------------------------

class Solar3DPage extends StatefulWidget {
  final TrackerSnapshot Function() snapshot;
  final void Function(String) send;
  final bool Function() isConnected;
  const Solar3DPage({
    super.key,
    required this.snapshot,
    required this.send,
    required this.isConnected,
  });

  @override
  State<Solar3DPage> createState() => _Solar3DPageState();
}

class _Solar3DPageState extends State<Solar3DPage>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  Timer? _followTimer;

  double _yaw = 0.6, _pitch = 0.45, _zoom = 1.0, _baseZoom = 1.0;
  double _dispTilt = 0, _dispAz = 90;

  bool _sim = false, _playing = false, _follow = false;
  double _simHour = 12.0;

  SunPos _sun = const SunPos(0, 180);
  Ideal _ideal = const Ideal(0, 90, true);
  TrackerSnapshot? _snap;

  @override
  void initState() {
    super.initState();
    _compute();
    _dispTilt = _targetTilt();
    _dispAz = _targetAz();
    _ctrl = AnimationController(vsync: this, duration: const Duration(seconds: 1))
      ..repeat();
    _ctrl.addListener(_step);
  }

  @override
  void dispose() {
    _followTimer?.cancel();
    _ctrl.dispose();
    super.dispose();
  }

  DateTime _utcNow() {
    if (_sim) {
      final n = DateTime.now();
      return DateTime.utc(n.year, n.month, n.day)
          .add(Duration(minutes: (_simHour * 60).round()))
          .subtract(const Duration(hours: 5)); // PKT = UTC+5
    }
    return DateTime.now().toUtc();
  }

  void _compute() {
    final snap = widget.snapshot();
    _snap = snap;
    final lat = snap.lat ?? kDefaultLat;
    final lon = snap.lon ?? kDefaultLon;
    _sun = sunPosition(_utcNow(), lat, lon);
    _ideal = idealFor(_sun);
  }

  double _targetTilt() =>
      _sim ? _ideal.tilt : (_snap?.tilt ?? 0) + kTiltOffsetDeg;
  double _targetAz() => _sim ? _ideal.az : (_snap?.az ?? 0) + kAzOffsetDeg;

  void _step() {
    if (_playing && _sim) {
      _simHour += 0.003;
      if (_simHour >= 24) _simHour -= 24;
    }
    _compute();
    _dispTilt += (_targetTilt() - _dispTilt) * 0.15;
    _dispAz = (_dispAz + _angDiff(_targetAz(), _dispAz) * 0.15) % 360;
  }

  void _sendGoto() {
    if (!widget.isConnected()) return;
    final t = _ideal.tilt - kTiltOffsetDeg;
    final a = _ideal.az - kAzOffsetDeg;
    widget.send('GOTO,${t.toStringAsFixed(1)},${a.toStringAsFixed(1)}');
  }

  void _toggleFollow(bool v) {
    setState(() => _follow = v);
    _followTimer?.cancel();
    if (v) {
      _sendGoto();
      _followTimer = Timer.periodic(const Duration(seconds: 5), (_) => _sendGoto());
    }
  }

  String _hm(double h) {
    final hh = h.floor();
    final mm = ((h - hh) * 60).floor();
    return '${hh.toString().padLeft(2, '0')}:${mm.toString().padLeft(2, '0')}';
  }

  String _f(double v) => v.toStringAsFixed(1);

  Widget _row(String a, String b, {Color? color}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(a, style: const TextStyle(color: Colors.white70)),
            Text(b, style: TextStyle(fontWeight: FontWeight.bold, color: color)),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    final snap = _snap!;
    final connected = widget.isConnected();
    final actualTilt = (snap.tilt + kTiltOffsetDeg);
    final actualAz = (snap.az + kAzOffsetDeg);
    final eTilt = actualTilt - _ideal.tilt;
    final eAz = _angDiff(actualAz, _ideal.az);
    final pkt = DateTime.now().toUtc().add(const Duration(hours: 5));

    return GradientBg(
      child: Scaffold(
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          title: const Text('3D Solar View'),
          actions: [
            IconButton(
              tooltip: 'View reset',
              icon: const Icon(Icons.center_focus_strong),
              onPressed: () {
                _yaw = 0.6;
                _pitch = 0.45;
                _zoom = 1.0;
              },
            ),
          ],
        ),
        body: Column(
          children: [
            Expanded(
              flex: 5,
              child: GestureDetector(
                onScaleStart: (_) => _baseZoom = _zoom,
                onScaleUpdate: (d) {
                  _yaw += d.focalPointDelta.dx * 0.01;
                  _pitch = _cl(_pitch + d.focalPointDelta.dy * 0.01, 0.05, 1.45);
                  if (d.scale != 1.0) _zoom = _cl(_baseZoom * d.scale, 0.5, 2.5);
                },
                child: AnimatedBuilder(
                  animation: _ctrl,
                  builder: (_, __) => CustomPaint(
                    size: Size.infinite,
                    painter: _ScenePainter(
                      yaw: _yaw,
                      pitch: _pitch,
                      zoom: _zoom,
                      tilt: _dispTilt,
                      az: _dispAz,
                      idealTilt: _ideal.tilt,
                      idealAz: _ideal.az,
                      sun: _sun,
                    ),
                  ),
                ),
              ),
            ),
            Expanded(
              flex: 5,
              child: AnimatedBuilder(
                animation: _ctrl,
                builder: (_, __) => ListView(
                  padding: const EdgeInsets.fromLTRB(12, 4, 12, 16),
                  children: [
                    const Row(
                      children: [
                        Icon(Icons.square, size: 14, color: Color(0xFF2563EB)),
                        SizedBox(width: 4),
                        Text('Actual panel', style: TextStyle(fontSize: 12)),
                        SizedBox(width: 16),
                        Icon(Icons.crop_square, size: 14, color: Colors.amber),
                        SizedBox(width: 4),
                        Text('Ideal (sooraj ki taraf)', style: TextStyle(fontSize: 12)),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          children: [
                            _row('Sooraj elevation', '${_f(_sun.elev)}°'),
                            _row('Sooraj azimuth', '${_f(_sun.az)}°'),
                            _row('Ideal Tilt / Az',
                                _ideal.night
                                    ? 'Raat: park (${_f(kParkTilt)}° / ${_f(kParkAz)}°)'
                                    : '${_f(_ideal.tilt)}° / ${_f(_ideal.az)}°',
                                color: Colors.amber),
                            _row('Waqt',
                                _sim ? '${_hm(_simHour)} (sim)' : '${_hm(pkt.hour + pkt.minute / 60)} PKT'),
                            _row('GPS', snap.gpsFix ? 'FIX' : 'NO FIX (default location)'),
                          ],
                        ),
                      ),
                    ),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          children: [
                            _row('Hardware', connected ? 'Connected' : 'Not connected'),
                            _row('Mode / FSM', '${snap.mode} / ${snap.fsm}'),
                            _row('Actual Tilt / Az', '${_f(actualTilt)}° / ${_f(actualAz)}°',
                                color: kTeal),
                            _row('STM Target Tilt / Az',
                                '${_f(snap.tgtTilt + kTiltOffsetDeg)}° / ${_f(snap.tgtAz + kAzOffsetDeg)}°'),
                            _row('Error vs ideal', 'Tilt ${_f(eTilt)}°   Az ${_f(eAz)}°',
                                color: (eTilt.abs() < 3 && eAz.abs() < 3)
                                    ? Colors.greenAccent
                                    : Colors.orangeAccent),
                          ],
                        ),
                      ),
                    ),
                    Card(
                      child: Column(
                        children: [
                          SwitchListTile(
                            title: const Text('Simulation (demo)'),
                            subtitle: const Text('Hardware ke baghair poora din dekhein'),
                            value: _sim,
                            onChanged: (v) {
                              setState(() {
                                _sim = v;
                                if (!v) _playing = false;
                              });
                              if (v && _follow) _toggleFollow(false);
                            },
                          ),
                          if (_sim)
                            Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 8),
                              child: Row(
                                children: [
                                  IconButton(
                                    icon: Icon(_playing ? Icons.pause : Icons.play_arrow),
                                    onPressed: () => setState(() => _playing = !_playing),
                                  ),
                                  Expanded(
                                    child: Slider(
                                      value: _simHour,
                                      min: 0,
                                      max: 24,
                                      onChanged: (v) => setState(() => _simHour = v),
                                    ),
                                  ),
                                  Text(_hm(_simHour)),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                    Card(
                      child: SwitchListTile(
                        title: const Text('Hardware ko ideal par chalao'),
                        subtitle: Text(
                          _sim
                              ? 'Simulation band karein, phir on karein'
                              : (connected
                                  ? 'Har 5 second GOTO,tilt,az bhejta hai'
                                  : 'Pehle Bluetooth connect karein'),
                        ),
                        value: _follow,
                        onChanged: (connected && !_sim) ? _toggleFollow : null,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------

class _ScenePainter extends CustomPainter {
  final double yaw, pitch, zoom, tilt, az, idealTilt, idealAz;
  final SunPos sun;
  _ScenePainter({
    required this.yaw,
    required this.pitch,
    required this.zoom,
    required this.tilt,
    required this.az,
    required this.idealTilt,
    required this.idealAz,
    required this.sun,
  });

  Size _size = Size.zero;
  static const double _dist = 9.0;

  double _depth(V3 p) {
    final y1 = p.x * math.sin(yaw) + p.y * math.cos(yaw);
    return y1 * math.cos(pitch) - p.z * math.sin(pitch) + _dist;
  }

  Offset _pr(V3 p) {
    final x1 = p.x * math.cos(yaw) - p.y * math.sin(yaw);
    final y1 = p.x * math.sin(yaw) + p.y * math.cos(yaw);
    final y2 = y1 * math.cos(pitch) - p.z * math.sin(pitch);
    final z2 = y1 * math.sin(pitch) + p.z * math.cos(pitch);
    var d = y2 + _dist;
    if (d < 0.5) d = 0.5;
    final f = _size.width * 1.3 * zoom;
    final k = f / d;
    return Offset(_size.width / 2 + x1 * k, _size.height * 0.62 - z2 * k);
  }

  Path _circle(double r, [double z = 0]) {
    final p = Path();
    for (int i = 0; i <= 64; i++) {
      final a = 2 * math.pi * i / 64;
      final o = _pr(V3(r * math.cos(a), r * math.sin(a), z));
      if (i == 0) {
        p.moveTo(o.dx, o.dy);
      } else {
        p.lineTo(o.dx, o.dy);
      }
    }
    p.close();
    return p;
  }

  void _label(Canvas c, String t, Offset o, Color col, double size) {
    final tp = TextPainter(
      text: TextSpan(
        text: t,
        style: TextStyle(color: col, fontSize: size, fontWeight: FontWeight.bold),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(c, o - Offset(tp.width / 2, tp.height / 2));
  }

  void _panel(Canvas c, V3 pivot, double tiltDeg, double azDeg, {required bool ghost}) {
    final t = _rad(tiltDeg), a = _rad(azDeg);
    final n = V3(math.sin(t) * math.sin(a), math.sin(t) * math.cos(a), math.cos(t));
    final u = V3(-math.cos(t) * math.sin(a), -math.cos(t) * math.cos(a), math.sin(t));
    final r = V3(math.cos(a), -math.sin(a), 0);
    const hw = 1.0, hh = 0.7;
    V3 corner(double sr, double su) => pivot + r * (sr * hw) + u * (su * hh);

    final pts = [corner(-1, -1), corner(1, -1), corner(1, 1), corner(-1, 1)]
        .map(_pr)
        .toList();
    final path = Path()..moveTo(pts[0].dx, pts[0].dy);
    for (int i = 1; i < 4; i++) {
      path.lineTo(pts[i].dx, pts[i].dy);
    }
    path.close();

    if (ghost) {
      c.drawPath(path, Paint()..color = Colors.amber.withOpacity(0.15));
      c.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5
          ..color = Colors.amber,
      );
      return;
    }

    final front = _depth(pivot + n * 0.5) < _depth(pivot);
    c.drawPath(path,
        Paint()..color = front ? const Color(0xFF1D4ED8) : const Color(0xFF4B5563));
    final grid = Paint()
      ..strokeWidth = 1.2
      ..color = (front ? const Color(0xFFBAE6FD) : const Color(0xFF9CA3AF));
    for (int i = 1; i < 6; i++) {
      final s = -1 + 2 * i / 6;
      c.drawLine(_pr(corner(s, -1)), _pr(corner(s, 1)), grid);
    }
    for (int i = 1; i < 4; i++) {
      final s = -1 + 2 * i / 4;
      c.drawLine(_pr(corner(-1, s)), _pr(corner(1, s)), grid);
    }
    c.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..color = const Color(0xFFE0F2FE),
    );
    // normal arrow (panel kis taraf dekh raha hai)
    final p0 = _pr(pivot), p1 = _pr(pivot + n * 1.1);
    c.drawLine(p0, p1, Paint()..strokeWidth = 3..color = kTeal);
    c.drawCircle(p1, 5, Paint()..color = kTeal);
  }

  @override
  void paint(Canvas c, Size s) {
    _size = s;
    const R = 2.8;
    const pivot = V3(0, 0, 1.2);

    // ground
    c.drawPath(_circle(R), Paint()..color = kTeal.withOpacity(0.07));
    final gridP = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = kTeal.withOpacity(0.28);
    c.drawPath(_circle(R), gridP..strokeWidth = 1.6..color = kTeal.withOpacity(0.55));
    gridP
      ..strokeWidth = 0.8
      ..color = kTeal.withOpacity(0.25);
    c.drawPath(_circle(1.0), gridP);
    c.drawPath(_circle(1.9), gridP);
    c.drawLine(_pr(const V3(-R, 0, 0)), _pr(const V3(R, 0, 0)), gridP);
    c.drawLine(_pr(const V3(0, -R, 0)), _pr(const V3(0, R, 0)), gridP);

    _label(c, 'N', _pr(const V3(0, R + 0.4, 0)), Colors.redAccent, 16);
    _label(c, 'E', _pr(const V3(R + 0.4, 0, 0)), Colors.white70, 14);
    _label(c, 'S', _pr(const V3(0, -R - 0.4, 0)), Colors.white70, 14);
    _label(c, 'W', _pr(const V3(-R - 0.4, 0, 0)), Colors.white70, 14);

    // azimuth direction on ground
    final a = _rad(az);
    c.drawLine(
      _pr(const V3(0, 0, 0.02)),
      _pr(V3(math.sin(a) * 1.6, math.cos(a) * 1.6, 0.02)),
      Paint()
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round
        ..color = kTeal.withOpacity(0.8),
    );

    // base + pole
    c.drawPath(_circle(0.4), Paint()..color = const Color(0xFF374151));
    c.drawLine(
      _pr(const V3(0, 0, 0)),
      _pr(pivot),
      Paint()
        ..strokeWidth = 9
        ..strokeCap = StrokeCap.round
        ..color = const Color(0xFF9CA3AF),
    );

    // sun
    if (sun.elev > 0) {
      final se = _rad(sun.elev), sa = _rad(sun.az);
      final dir = V3(math.cos(se) * math.sin(sa), math.cos(se) * math.cos(sa), math.sin(se));
      final pos = pivot + dir * 3.8;
      final sp = _pr(pos);
      c.drawLine(sp, _pr(pivot),
          Paint()..strokeWidth = 1.5..color = Colors.amber.withOpacity(0.35));
      c.drawCircle(
        sp,
        26,
        Paint()
          ..color = Colors.amber.withOpacity(0.45)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 14),
      );
      c.drawCircle(sp, 11, Paint()..color = const Color(0xFFFDE047));
      final ray = Paint()
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round
        ..color = const Color(0xFFFDE047);
      for (int i = 0
