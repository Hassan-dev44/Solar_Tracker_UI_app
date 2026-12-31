import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'main.dart';
import 'solar3d.dart';
import 'dart:async';

double _r(double d) => d * math.pi / 180;
double _d(double r) => r * 180 / math.pi;
double _clamp(double v, double a, double b) => v < a ? a : (v > b ? b : v);

class _Core {
  final double decl; // radians
  final double eqt; // minutes
  final int doy;
  const _Core(this.decl, this.eqt, this.doy);
}

_Core _core(DateTime utc) {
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
  return _Core(decl, eqt, doy);
}

/// cos(incidence) = panel normal aur sooraj ki direction ke beech angle ka cosine
double _cosInc(double elev, double sunAz, double tilt, double panelAz) {
  final e = _r(elev), t = _r(tilt);
  return math.sin(e) * math.cos(t) +
      math.cos(e) * math.sin(t) * math.cos(_r(sunAz - panelAz));
}

String _hmMin(double minutes) {
  var m = minutes % 1440;
  if (m < 0) m += 1440;
  final h = (m / 60).floor();
  final mm = (m - h * 60).round();
  final hh = (mm == 60) ? (h + 1) % 24 : h;
  final m2 = (mm == 60) ? 0 : mm;
  return '${hh.toString().padLeft(2, '0')}:${m2.toString().padLeft(2, '0')}';
}

class GpsInfo {
  final double? lat, lon;
  final bool fix;
  const GpsInfo(this.lat, this.lon, this.fix);
}

class SolarCalcPage extends StatefulWidget {
  final GpsInfo Function() gps;
  final void Function(String) send;
  final bool Function() isConnected;
  const SolarCalcPage({
    super.key,
    required this.gps,
    required this.send,
    required this.isConnected,
  });

  @override
  State<SolarCalcPage> createState() => _SolarCalcPageState();
}

