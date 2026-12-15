import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'ble.dart';
import 'main.dart';

class _Entry {
  final String dir;
  final String text;
  final DateTime t = DateTime.now();
  _Entry(this.dir, this.text);
}

class BtTestPage extends StatefulWidget {
  final BleSerial ble;
  const BtTestPage({super.key, required this.ble});

  @override
  State<BtTestPage> createState() => _BtTestPageState();
}

class _BtTestPageState extends State<BtTestPage> {
  final List<_Entry> _log = [];
  final TextEditingController _input = TextEditingController();
  final ScrollController _scroll = ScrollController();
  StreamSubscription<List<int>>? _rxSub;
  StreamSubscription<String>? _txSub;
  String _pending = '';
  bool _hex = false;
  bool _addNl = true;
  int _rxBytes = 0;

  @override
  void initState() {
    super.initState();
    _rxSub = widget.ble.rawBytes.listen(_onRx);
    _txSub = widget.ble.sent.listen((s) => _add('TX', s.trim()));
  }

  @override
  void dispose() {
    _rxSub?.cancel();
    _txSub?.cancel();
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _onRx(List<int> d) {
    _rxBytes += d.length;
    if (_hex) {
      final h = d.map((b) => b.toRadixString(16).padLeft(2, '0').toUpperCase()).join(' ');
      _add('RX', h);
      return;
    }
    _pending += utf8.decode(d, allowMalformed: true);
    while (_pending.contains('\n')) {
      final i = _pending.indexOf('\n');
      final line = _pending.substring(0, i).replaceAll('\r', '');
      _pending = _pending.substring(i + 1);
      _add('RX', line);
    }
    if (mounted) setState(() {});
  }

  void _add(String dir, String text) {
    if (!mounted) return;
    setState(() {
      _log.add(_Entry(dir, text));
      if (_log.length > 500) _log.removeAt(0);
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.jumpTo(_scroll.position.maxScrollExtent);
      }
    });
  }

  void _send(String text) {
    if (!widget.ble.isConnected) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Pehle Bluetooth connect karein')));
      return;
    }
    widget.ble.send(_addNl ? '$text\n' : text);
  }

  String _hms(DateTime t) =>
      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}:${t.second.toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final connected = widget.ble.isConnected;
    final extra = (!_hex && _pending.isNotEmpty) ? 1 : 0;

    return GradientBg(
      child: Scaffold(
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          title: const Text('Bluetooth Test'),
          actions: [
            IconButton(
              tooltip: _hex ? 'Text view' : 'Hex view',
              icon: Icon(_hex ? Icons.text_fields : Icons.hexagon_outlined),
              onPressed: () => setState(() => _hex = !_hex),
            ),
            IconButton(
              tooltip: 'Copy log',
              icon: const Icon(Icons.copy),
              onPressed: () {
                final all = _log.map((e) => '${_hms(e.t)} ${e.dir} ${e.text}').join('\n');
                Clipboard.setData(ClipboardData(text: all));
                ScaffoldMessenger.of(context)
                    .showSnackBar(const SnackBar(content: Text('Log copy ho gaya')));
              },
            ),
            IconButton(
              tooltip: 'Clear',
              icon: const Icon(Icons.delete_outline),
              onPressed: () => setState(() {
                _log.clear();
                _pending = '';
                _rxBytes = 0;
              }),
            ),
          ],
        ),
        body: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
              child: Row(
                children: [
                  Chip(
                    avatar: Icon(
                      connected ? Icons.bluetooth_connected : Icons.bluetooth_disabled,
                      size: 18,
                    ),
                    label: Text(connected ? 'Connected' : 'Not connected'),
                    backgroundColor:
                        connected ? Colors.green.shade900 : Colors.orange.shade900,
                  ),
                  const SizedBox(width: 8),
                  Text('RX: $_rxBytes bytes',
                      style: const TextStyle(color: Colors.white70)),
                  const Spacer(),
                  const Text('+\\n', style: TextStyle(color: Colors.white70)),
                  Switch(
                    value: _addNl,
                    onChanged: (v) => setState(() => _addNl = v),
                  ),
                ],
              ),
            ),
            Expanded(
              child: Container(
                margin: const EdgeInsets.symmetric(horizontal: 12),
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.black.withOpacity(0.4),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: kTeal.withOpacity(0.35)),
                ),
                child: (_log.isEmpty && extra == 0)
                    ? const Center(
                        child: Text(
                          'STM32 se aane wala text yahan dikhega.\nNeeche PING ya GET_ALL bhej kar dekhein.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: Colors.white54),
                        ),
                      )
                    : ListView.builder(
                        controller: _scroll,
                        itemCount: _log.length + extra,
                        itemBuilder: (_, i) {
                          if (i >= _log.length) {
                            return Text('RX  $_pending ...',
                                style: const TextStyle(
                                    fontFamily: 'monospace',
                                    fontSize: 13,
                                    color: Colors.white38));
                          }
                          final e = _log[i];
                          final isRx = e.dir == 'RX';
                          return Padding(
                            padding: const EdgeInsets.symmetric(vertical: 1),
                            child: Text(
                              '${_hms(e.t)}  ${e.dir}  ${e.text}',
                              style: TextStyle(
                                fontFamily: 'monospace',
                                fontSize: 13,
                                color: isRx ? kTeal : Colors.amber,
                              ),
                            ),
                          );
                        },
                      ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
              child: Wrap(
                spacing: 8,
                children: [
                  ActionChip(label: const Text('PING'), onPressed: () => _send('PING')),
                  ActionChip(label: const Text('GET_ALL'), onPressed: () => _send('GET_ALL')),
                  ActionChip(label: const Text('STOP_ALL'), onPressed: () => _send('STOP_ALL')),
                ],
              ),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(
                  12, 8, 12, 12 + MediaQuery.of(context).viewInsets.bottom),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _input,
                      decoration: const InputDecoration(
                        hintText: 'Text likhein (jaise MODE,AUTO)',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                      onSubmitted: (v) {
                        if (v.isNotEmpty) {
                          _send(v);
                          _input.clear();
                        }
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    onPressed: () {
                      final v = _input.text;
                      if (v.isNotEmpty) {
                        _send(v);
                        _input.clear();
                      }
                    },
                    child: const Icon(Icons.send),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
