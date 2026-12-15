import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bluetooth_serial/flutter_bluetooth_serial.dart';
import 'package:syncfusion_flutter_pdfviewer/pdfviewer.dart';
import 'main.dart';
import 'dart:async';

class AboutPage extends StatelessWidget {
  const AboutPage({super.key});

  @override
  Widget build(BuildContext context) {
    return GradientBg(
      child: Scaffold(
        appBar: AppBar(backgroundColor: Colors.transparent, title: const Text('Developed By')),
        body: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            const Center(child: SolarLogo(size: 130)),
            const SizedBox(height: 16),
            const Center(
              child: Text('SOLAR TRACKER TEST BENCH',
                  style: TextStyle(
                      fontSize: 20, fontWeight: FontWeight.w900, letterSpacing: 2)),
            ),
            const SizedBox(height: 24),
            for (int i = 0; i < kTeam.length; i++)
              Reveal(
                index: i,
                child: Card(
                  child: ListTile(
                    leading: const CircleAvatar(
                      backgroundColor: Color(0xFF0F766E),
                      child: Icon(Icons.person, color: Colors.white),
                    ),
                    title: Text(kTeam[i][0],
                        style: const TextStyle(fontWeight: FontWeight.bold)),
                    subtitle: Text(kTeam[i][1]),
                  ),
                ),
              ),
            const SizedBox(height: 8),
            const Reveal(
              index: 3,
              child: Card(
                child: ListTile(
                  leading: Icon(Icons.school, color: kTeal, size: 32),
                  title: Text('Project Supervisor',
                      style: TextStyle(fontSize: 12, color: Colors.white60)),
                  subtitle: Text(kSupervisor,
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                ),
              ),
            ),
            const SizedBox(height: 8),
            const Reveal(
              index: 4,
              child: Card(
                child: ListTile(
                  leading: Icon(Icons.account_balance, color: kTeal, size: 32),
                  title: Text(kUni, style: TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: Text('Department of Electrical Engineering'),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class PdfPage extends StatefulWidget {
  final String title;
  final String asset;
  const PdfPage({super.key, required this.title, required this.asset});

  @override
  State<PdfPage> createState() => _PdfPageState();
}

class _PdfPageState extends State<PdfPage> {
  late final Future<ByteData> _future;

  @override
  void initState() {
    super.initState();
    _future = rootBundle.load(widget.asset);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: kBg1,
      appBar: AppBar(title: Text(widget.title), backgroundColor: kBg2),
      body: FutureBuilder<ByteData>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snap.hasError || snap.data == null) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  '${widget.title} ki file nahi mili.\n'
                  'GitHub repo mein ${widget.asset} upload karein.',
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }
          return SfPdfViewer.memory(snap.data!.buffer.asUint8List());
        },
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
  List<BluetoothDevice> _bonded = [];
  final List<BluetoothDiscoveryResult> _found = [];
  StreamSubscription<BluetoothDiscoveryResult>? _sub;
  bool _scanning = false;

  @override
  void initState() {
    super.initState();
    _loadBonded();
  }

  @override
  void dispose() {
    _sub?.cancel();
    FlutterBluetoothSerial.instance.cancelDiscovery();
    super.dispose();
  }

  Future<void> _loadBonded() async {
    final list = await FlutterBluetoothSerial.instance.getBondedDevices();
    if (mounted) setState(() => _bonded = list);
  }

  void _startScan() {
    _sub?.cancel();
    setState(() {
      _found.clear();
      _scanning = true;
    });
    _sub = FlutterBluetoothSerial.instance.startDiscovery().listen(
      (r) {
        if (!mounted) return;
        setState(() {
          final i = _found.indexWhere((e) => e.device.address == r.device.address);
          if (i >= 0) {
            _found[i] = r;
          } else {
            _found.add(r);
          }
        });
      },
      onDone: () {
        if (mounted) setState(() => _scanning = false);
      },
    );
  }

  Future<void> _stopScan() async {
    await _sub?.cancel();
    await FlutterBluetoothSerial.instance.cancelDiscovery();
    if (mounted) setState(() => _scanning = false);
  }

  Future<void> _pair(BluetoothDevice d) async {
    await _stopScan();
    final ok = await FlutterBluetoothSerial.instance.bondDeviceAtAddress(d.address);
    await _loadBonded();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(ok == true ? 'Pair ho gaya' : 'Pair nahi ho saka')),
    );
  }

  Future<void> _select(BluetoothDevice d) async {
    await _stopScan();
    if (mounted) Navigator.of(context).pop(d);
  }

  @override
  Widget build(BuildContext context) {
    final bondedAddrs = _bonded.map((e) => e.address).toSet();
    final newDevices =
        _found.where((r) => !bondedAddrs.contains(r.device.address)).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Bluetooth Devices'),
        actions: [
          TextButton.icon(
            onPressed: _scanning ? _stopScan : _startScan,
            icon: Icon(_scanning ? Icons.stop : Icons.search),
            label: Text(_scanning ? 'Stop' : 'Scan'),
          ),
        ],
        bottom: _scanning
            ? const PreferredSize(
                preferredSize: Size.fromHeight(3),
                child: LinearProgressIndicator(minHeight: 3),
              )
            : null,
      ),
      body: ListView(
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 16, 16, 4),
            child: Text('Paired devices',
                style: TextStyle(fontWeight: FontWeight.bold)),
          ),
          if (_bonded.isEmpty)
            const Padding(
              padding: EdgeInsets.all(16),
              child: Text('Koi paired device nahi. Upar Scan dabayein.'),
            ),
          for (final d in _bonded)
            ListTile(
              leading: const Icon(Icons.bluetooth_connected),
              title: Text(d.name ?? 'Unknown Device'),
              subtitle: Text(d.address),
              onTap: () => _select(d),
            ),
          const Divider(),
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 8, 16, 4),
            child: Text('Naye devices (tap karke pair karein)',
                style: TextStyle(fontWeight: FontWeight.bold)),
          ),
          if (newDevices.isEmpty)
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(_scanning ? 'Scan ho raha hai...' : 'Scan dabayein.'),
            ),
          for (final r in newDevices)
            ListTile(
              leading: const Icon(Icons.bluetooth),
              title: Text(r.device.name ?? 'Unknown Device'),
              subtitle: Text('${r.device.address}   RSSI: ${r.rssi}'),
              trailing: const Icon(Icons.link),
              onTap: () => _pair(r.device),
            ),
        ],
      ),
    );
  }
}
                  
