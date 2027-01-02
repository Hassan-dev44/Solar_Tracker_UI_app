import 'dart:async';
import 'package:flutter/material.dart';
import 'main.dart';

enum Lvl { info, ok, warn, err }

enum MpuState { unknown, ok, notFixed }

Color lvlColor(Lvl l) {
  switch (l) {
    case Lvl.ok:
      return Colors.greenAccent;
    case Lvl.warn:
      return Colors.amber;
    case Lvl.err:
      return Colors.redAccent;
    case Lvl.info:
      return Colors.white70;
  }
}

class StmMsg {
  final String text;
  final Lvl lvl;
  final String src; // kis card se command gayi thi
  const StmMsg(this.text, this.lvl, [this.src = '']);

  @override
  bool operator ==(Object o) =>
      o is StmMsg && o.text == text && o.lvl == lvl && o.src == src;

  @override
  int get hashCode => Object.hash(text, lvl, src);
}

/// STM ke jawab line by line parse karta hai.
/// Same message dobara aaye to notifier dobara fire nahi hota (koi spam nahi).
class StmHub {
  final void Function(String) send;
  final Stream<String> lines;
  final VoidCallback onSetOk;

  final ValueNotifier<StmMsg?> status = ValueNotifier(null);
  final ValueNotifier<StmMsg?> banner = ValueNotifier(null);
  final ValueNotifier<MpuState> mpu = ValueNotifier(MpuState.unknown);
  final ValueNotifier<bool> waiting = ValueNotifier(false);

  StreamSubscription<String>? _sub;
  Timer? _timer;
  String _src = '';

  StmHub({required this.send, required this.lines, required this.onSetOk}) {
    _sub = lines.listen(_onLine);
  }

  void dispose() {
    _sub?.cancel();
    _timer?.cancel();
    status.dispose();
    banner.dispose();
    mpu.dispose();
    waiting.dispose();
  }

  /// Aisi command jis ka OK/ERR aana chahiye. 3 second mein jawab na aaye to timeout.
  void request(String cmd, String src) {
    _src = src;
    send(cmd);
    waiting.value = true;
    status.value = StmMsg('Bhej diya, jawab ka intezar...', Lvl.info, src);
    _timer?.cancel();
    _timer = Timer(const Duration(seconds: 3), () {
      if (waiting.value) {
        waiting.value = false;
        status.value = StmMsg('STM se jawab nahi aaya', Lvl.warn, _src);
      }
    });
  }

  void note(String text, String src, [Lvl lvl = Lvl.info]) {
    status.value = StmMsg(text, lvl, src);
  }

  void _done(String text, Lvl lvl) {
    _timer?.cancel();
    waiting.value = false;
    status.value = StmMsg(text, lvl, _src);
  }

  void _onLine(String raw) {
    final l = raw.trim();
    switch (l) {
      case 'OK,SET':
        _done('Panel set ho raha hai', Lvl.ok);
        onSetOk();
        break;
      case 'OK,GOTO':
        _done('Panel angle par ja raha hai', Lvl.ok);
        break;
      case 'OK,PARK':
        _done('Panel park ho raha hai', Lvl.ok);
        break;
      case 'ERR,SET':
        _done('Date/time ya location ghalat hai', Lvl.err);
        break;
      case 'ERR,RANGE':
        _done('Angle limit se bahar hai', Lvl.err);
        break;
      case 'WARN,MPU_NOT_FIXED':
        banner.value = const StmMsg(
            'MPU not fixed yet, tilt limit kaam nahi karegi', Lvl.warn);
        break;
      case 'ERR,MPU_NOT_FIXED':
        banner.value =
            const StmMsg('MPU not fixed yet, tilt nahi chalega', Lvl.err);
        _done('MPU not fixed yet, tilt nahi chalega', Lvl.err);
        break;
      case 'WARN,MPU_FIXING':
        banner.value = const StmMsg('Fixing MPU...', Lvl.warn);
        break;
      case 'ERR,TILT_STALL':
        const m = 'Tilt motor chal rahi hai magar angle nahi badal raha';
        banner.value = const StmMsg(m, Lvl.err);
        _done(m, Lvl.err);
        break;
      case 'MPUSTAT,OK':
        mpu.value = MpuState.ok;
        banner.value = null;
        break;
      case 'MPUSTAT,NOT_FIXED':
        mpu.value = MpuState.notFixed;
        break;
    }
  }
}

