import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'ble.dart';
import 'main.dart';
import 'pages.dart';
import 'bt_test.dart';
import 'solar3d.dart';
import 'solar_calc.dart';
import 'custom_time_card.dart';
import 'stm_control.dart';

class TrackerHomePage extends StatefulWidget {
  const TrackerHomePage({super.key});

  @override
  State<TrackerHomePage> createState() => _TrackerHomePageState();
}

class _TrackerHomePageState extends State<TrackerHomePage> {
  final BleSerial _ble = BleSerial();
  late final StmHub _hub;
  StreamSubscription<String>? _lineSub;
  bool _isConnecting = false;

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
  double? _gpsLatVal;
  double? _gpsLonVal;
  String _pktTime = '--:--:--';

  double _accDeg = 0.0;
  double _tempC = 0.0;
  String _rawAcc = '0, 0, 0';

  Timer? _pollTimer;

  bool get _isConnected => _ble.isConnected;

  @override
  void initState() {
    super.initState();
    _hub = StmHub(
      send: _sendCmd,
      lines: _ble.lines,
      onSetOk: () {
        if (mounted) setState(() => _mode = 'AUTO');
        _sendCmd('GET_ALL');
      },
    );
    _pollTimer = Timer.periodic(const Duration(seconds: 2), (_) {
      if (_isConnected) {
        _sendCmd('GET_ALL');
      }
    });
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    _hub.dispose();
    _lineSub?.cancel();
    _ble.disconnect();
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
      await _ble.connect(selected, () {
        if (mounted) setState(() {});
      });
      _lineSub?.cancel();
      _lineSub = _ble.lines.listen(_parseLine);
      if (!mounted) return;
      setState(() => _isConnecting = false);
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
    _ble.send('$cmd\n');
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
        final la = double.tryParse(_lat);
        final lo = double.tryParse(_lon);
        if (_gpsFix && la != null && lo != null && !(la == 0 && lo == 0)) {
          _gpsLatVal = la;
          _gpsLonVal = lo;
        }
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

  TrackerSnapshot _snapshot() => TrackerSnapshot(
        tilt: _tiltDeg,
        tgtTilt: _targetTiltDeg,
        az: _azDeg,
        tgtAz: _targetAzDeg,
        lat: _gpsLatVal,
        lon: _gpsLonVal,
        gpsFix: _gpsFix,
        mode: _mode,
        fsm: _fsmState,
      );

  void _openPage(Widget page) {
    Navigator.of(context).pop();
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
                Text('Test Bench Controller', style: TextStyle(color: Colors.white60)),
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
            leading: const Icon(Icons.threed_rotation, color: kTeal),
            title: const Text('3D Solar View'),
            onTap: () => _openPage(Solar3DPage(
              snapshot: _snapshot,
              send: _sendCmd,
              isConnected: () => _isConnected,
            )),
          ),
          ListTile(
            leading: const Icon(Icons.calculate, color: kTeal),
            title: const Text('Solar Calculator'),
            onTap: () => _openPage(SolarCalcPage(
              gps: () => GpsInfo(_gpsLatVal, _gpsLonVal, _gpsFix),
              send: _sendCmd,
              isConnected: () => _isConnected,
            )),
          ),
          ListTile(
            leading: const Icon(Icons.bug_report, color: kTeal),
            title: const Text('Bluetooth Test'),
            onTap: () => _openPage(BtTestPage(ble: _ble)),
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
                  _isConnected ? Icons.bluetooth_connected : Icons.bluetooth,
                ),
                label: Text(
                  _isConnecting
                      ? 'Connecting...'
                      : (_isConnected ? 'Connected' : 'Connect BT'),
                ),
              ),
            ),
          ],
        ),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Reveal(index: 0, child: _buildModeBanner()),
            const SizedBox(height: 10),
            StmStatusCard(hub: _hub),
            const SizedBox(height: 14),
            Reveal(index: 1, child: _buildMotorControlCard()),
            const SizedBox(height: 14),
            ManualAngleCard(connected: _isConnected, hub: _hub),
            const SizedBox(height: 14),
            QuickActionsCard(
              connected: _isConnected,
              hub: _hub,
              onAuto: () => _setMode('AUTO'),
            ),
            const SizedBox(height: 14),
            Reveal(index: 2, child: _buildGpsCard()),
            const SizedBox(height: 14),
            Reveal(index: 3, child: _buildMpuCard()),
            const SizedBox(height: 14),
            Reveal(
              index: 4,
              child: CustomTimeCard(
                connected: _isConnected,
                hub: _hub,
                gpsLat: _gpsLatVal,
                gpsLon: _gpsLonVal,
              ),
            ),
            const SizedBox(height: 14),
            Reveal(index: 5, child: _buildCreditsCard()),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }

  Widget _buildModeBanner() {
    final isAuto = _mode == 'AUTO';
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'WORKING MODE: $_mode',
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                      ),
                      Text(
                        'FSM State: $_fsmState',
                        style: TextStyle(color: Colors.grey.shade400),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: Colors.red.shade700,
                    foregroundColor: Colors.white,
                  ),
                  onPressed: () {
                    _manualMotor('TILT', 'STOP');
                    _manualMotor('AZ', 'STOP');
                    _sendCmd('STOP_ALL');
                  },
                  icon: const Icon(Icons.stop_circle),
                  label: const Text('STOP ALL'),
                ),
              ],
            ),
            const SizedBox(height: 12),
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(
                  value: 'AUTO',
                  label: Text('Normal Auto Mode'),
                  icon: Icon(Icons.wb_sunny),
                ),
                ButtonSegment(
                  value: 'MANUAL',
                  label: Text('Manual Test Mode'),
                  icon: Icon(Icons.tune),
                ),
              ],
              selected: {_mode},
              onSelectionChanged: (s) => _setMode(s.first),
            ),
            if (!isAuto)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  'Manual mode active: auto tracking loop motors ko nahi chalayega.',
                  style: TextStyle(fontSize: 12, color: Colors.teal.shade200),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildMotorControlCard() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Manual Motor Control',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                const Text('PWM Speed:'),
                Expanded(
                  child: Slider(
                    value: _pwmDuty,
                    min: 20,
                    max: 100,
                    divisions: 16,
                    label: '${_pwmDuty.round()}%',
                    onChanged: (v) => setState(() => _pwmDuty = v),
                  ),
                ),
                Text('${_pwmDuty.round()}%'),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'Tilt Motor (Meas: ${_tiltDeg.toStringAsFixed(1)}° | Target: ${_targetTiltDeg.toStringAsFixed(1)}°)',
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _manualMotor('TILT', 'FWD'),
                    icon: const Icon(Icons.arrow_upward),
                    label: const Text('Tilt FWD'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: FilledButton.tonal(
                    onPressed: () => _manualMotor('TILT', 'STOP'),
                    child: const Text('Stop'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _manualMotor('TILT', 'REV'),
                    icon: const Icon(Icons.arrow_downward),
                    label: const Text('Tilt REV'),
                  ),
                ),
              ],
            ),
            const Divider(height: 24),
            Text(
              'Rotate / Azimuth Motor (Est: ${_azDeg.toStringAsFixed(1)}° | Target: ${_targetAzDeg.toStringAsFixed(1)}°)',
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _manualMotor('AZ', 'FWD'),
                    icon: const Icon(Icons.rotate_left),
                    label: const Text('Rotate L'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: FilledButton.tonal(
                    onPressed: () => _manualMotor('AZ', 'STOP'),
                    child: const Text('Stop'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _manualMotor('AZ', 'REV'),
                    icon: const Icon(Icons.rotate_right),
                    label: const Text('Rotate R'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildGpsCard() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'GPS Module Data',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                ),
                Chip(
                  label: Text(_gpsFix ? 'FIX LOCKED' : 'NO FIX'),
                  backgroundColor:
                      _gpsFix ? Colors.green.shade900 : Colors.orange.shade900,
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text('Latitude: $_lat°   |   Longitude: $_lon°'),
            const SizedBox(height: 4),
            Text('PKT Time: $_pktTime'),
          ],
        ),
      ),
    );
  }

  Widget _buildMpuCard() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'MPU6050 Sensor Data',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),
            const SizedBox(height: 8),
            Text('Fused Tilt: ${_tiltDeg.toStringAsFixed(1)}°'),
            Text('Accel Only Angle: ${_accDeg.toStringAsFixed(1)}°'),
            Text('Temperature: ${_tempC.toStringAsFixed(1)} °C'),
            Text('Raw Accel (X, Y, Z): $_rawAcc'),
          ],
        ),
      ),
    );
  }

  Widget _buildCreditsCard() {
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () {
          Navigator.of(context)
              .push(MaterialPageRoute(builder: (_) => const AboutPage()));
        },
        child: const Padding(
          padding: EdgeInsets.all(14),
          child: Row(
            children: [
              Icon(Icons.groups, color: kTeal, size: 32),
              SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Developed By', style: TextStyle(fontWeight: FontWeight.bold)),
                    Text('Hassan Raza • Sufyan • Gulam Qadir',
                        style: TextStyle(fontSize: 12, color: Colors.white70)),
                    Text('Supervisor: Mr. Farhan Butt',
                        style: TextStyle(fontSize: 12, color: Colors.white70)),
                  ],
                ),
              ),
              Icon(Icons.chevron_right),
            ],
          ),
        ),
      ),
    );
  }
}
