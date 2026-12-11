import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_bluetooth_serial/flutter_bluetooth_serial.dart';

void main() {
  runApp(const SolarTrackerApp());
}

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
      ),
      home: const TrackerHomePage(),
    );
  }
}

class TrackerHomePage extends StatefulWidget {
  const TrackerHomePage({super.key});

  @override
  State<TrackerHomePage> createState() => _TrackerHomePageState();
}

class _TrackerHomePageState extends State<TrackerHomePage> {
  BluetoothConnection? _connection;
  bool _isConnecting = false;
  String _rxBuffer = '';

  // System & Mode states
  String _mode = 'MANUAL';
  String _fsmState = 'IDLE';
  double _tiltDeg = 0.0;
  double _targetTiltDeg = 0.0;
  double _azDeg = 0.0;
  double _targetAzDeg = 0.0;
  double _pwmDuty = 60;

  // GPS states
  bool _gpsFix = false;
  String _lat = '30.6700';
  String _lon = '73.1100';
  String _pktTime = '--:--:--';

  // MPU6050 states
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
      await _connection?.dispose();
      final conn = await BluetoothConnection.toAddress(selected.address);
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
    _connection!.output.add(Uint8List.fromList(utf8.encode('$cmd\n')));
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
    // Expected formats:
    // STAT,MODE:AUTO,ST:TRACK_MOVE,TILT:18.4,TGT_TILT:22.0,AZ:10.0,TGT_AZ:14.0
    // GPS,FIX:1,LAT:30.6712,LON:73.1105,PKT:21:34:10
    // MPU,TILT:18.4,ACC:18.1,AX:120,AY:-410,AZ:16100,TEMP:26.5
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Solar Tracker Lab'),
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
          _buildModeBanner(),
          const SizedBox(height: 14),
          _buildMotorControlCard(),
          const SizedBox(height: 14),
          _buildGpsCard(),
          const SizedBox(height: 14),
          _buildMpuCard(),
        ],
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
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'WORKING MODE: $_mode',
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                    ),
                    Text(
                      'FSM State: $_fsmState',
                      style: TextStyle(color: Colors.grey.shade400),
                    ),
                  ],
                ),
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
}

class BondedDevicesPage extends StatefulWidget {
  const BondedDevicesPage({super.key});

  @override
  State<BondedDevicesPage> createState() => _BondedDevicesPageState();
}

class _BondedDevicesPageState extends State<BondedDevicesPage> {
  List<BluetoothDevice> _devices = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadDevices();
  }

  Future<void> _loadDevices() async {
    final list = await FlutterBluetoothSerial.instance.getBondedDevices();
    if (mounted) {
      setState(() {
        _devices = list;
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Select Paired Bluetooth')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _devices.isEmpty
              ? const Center(
                  child: Text('Pehle Android settings mein HC-05 pair karein.'),
                )
              : ListView.builder(
                  itemCount: _devices.length,
                  itemBuilder: (_, i) {
                    final d = _devices[i];
                    return ListTile(
                      leading: const Icon(Icons.bluetooth),
                      title: Text(d.name ?? 'Unknown Device'),
                      subtitle: Text(d.address),
                      onTap: () => Navigator.of(context).pop(d),
                    );
                  },
                ),
    );
  }
}
