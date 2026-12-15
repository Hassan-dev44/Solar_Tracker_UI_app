import 'dart:async';
import 'dart:convert';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';

/// HM-10 / HC-08 / BLE "HC-05" style UART bridge.
/// Pehle known UART services try karta hai, warna koi bhi
/// notify + write wali characteristic dhoond leta hai.
class BleSerial {
  BluetoothDevice? device;
  BluetoothCharacteristic? _tx; // phone -> module (write)
  StreamSubscription<List<int>>? _rxSub;
  StreamSubscription<BluetoothConnectionState>? _stateSub;
  final _lines = StreamController<String>.broadcast();
  String _buf = '';

  Stream<String> get lines => _lines.stream;
  bool get isConnected => device != null && device!.isConnected && _tx != null;

  static const _knownServices = [
    'ffe0', // HM-10, HC-08, AT-09
    '6e400001-b5a8-f393-e0a9-e50e24dcca9e', // Nordic UART
    'fff0',
    'ffe5',
  ];

  Future<void> connect(BluetoothDevice d, void Function() onDisconnected) async {
    await disconnect();
    await d.connect(timeout: const Duration(seconds: 15), autoConnect: false);
    device = d;

    _stateSub = d.connectionState.listen((s) {
      if (s == BluetoothConnectionState.disconnected) {
        _tx = null;
        onDisconnected();
      }
    });

    final services = await d.discoverServices();
    BluetoothCharacteristic? rx;
    BluetoothCharacteristic? tx;

    // 1) known UART services
    for (final s in services) {
      final id = s.uuid.str.toLowerCase();
      final known = _knownServices.any((k) => id == k || id.contains('0000$k'));
      if (!known) continue;
      for (final c in s.characteristics) {
        if (c.properties.notify || c.properties.indicate) rx ??= c;
        if (c.properties.write || c.properties.writeWithoutResponse) tx ??= c;
      }
      if (rx != null && tx != null) break;
    }

    // 2) fallback: koi bhi notify + write
    if (rx == null || tx == null) {
      for (final s in services) {
        for (final c in s.characteristics) {
          if (rx == null && (c.properties.notify || c.properties.indicate)) rx = c;
          if (tx == null && (c.properties.write || c.properties.writeWithoutResponse)) tx = c;
        }
      }
    }

    if (rx == null || tx == null) {
      await d.disconnect();
      throw Exception('UART characteristic nahi mili (services: ${services.length})');
    }
    _tx = tx;

    await rx.setNotifyValue(true);
    _rxSub = rx.lastValueStream.listen((data) {
      _buf += utf8.decode(data, allowMalformed: true);
      while (_buf.contains('\n')) {
        final i = _buf.indexOf('\n');
        final line = _buf.substring(0, i).trim();
        _buf = _buf.substring(i + 1);
        if (line.isNotEmpty) _lines.add(line);
      }
    });
  }

  Future<void> send(String text) async {
    final c = _tx;
    if (c == null) return;
    final bytes = utf8.encode(text);
    final noResp = c.properties.writeWithoutResponse;
    const chunk = 20; // safe BLE payload
    for (var i = 0; i < bytes.length; i += chunk) {
      final end = (i + chunk < bytes.length) ? i + chunk : bytes.length;
      await c.write(bytes.sublist(i, end), withoutResponse: noResp);
    }
  }

  Future<void> disconnect() async {
    await _rxSub?.cancel();
    await _stateSub?.cancel();
    _rxSub = null;
    _stateSub = null;
    _tx = null;
    _buf = '';
    try {
      await device?.disconnect();
    } catch (_) {}
    device = null;
  }
}