// ---------------------------------------------------------------------------

/// Upar dikhne wala card: MPU badge + warning/error banner.
class StmStatusCard extends StatelessWidget {
  final StmHub hub;
  const StmStatusCard({super.key, required this.hub});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<MpuState>(
      valueListenable: hub.mpu,
      builder: (_, s, __) {
        final Color c;
        final String t;
        if (s == MpuState.ok) {
          c = Colors.green.shade700;
          t = 'MPU OK';
        } else if (s == MpuState.notFixed) {
          c = Colors.red.shade700;
          t = 'MPU not fixed';
        } else {
          c = Colors.grey.shade700;
          t = 'MPU ?';
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Chip(
              avatar: const Icon(Icons.sensors, size: 18, color: Colors.white),
              label: Text(t, style: const TextStyle(fontWeight: FontWeight.bold)),
              backgroundColor: c,
            ),
            ValueListenableBuilder<StmMsg?>(
              valueListenable: hub.banner,
              builder: (_, b, __) {
                if (b == null) return const SizedBox.shrink();
                final col = lvlColor(b.lvl);
                return Container(
                  margin: const EdgeInsets.only(top: 8),
                  padding: const EdgeInsets.fromLTRB(12, 10, 4, 10),
                  decoration: BoxDecoration(
                    color: col.withOpacity(0.15),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: col, width: 1.5),
                  ),
                  child: Row(
                    children: [
                      Icon(
                          b.lvl == Lvl.err
                              ? Icons.error_outline
                              : Icons.warning_amber_rounded,
                          color: col),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(b.text,
                            style: TextStyle(
                                color: col, fontWeight: FontWeight.bold)),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close, size: 18),
                        onPressed: () => hub.banner.value = null,
                      ),
                    ],
                  ),
                );
              },
            ),
          ],
        );
      },
    );
  }
}

/// Har card ke neeche status: sirf wahi message jo usi card ki command ka ho.
class StmStatusLine extends StatelessWidget {
  final StmHub hub;
  final String src;
  final bool connected;
  final String idle;
  const StmStatusLine({
    super.key,
    required this.hub,
    required this.src,
    required this.connected,
    this.idle = '',
  });

