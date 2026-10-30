import 'dart:async';
import 'dart:convert';
import 'dart:developer' as developer;
import 'dart:io';

// Tylko instrumentacja testowa: te same RPC pamięci, z których korzysta DevTools.
// Brak dodatkowego pakietu i brak połączenia z internetem (pętla lokalna VM).
class MemoryProbe {
  MemoryProbe._(this._socket) {
    _subscription = _socket.listen((message) {
      final data = jsonDecode(message as String) as Map<String, dynamic>;
      final pending = _pending.remove(data['id']);
      if (pending == null) return;
      if (data['error'] != null) {
        pending.completeError(StateError('${data['error']}'));
      } else {
        pending.complete(data['result'] as Map<String, dynamic>);
      }
    });
  }
  final WebSocket _socket;
  late final StreamSubscription<dynamic> _subscription;
  final _pending = <String, Completer<Map<String, dynamic>>>{};
  var _sequence = 0;
  late String _isolate;
  static Future<MemoryProbe> connect() async {
    final info = await developer.Service.getInfo();
    final server = info.serverUri;
    if (server == null) throw StateError('Brak VM Service.');
    final probe = MemoryProbe._(
      await WebSocket.connect(
        server.resolve('ws').replace(scheme: 'ws').toString(),
      ),
    );
    final vm = await probe._call('getVM');
    final isolates = vm['isolates'] as List;
    final main = isolates.cast<Map<String, dynamic>>().firstWhere(
      (item) => item['name'] == 'main',
      orElse: () => isolates.first as Map<String, dynamic>,
    );
    probe._isolate = main['id'] as String;
    return probe;
  }

  Future<Map<String, dynamic>> _call(
    String method, [
    Map<String, Object?> parameters = const {},
  ]) async {
    final id = '${++_sequence}';
    final completer = Completer<Map<String, dynamic>>();
    _pending[id] = completer;
    _socket.add(
      jsonEncode({
        'jsonrpc': '2.0',
        'id': id,
        'method': method,
        'params': parameters,
      }),
    );
    try {
      return await completer.future.timeout(const Duration(seconds: 10));
    } finally {
      _pending.remove(id);
    }
  }

  Future<Map<String, dynamic>> sample() async {
    final allocation = await _call('getAllocationProfile', {
      'isolateId': _isolate,
      'gc': true,
    });
    // Migawka po GC, przed alokacją dużej odpowiedzi JSON w tym izolacie.
    final usage =
        allocation['memoryUsage'] as Map<String, dynamic>? ??
        await _call('getMemoryUsage', {'isolateId': _isolate});
    final classes = <String, Object?>{};
    const tracked = {
      'TextEditingController',
      'LocationController',
      '_RefuelingFormScreenState',
      'HttpGeocodingService',
      'GeolocatorLocationService',
    };
    for (final member in allocation['members'] as List) {
      final name = (member['class'] as Map)['name'];
      if (tracked.contains(name)) {
        classes[name as String] = {
          'instances': member['instancesCurrent'],
          'bytes': member['bytesCurrent'],
        };
      }
    }
    return {
      'heap_usage_bytes': usage['heapUsage'],
      'heap_capacity_bytes': usage['heapCapacity'],
      'external_usage_bytes': usage['externalUsage'],
      'process_rss_bytes': ProcessInfo.currentRss,
      'classes_after_gc': classes,
    };
  }

  Future<void> close() async {
    await _socket.close();
    await _subscription.cancel();
  }
}
