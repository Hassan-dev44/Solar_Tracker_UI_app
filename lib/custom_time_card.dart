import 'dart:async';
import 'package:flutter/cupertino.dart' show CupertinoPicker;
import 'package:flutter/material.dart';
import 'main.dart';

class CustomTimeCard extends StatefulWidget {
  final bool connected;
  final void Function(String) send; // '\n' home ka _sendCmd khud lagata hai
  final Stream<String> lines;
  final VoidCallback onSetOk;
  final double? gpsLat, gpsLon;
  const CustomTimeCard({
    super.key,
    required this.connected,
    required this.send,
    required this.lines,
    required this.onSetOk,
    this.gpsLat,
    this.gpsLon,
  });

  @override
  State<CustomTimeCard> createState() => _CustomTimeCardState();
}

class _CustomTimeCardState extends State<CustomTimeCard> {
  late DateTime _date;
  int _h = 12, _m = 0, _s = 0;
  final _latC = TextEditingController(text: '31.6939');
  final _lonC = TextEditingController(text: '74.2505');
  StreamSubscription<String>? _sub;
  Timer? _timeout;
  String _status = 'Date, time aur location chunein';
  Color _statusColor = Colors.white70;
  bool _waiting = false;

  @override
  void initState() {
    super.initState();
    final n = DateTime.now();
    _date = DateTime(n.year, n.month, n.day);
    _h = n.hour;
    _m = n.minute;
    _s = 0;
    _sub = widget.lines.listen(_onLine);
  }

  @override
  void dispose() {
    _sub?.cancel();
    _timeout?.cancel();
    _latC.dispose();
    _lonC.dispose();
    super.dispose();
  }

  String _2(int v) => v.toString().padLeft(2, '0');

  void _setStatus(String t, Color c, {bool waiting = false}) {
    if (!mounted) return;
    setState(() {
      _status = t;
      _statusColor = c;
      _waiting = waiting;
    });
  }

  void _onLine(String raw) {
    final line = raw.trim();
    if (!_waiting) return;
    if (line == 'OK,SET') {
      _timeout?.cancel();
      _setStatus('Panel set ho raha hai', Colors.greenAccent);
      widget.onSetOk();
    } else if (line == 'ERR,SET') {
      _timeout?.cancel();
      _setStatus('Command ghalat hai', Colors.redAccent);
    }
  }

  void _sendAndWait(String cmd) {
    widget.send(cmd);
    _timeout?.cancel();
    _setStatus('Bhej diya, jawab ka intezar...', Colors.amber, waiting: true);
    _timeout = Timer(const Duration(seconds: 3), () {
      if (_waiting) _setStatus('Koi jawab nahi', Colors.orangeAccent);
    });
  }