  @override
  Widget build(BuildContext context) {
    if (!connected) {
      return const Text('Pehle Bluetooth connect karein',
          style: TextStyle(color: Colors.orangeAccent));
    }
    return ValueListenableBuilder<StmMsg?>(
      valueListenable: hub.status,
      builder: (_, m, __) => ValueListenableBuilder<bool>(
        valueListenable: hub.waiting,
        builder: (_, w, __) {
          final mine = m != null && m.src == src;
          return Row(
            children: [
              if (w && mine)
                const Padding(
                  padding: EdgeInsets.only(right: 8),
                  child: SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(strokeWidth: 2)),
                ),
              Expanded(
                child: Text(
                  mine ? m.text : idle,
                  style: TextStyle(
                      color: mine ? lvlColor(m.lvl) : Colors.white70),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

// ---------------------------------------------------------------------------

class ManualAngleCard extends StatefulWidget {
  final bool connected;
  final StmHub hub;
  const ManualAngleCard({super.key, required this.connected, required this.hub});

  @override
  State<ManualAngleCard> createState() => _ManualAngleCardState();
}

class _ManualAngleCardState extends State<ManualAngleCard> {
  static const double tMin = 0, tMax = 77, aMin = -120, aMax = 120;
  double _tilt = 0, _az = 0;
  final _tC = TextEditingController(text: '0');
  final _aC = TextEditingController(text: '0');

  @override
  void dispose() {
    _tC.dispose();
    _aC.dispose();
    super.dispose();
  }

  void _move() {
    final t = double.tryParse(_tC.text.trim().replaceAll(',', '.'));
    final a = double.tryParse(_aC.text.trim().replaceAll(',', '.'));
    if (t == null || a == null) {
      widget.hub.note('Tilt aur Azimuth number likhein', 'manual', Lvl.err);
      return;
    }
    if (t < tMin || t > tMax || a < aMin || a > aMax) {
      widget.hub.note('Tilt 0 se 77, Azimuth -120 se 120 ke beech likhein',
          'manual', Lvl.err);
      return;
    }
    widget.hub.request('GOTO,${t.round()},${a.round()}', 'manual');
  }

  Widget _numField(String label, TextEditingController c, ValueChanged<String> ch) =>
      SizedBox(
        width: 100,
        child: TextField(
          controller: c,
          onChanged: ch,
          keyboardType:
              const TextInputType.numberWithOptions(decimal: true, signed: true),
          decoration: InputDecoration(
            labelText: label,
            isDense: true,
            border: const OutlineInputBorder(),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final c = widget.connected;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Icon(Icons.open_with, color: kTeal),
                SizedBox(width: 8),
                Text('Manual Angle',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                const SizedBox(width: 48, child: Text('Tilt')),
                Expanded(
                  child: Slider(
                    value: _tilt.clamp(tMin, tMax),
                    min: tMin,
                    max: tMax,
                    divisions: 77,
                    label: '${_tilt.round()}°',
                    onChanged: (v) => setState(() {
                      _tilt = v;
                      _tC.text = v.round().toString();
                    }),
                  ),
                ),
                _numField('0..77', _tC, (s) {
                  final v = double.tryParse(s.trim());
                  if (v != null && v >= tMin && v <= tMax) {
                    setState(() => _tilt = v);
                  }
                }),
              ],
            ),
            const Text('0 = flat',
                style: TextStyle(fontSize: 11, color: Colors.white54)),
            const SizedBox(height: 6),
            Row(
              children: [
                const SizedBox(width: 48, child: Text('Azim.')),
                Expanded(
                  child: Slider(
                    value: _az.clamp(aMin, aMax),
                    min: aMin,
                    max: aMax,
                    divisions: 240,
                    label: '${_az.round()}°',
                    onChanged: (v) => setState(() {
                      _az = v;
                      _aC.text = v.round().toString();
                    }),
                  ),
                ),
                _numField('-120..120', _aC, (s) {
                  final v = double.tryParse(s.trim());
                  if (v != null && v >= aMin && v <= aMax) {
                    setState(() => _az = v);
                  }
                }),
              ],
            ),
            const Text('0 = South, + East, - West',
                style: TextStyle(fontSize: 11, color: Colors.white54)),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: c ? _move : null,
                icon: const Icon(Icons.near_me),
                label: const Text('Move'),
              ),
            ),
            const SizedBox(height: 10),
            StmStatusLine(hub: widget.hub, src: 'manual', connected: c),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------

class QuickActionsCard extends StatelessWidget {
  final bool connected;
  final StmHub hub;
  final VoidCallback onAuto; // home ka _setMode('AUTO')
  const QuickActionsCard({
    super.key,
    required this.connected,
    required this.hub,
    required this.onAuto,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Icon(Icons.bolt, color: kTeal),
                SizedBox(width: 8),
                Text('Quick Actions',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: FilledButton.tonalIcon(
                    onPressed: connected ? () => hub.request('PARK', 'quick') : null,
                    icon: const Icon(Icons.local_parking),
                    label: const Text('Park (0,0)'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: FilledButton.icon(
                    onPressed: connected
                        ? () {
                            onAuto();
                            hub.note('Auto tracking ki command bheji', 'quick');
                          }
                        : null,
                    icon: const Icon(Icons.wb_sunny),
                    label: const Text('Auto Tracking'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            StmStatusLine(hub: hub, src: 'quick', connected: connected),
          ],
        ),
      ),
    );
  }
}