class _SolarCalcPageState extends State<SolarCalcPage> {
  late DateTime _date;
  late TimeOfDay _time;
  late final TextEditingController _tzC;
  late final TextEditingController _latC;
  late final TextEditingController _lonC;
  late final TextEditingController _ftC;
  late final TextEditingController _faC;
  Timer? _tick;
  bool _useGps = true;

  
  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _date = DateTime(now.year, now.month, now.day);
    _time = TimeOfDay(hour: now.hour, minute: now.minute);
    _tzC = TextEditingController(text: '5');
    final g = widget.gps();
    final l0 = g.lat ?? kDefaultLat;
    _latC = TextEditingController(text: l0.toStringAsFixed(4));
    _lonC = TextEditingController(text: (g.lon ?? kDefaultLon).toStringAsFixed(4));
    _ftC = TextEditingController(text: l0.abs().round().toString());
    _faC = TextEditingController(text: l0 >= 0 ? '180' : '0');
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && _useGps) setState(() {});
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    _tzC.dispose();
    _latC.dispose();
    _lonC.dispose();
    _ftC.dispose();
    _faC.dispose();
    super.dispose();
  }

  double _p(TextEditingController c, double d) =>
      double.tryParse(c.text.trim()) ?? d;

  String _f(double v, [int n = 2]) => v.toStringAsFixed(n);

  Future<void> _pickDate() async {
    final d = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (d != null) setState(() => _date = d);
  }

  Future<void> _pickTime() async {
    final t = await showTimePicker(context: context, initialTime: _time);
    if (t != null) setState(() => _time = t);
  }

    Widget _field(String label, TextEditingController c, {bool enabled = true}) =>
      SizedBox(
        width: 110,
        child: TextField(
          controller: c,
          enabled: enabled,
          keyboardType:
              const TextInputType.numberWithOptions(decimal: true, signed: true),
          decoration: InputDecoration(
            labelText: label,
            isDense: true,
            border: const OutlineInputBorder(),
          ),
          onChanged: (_) => setState(() {}),
        ),
      );

  Widget _row(String a, String b, {Color? color}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Flexible(
                child: Text(a, style: const TextStyle(color: Colors.white70))),
            const SizedBox(width: 8),
            Text(b, style: TextStyle(fontWeight: FontWeight.bold, color: color)),
          ],
        ),
      );

  Widget _title(String t) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Text(t,
            style: const TextStyle(
                fontWeight: FontWeight.bold, fontSize: 16, color: kTeal)),
      );

  Widget _card(List<Widget> children) => Card(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
              crossAxisAlignment: CrossAxisAlignment.start, children: children),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final tz = _clamp(_p(_tzC, 5), -12, 14);
        final g = widget.gps();
    final gpsOk = g.lat != null && g.lon != null;
    final useG = _useGps && gpsOk;
    if (useG) {
      _latC.text = g.lat!.toStringAsFixed(5);
      _lonC.text = g.lon!.toStringAsFixed(5);
    }
    final lat = useG ? g.lat! : _clamp(_p(_latC, kDefaultLat), -90, 90);
    final lon = useG ? g.lon! : _clamp(_p(_lonC, kDefaultLon), -180, 180);
    final fTilt = _clamp(_p(_ftC, 30), 0, 90);
    final fAz = _p(_faC, 180);

    final tzMin = (tz * 60).round();
    final base = DateTime.utc(_date.year, _date.month, _date.day);
    final localMin = _time.hour * 60 + _time.minute;
    final utc = base.add(Duration(minutes: localMin - tzMin));

    final sun = sunPosition(utc, lat, lon);
    final core = _core(utc);
    final hourUtc = utc.hour + utc.minute / 60;
    final tst = (hourUtc * 60 + core.eqt + 4 * lon) % 1440;
    final haDeg = tst / 4 - 180;
    final zenith = 90 - sun.elev;
    final up = sun.elev > 0;

    // sunrise / sunset / noon (us din ke local noon ke core se)
    final noonUtc = base.add(Duration(minutes: 720 - tzMin));
    final nc = _core(noonUtc);
    final cosH = math.cos(_r(90.833)) / (math.cos(_r(lat)) * math.cos(nc.decl)) -
        math.tan(_r(lat)) * math.tan(nc.decl);
    String sunrise, sunset, dayLen;
    final noonMin = 720 - 4 * lon - nc.eqt + tzMin;
    final solarNoon = _hmMin(noonMin);
    if (cosH > 1) {
      sunrise = sunset = 'Sooraj nahi niklega';
      dayLen = '0h (polar night)';
    } else if (cosH < -1) {
      sunrise = sunset = 'Sooraj nahi doobega';
      dayLen = '24h (midnight sun)';
    } else {
      final h0 = _d(math.acos(cosH));
      sunrise = _hmMin(720 - 4 * (lon + h0) - nc.eqt + tzMin);
      sunset = _hmMin(720 - 4 * (lon - h0) - nc.eqt + tzMin);
      final len = 8 * h0;
      dayLen = '${(len / 60).floor()}h ${(len % 60).round()}m';
    }

    // tracker (2-axis)
    final idealTilt = up ? 90 - sun.elev : kParkTilt;
    final idealAz = up ? sun.az : kParkAz;

    // fixed panel
    final cosF = _cosInc(sun.elev, sun.az, fTilt, fAz);
    final incF = _d(math.acos(_clamp(cosF, -1, 1)));
    final powerF = up ? math.max(0.0, cosF) * 100 : 0.0;

    // clear-sky estimate (Meinel)
    double am = 0, dni = 0;
    if (up) {
      am = 1 /
          (math.cos(_r(zenith)) +
              0.50572 * math.pow(96.07995 - zenith, -1.6364).toDouble());
      dni = 1353 * math.pow(0.7, math.pow(am, 0.678).toDouble()).toDouble();
    }
    final fixedIrr = dni * math.max(0.0, cosF);

    // hourly table
    final rows = <TableRow>[];
    TableRow hdr(List<String> c) => TableRow(
          children: c
              .map((e) => Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Text(e,
                        style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                            color: kTeal)),
                  ))
              .toList(),
        );
    rows.add(hdr(['Waqt', 'Elev', 'Azimuth', 'Tilt', 'Fixed %']));
    for (int h = 0; h < 24; h++) {
      final u = base.add(Duration(minutes: h * 60 - tzMin));
      final s = sunPosition(u, lat, lon);
      if (s.elev <= 0) continue;
      final pw = math.max(0.0, _cosInc(s.elev, s.az, fTilt, fAz)) * 100;
      rows.add(TableRow(
        children: [
          '${h.toString().padLeft(2, '0')}:00',
          '${_f(s.elev, 1)}°',
          '${_f(s.az, 1)}°',
          '${_f(90 - s.elev, 1)}°',
          '${_f(pw, 0)}%',
        ]
            .map((e) => Padding(
                  padding: const EdgeInsets.symmetric(vertical: 3),
                  child: Text(e, style: const TextStyle(fontSize: 12)),
                ))
            .toList(),
      ));
    }

    return GradientBg(
      child: Scaffold(
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          title: const Text('Solar Calculator'),
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 24),
          children: [
            _card([
              _title('Input'),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  OutlinedButton.icon(
                    onPressed: _pickDate,
                    icon: const Icon(Icons.calendar_today, size: 18),
                    label: Text('${_date.day}/${_date.month}/${_date.year}'),
                  ),
                  OutlinedButton.icon(
                    onPressed: _pickTime,
                    icon: const Icon(Icons.access_time, size: 18),
                    label: Text(_time.format(context)),
                  ),
                  FilledButton.tonal(
                    onPressed: () {
                      final n = DateTime.now();
                      setState(() {
                        _date = DateTime(n.year, n.month, n.day);
                        _time = TimeOfDay(hour: n.hour, minute: n.minute);
                      });
                    },
                    child: const Text('Abhi'),
                  ),
                ],
              ),
              const SizedBox(height: 10),
                            SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Location GPS se lo'),
                subtitle: Text(
                  !_useGps
                      ? 'Manual location'
                      : (gpsOk
                          ? 'GPS: ${lat.toStringAsFixed(5)}, ${lon.toStringAsFixed(5)}'
                              '${g.fix ? '' : '  (aakhri fix, abhi signal nahi)'}'
                          : 'GPS fix abhi nahi mili. Neeche wali location use ho rahi hai'),
                ),
                value: _useGps,
                onChanged: (v) => setState(() => _useGps = v),
              ),
              Wrap(
                spacing: 8,
                runSpacing: 10,
                children: [
                  _field('UTC offset (PKT=5)', _tzC),
                  _field('Latitude', _latC, enabled: !useG),
                  _field('Longitude', _lonC, enabled: !useG),
                  _field('Fixed tilt', _ftC),
                  _field('Fixed azimuth', _faC),
                ],
              ),
            ]),
            _card([
              _title('Sooraj ki position'),
              _row('Elevation (altitude)', '${_f(sun.elev)}°',
                  color: up ? Colors.amber : Colors.white54),
              _row('Azimuth (N=0, E=90, S=180)', '${_f(sun.az)}°',
                  color: Colors.amber),
              _row('Zenith angle', '${_f(zenith)}°'),
              _row('Declination', '${_f(_d(core.decl))}°'),
              _row('Hour angle', '${_f(haDeg)}°'),
              _row('Equation of time', '${_f(core.eqt)} min'),
              _row('Solar time', _hmMin(tst)),
              _row('Day of year', '${core.doy}'),
              _row('Halat', up ? 'Din (sooraj upar)' : 'Raat (sooraj horizon ke neeche)'),
            ]),
            _card([
              _title('Din ka hisaab'),
              _row('Sunrise', sunrise),
              _row('Solar noon', solarNoon),
              _row('Sunset', sunset),
              _row('Din ki lambai', dayLen),
            ]),
            _card([
              _title('Tracker panel (2-axis, ideal)'),
              _row('Ideal Tilt (0=flat, 90=khara)',
                  up ? '${_f(idealTilt)}°' : 'Raat: park ${_f(kParkTilt)}°',
                  color: kTeal),
              _row('Ideal Azimuth',
                  up ? '${_f(idealAz)}°' : 'Raat: park ${_f(kParkAz)}°',
                  color: kTeal),
              _row('Incidence angle', up ? '0.00° (seedha)' : '--'),
              _row('Tracker power (relative)', up ? '100%' : '0%'),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: (up && widget.isConnected())
                      ? () {
                          final t = idealTilt - kTiltOffsetDeg;
                          final a = idealAz - kAzOffsetDeg;
                          widget.send('GOTO,${_f(t, 1)},${_f(a, 1)}');
                          ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                              content: Text('GOTO bheja: ${_f(t, 1)}, ${_f(a, 1)}')));
                        }
                      : null,
                  icon: const Icon(Icons.send),
                  label: Text(widget.isConnected()
                      ? 'Ideal ko hardware par bhejo'
                      : 'Pehle Bluetooth connect karein'),
                ),
              ),
            ]),
            _card([
              _title('Fixed panel (${_f(fTilt, 0)}° tilt, ${_f(fAz, 0)}° az)'),
              _row('Incidence angle', up ? '${_f(incF)}°' : '--'),
              _row('Cosine factor', up ? _f(cosF, 3) : '--'),
              _row('Cosine loss', up ? '${_f((1 - math.max(0.0, cosF)) * 100, 1)}%' : '--'),
              _row('Tracker ke muqable power', '${_f(powerF, 1)}%',
                  color: powerF > 80 ? Colors.greenAccent : Colors.orangeAccent),
              _row('Tracker ka faida', up && powerF > 0
                  ? '+${_f((100 / powerF - 1) * 100, 1)}%'
                  : '--'),
            ]),
            _card([
              _title('Clear-sky estimate'),
              _row('Air mass', up ? _f(am) : '--'),
              _row('Direct irradiance (tracker)', up ? '${_f(dni, 0)} W/m²' : '0 W/m²'),
              _row('Irradiance (fixed panel)', up ? '${_f(fixedIrr, 0)} W/m²' : '0 W/m²'),
              const Text(
                'Ye saaf aasman ka andaza hai (Meinel model). Badal, dhool aur nami shamil nahi.',
                style: TextStyle(fontSize: 11, color: Colors.white54),
              ),
            ]),
            _card([
              _title('Poore din ka table'),
              Table(
                columnWidths: const {
                  0: FlexColumnWidth(1.2),
                  1: FlexColumnWidth(1),
                  2: FlexColumnWidth(1.2),
                  3: FlexColumnWidth(1),
                  4: FlexColumnWidth(1),
                },
                children: rows,
              ),
              const SizedBox(height: 4),
              const Text('Tilt = tracker ka ideal tilt. Fixed % = upar diye fixed panel ki power.',
                  style: TextStyle(fontSize: 11, color: Colors.white54)),
            ]),
          ],
        ),
      ),
    );
  }
}