  Future<void> _pickDate() async {
    final d = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2000),
      lastDate: DateTime(2099, 12, 31),
      helpText: 'Date chunein',
      builder: (ctx, child) => Theme(
        data: Theme.of(ctx).copyWith(
          colorScheme: Theme.of(ctx).colorScheme.copyWith(
                primary: kTeal,
                onPrimary: Colors.black,
                surface: const Color(0xFF0D1B2A),
              ),
        ),
        child: child!,
      ),
    );
    if (d != null) setState(() => _date = d);
  }

  Widget _wheel(int count, int initial, ValueChanged<int> onChanged) {
    return Expanded(
      child: CupertinoPicker(
        itemExtent: 42,
        looping: true,
        scrollController: FixedExtentScrollController(initialItem: initial),
        onSelectedItemChanged: onChanged,
        children: List.generate(
          count,
          (i) => Center(
            child: Text(_2(i),
                style: const TextStyle(fontSize: 28, color: Colors.white)),
          ),
        ),
      ),
    );
  }

  Future<void> _pickTime() async {
    int h = _h, m = _m, s = _s;
    await showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF0D1B2A),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => SizedBox(
        height: 330,
        child: Column(
          children: [
            const SizedBox(height: 14),
            const Text('Time chunein (24 ghanta)',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
            const Padding(
              padding: EdgeInsets.only(top: 6),
              child: Text('Ghanta      Minute      Second',
                  style: TextStyle(color: kTeal, fontSize: 12)),
            ),
            Expanded(
              child: Row(
                children: [
                  _wheel(24, h, (v) => h = v),
                  const Text(':', style: TextStyle(fontSize: 28)),
                  _wheel(60, m, (v) => m = v),
                  const Text(':', style: TextStyle(fontSize: 28)),
                  _wheel(60, s, (v) => s = v),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: () => Navigator.of(ctx).pop(),
                  child: const Text('Done'),
                ),
              ),
            ),
          ],
        ),
      ),
    );
    setState(() {
      _h = h;
      _m = m;
      _s = s;
    });
  }

  void _setPanel() {
    final lat = double.tryParse(_latC.text.trim().replaceAll(',', '.'));
    final lon = double.tryParse(_lonC.text.trim().replaceAll(',', '.'));
    if (lat == null || lon == null) {
      _setStatus('Latitude aur Longitude likhein (jaise 31.6939)', Colors.redAccent);
      return;
    }
    if (lat < -66 || lat > 66) {
      _setStatus('Latitude -66 se 66 ke beech honi chahiye', Colors.redAccent);
      return;
    }
    if (lon < -180 || lon > 180) {
      _setStatus('Longitude -180 se 180 ke beech honi chahiye', Colors.redAccent);
      return;
    }
    final yy = _2(_date.year % 100);
    final cmd = 'SET,${_2(_date.day)}.${_2(_date.month)}.$yy,'
        '${_2(_h)}:${_2(_m)}:${_2(_s)},'
        '${lat.toStringAsFixed(4)},${lon.toStringAsFixed(4)}';
    _sendAndWait(cmd);
  }

  void _useGps() => _sendAndWait('SET,GPS');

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
                Icon(Icons.edit_calendar, color: kTeal),
                SizedBox(width: 8),
                Text('Custom Location & Time',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _pickDate,
                    icon: const Icon(Icons.calendar_month),
                    label: Text('${_2(_date.day)}.${_2(_date.month)}.${_date.year}'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _pickTime,
                    icon: const Icon(Icons.schedule),
                    label: Text('${_2(_h)}:${_2(_m)}:${_2(_s)}'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            const Text('Time Pakistan time (UTC+5) maana jata hai',
                style: TextStyle(fontSize: 11, color: Colors.white54)),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _latC,
                    keyboardType: const TextInputType.numberWithOptions(
                        decimal: true, signed: true),
                    decoration: const InputDecoration(
                      labelText: 'Latitude (-66 .. 66)',
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: _lonC,
                    keyboardType: const TextInputType.numberWithOptions(
                        decimal: true, signed: true),
                    decoration: const InputDecoration(
                      labelText: 'Longitude (-180 .. 180)',
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
              ],
            ),
            if (widget.gpsLat != null && widget.gpsLon != null)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: () => setState(() {
                    _latC.text = widget.gpsLat!.toStringAsFixed(4);
                    _lonC.text = widget.gpsLon!.toStringAsFixed(4);
                  }),
                  icon: const Icon(Icons.my_location, size: 16),
                  label: const Text('GPS ki location fields mein bharo'),
                ),
              ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: c ? _setPanel : null,
                    icon: const Icon(Icons.send),
                    label: const Text('Set Panel'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: FilledButton.tonalIcon(
                    onPressed: c ? _useGps : null,
                    icon: const Icon(Icons.gps_fixed),
                    label: const Text('Use GPS'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                if (_waiting)
                  const Padding(
                    padding: EdgeInsets.only(right: 8),
                    child: SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(strokeWidth: 2)),
                  ),
                Expanded(
                  child: Text(
                    c ? _status : 'Pehle Bluetooth connect karein',
                    style: TextStyle(color: c ? _statusColor : Colors.orangeAccent),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
