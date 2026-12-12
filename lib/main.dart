import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bluetooth_serial/flutter_bluetooth_serial.dart';
import 'package:syncfusion_flutter_pdfviewer/pdfviewer.dart';
import 'main.dart';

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
