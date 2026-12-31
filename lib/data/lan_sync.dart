// lib/data/lan_sync.dart
// Hot Sync over the local network. Any device can host a tiny HTTP server
// that shares its archive and accepts a merged archive back. The protocol
// is shared with the web and desktop apps:
//   GET  /arke/info           -> device info (JSON)
//   GET  /arke/archive        -> archive ZIP (needs X-Arke-Code)
//   POST /arke/archive        -> merge an archive ZIP (needs X-Arke-Code)
// Two-way sync: pull the host archive, merge it locally, push the merged
// archive back. Both devices end up with the same union of data.

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

const int kDefaultSyncPort = 47821;
const int kSyncDiscoveryPort = 47822;

class SyncDiscovery {
  final String name;
  final String address;
  final int port;
  const SyncDiscovery({required this.name, required this.address, required this.port});
}

/// Listens for UDP broadcasts from Hot Sync hosts on the local network.
Future<List<SyncDiscovery>> discoverSyncHosts({Duration timeout = const Duration(seconds: 2)}) async {
  final found = <String, SyncDiscovery>{};
  RawDatagramSocket? sock;
  try {
    sock = await RawDatagramSocket.bind(InternetAddress.anyIPv4, kSyncDiscoveryPort, reuseAddress: true);
    sock.broadcastEnabled = true;
    sock.listen((event) {
      if (event != RawSocketEvent.read) return;
      final dg = sock?.receive();
      if (dg == null) return;
      try {
        final parts = utf8.decode(dg.data).split('\t');
        if (parts.length < 3 || parts[0] != 'ARKESYNC1') return;
        final port = int.tryParse(parts[2]) ?? kDefaultSyncPort;
        final ip = dg.address.address;
        found['$ip:$port'] = SyncDiscovery(name: parts[1], address: ip, port: port);
      } catch (_) {}
    });
    await Future<void>.delayed(timeout);
  } catch (_) {
  } finally {
    try {
      sock?.close();
    } catch (_) {}
  }
  return found.values.toList();
}

class LanSyncException implements Exception {
  final String message;
  const LanSyncException(this.message);
  @override
  String toString() => message;
}

String normalizeSyncAddress(String raw) {
  var s = raw.trim();
  if (s.isEmpty) throw const LanSyncException('address is empty');
  if (!RegExp(r'^https?://', caseSensitive: false).hasMatch(s)) s = 'http://$s';
  while (s.endsWith('/')) {
    s = s.substring(0, s.length - 1);
  }
  final withoutScheme = s.replaceFirst(RegExp(r'^https?://', caseSensitive: false), '');
  if (!RegExp(r':\d+(/|$)').hasMatch(withoutScheme)) s = '$s:$kDefaultSyncPort';
  return s;
}

class LanSyncHost {
  HttpServer? _server;
  String code = '';
  int port = kDefaultSyncPort;
  String Function()? _stamp;
  RawDatagramSocket? _announceSock;
  Timer? _announceTimer;

  bool get running => _server != null;

  String get deviceName {
    try {
      final h = Platform.localHostname.trim();
      if (h.isNotEmpty && h.toLowerCase() != 'localhost') return h;
    } catch (_) {}
    return Platform.isAndroid ? 'Android device' : 'This device';
  }

  Future<void> start({
    required Future<List<int>> Function() buildArchive,
    required Future<void> Function(List<int> bytes) importArchive,
    String Function()? stamp,
  }) async {
    if (_server != null) return;
    final rng = Random.secure();
    code = (100000 + rng.nextInt(900000)).toString();
    _stamp = stamp;
    HttpServer server;
    try {
      server = await HttpServer.bind(InternetAddress.anyIPv4, kDefaultSyncPort, shared: false);
    } on SocketException {
      server = await HttpServer.bind(InternetAddress.anyIPv4, 0);
    }
    port = server.port;
    _server = server;
    server.listen((req) {
      unawaited(_handle(req, buildArchive, importArchive));
    });
    await _startAnnounce();
  }

  Future<void> _startAnnounce() async {
    await _stopAnnounce();
    try {
      final sock = await RawDatagramSocket.bind(InternetAddress.anyIPv4, 0);
      sock.broadcastEnabled = true;
      _announceSock = sock;
      void send() {
        if (_server == null) return;
        final data = utf8.encode('ARKESYNC1\t$deviceName\t$port');
        try {
          sock.send(data, InternetAddress('255.255.255.255'), kSyncDiscoveryPort);
          sock.send(data, InternetAddress.loopbackIPv4, kSyncDiscoveryPort);
        } catch (_) {}
      }

      send();
      _announceTimer = Timer.periodic(const Duration(milliseconds: 1500), (_) => send());
    } catch (_) {}
  }

  Future<void> _stopAnnounce() async {
    _announceTimer?.cancel();
    _announceTimer = null;
    try {
      _announceSock?.close();
    } catch (_) {}
    _announceSock = null;
  }

  Future<void> stop() async {
    await _stopAnnounce();
    final s = _server;
    _server = null;
    try {
      await s?.close(force: true);
    } catch (_) {}
  }

  Future<List<String>> addresses() async {
    final out = <String>[];
    try {
      final ifaces = await NetworkInterface.list(type: InternetAddressType.IPv4, includeLoopback: false);
      for (final i in ifaces) {
        for (final a in i.addresses) {
          if (!a.isLoopback && a.address.isNotEmpty) out.add(a.address);
        }
      }
    } catch (_) {}
    if (out.isEmpty) out.add('127.0.0.1');
    return out;
  }

  Future<void> _handle(
    HttpRequest req,
    Future<List<int>> Function() buildArchive,
    Future<void> Function(List<int> bytes) importArchive,
  ) async {
    final res = req.response;
    res.headers.set('Access-Control-Allow-Origin', '*');
    res.headers.set('Access-Control-Allow-Methods', 'GET, POST, OPTIONS');
    res.headers.set('Access-Control-Allow-Headers', 'Content-Type, X-Arke-Code');
    try {
      if (req.method == 'OPTIONS') {
        res.statusCode = 204;
        await res.close();
        return;
      }
      final path = req.uri.path;
      if (path == '/arke/info' && req.method == 'GET') {
        res.statusCode = 200;
        res.headers.contentType = ContentType.json;
        res.write(jsonEncode({
          'app': 'ark-e',
          'protocol': 1,
          'version': '3.0.0',
          'port': port,
          'name': deviceName,
          'stamp': _stamp?.call() ?? '',
        }));
        await res.close();
        return;
      }
      if (path != '/arke/archive') {
        res.statusCode = 404;
        await res.close();
        return;
      }
      final given = req.headers.value('x-arke-code') ?? req.uri.queryParameters['code'] ?? '';
      if (given != code) {
        res.statusCode = 403;
        res.headers.contentType = ContentType.json;
        res.write(jsonEncode({'ok': false, 'error': 'bad code'}));
        await res.close();
        return;
      }
      if (req.method == 'GET') {
        final bytes = await buildArchive();
        res.statusCode = 200;
        res.headers.set('Content-Type', 'application/zip');
        res.headers.set('Content-Length', bytes.length.toString());
        res.add(bytes);
        await res.close();
        return;
      }
      if (req.method == 'POST') {
        final chunks = <int>[];
        await for (final chunk in req) {
          chunks.addAll(chunk);
        }
        await importArchive(chunks);
        res.statusCode = 200;
        res.headers.contentType = ContentType.json;
        res.write(jsonEncode({'ok': true}));
        await res.close();
        return;
      }
      res.statusCode = 405;
      await res.close();
    } catch (e) {
      try {
        res.statusCode = 500;
        res.headers.contentType = ContentType.json;
        res.write(jsonEncode({'ok': false, 'error': '$e'}));
        await res.close();
      } catch (_) {}
    }
  }
}

class LanSyncClient {
  static Future<Map<String, dynamic>> info(String address) async {
    try {
      final base = normalizeSyncAddress(address);
      final client = HttpClient()..connectionTimeout = const Duration(seconds: 4);
      try {
        final req = await client.getUrl(Uri.parse('$base/arke/info')).timeout(const Duration(seconds: 5));
        final res = await req.close().timeout(const Duration(seconds: 6));
        if (res.statusCode != 200) {
          await res.drain<void>();
          return {};
        }
        final text = await utf8.decoder.bind(res).join();
        final d = jsonDecode(text);
        return d is Map ? Map<String, dynamic>.from(d) : {};
      } finally {
        client.close(force: true);
      }
    } catch (_) {
      return {};
    }
  }

  static Future<Map<String, dynamic>> sync({
    required String address,
    required String code,
    required Future<List<int>> Function() buildArchive,
    required Future<void> Function(List<int> bytes) importArchive,
  }) async {
    final base = normalizeSyncAddress(address);
    final pairCode = code.trim();
    if (pairCode.isEmpty) throw const LanSyncException('pairing code is empty');
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 10);
    try {
      final uri = Uri.parse('$base/arke/archive');
      final getReq = await client.getUrl(uri).timeout(const Duration(seconds: 20));
      getReq.headers.set('X-Arke-Code', pairCode);
      final getRes = await getReq.close().timeout(const Duration(seconds: 90));
      if (getRes.statusCode == 403) throw const LanSyncException('wrong pairing code');
      if (getRes.statusCode != 200) throw LanSyncException('HTTP ${getRes.statusCode}');
      final pulled = <int>[];
      await for (final chunk in getRes.timeout(const Duration(seconds: 90))) {
        pulled.addAll(chunk);
      }
      await importArchive(pulled);

      final merged = await buildArchive();
      final postReq = await client.postUrl(uri).timeout(const Duration(seconds: 20));
      postReq.headers.set('X-Arke-Code', pairCode);
      postReq.headers.set('Content-Type', 'application/zip');
      postReq.contentLength = merged.length;
      postReq.add(merged);
      final postRes = await postReq.close().timeout(const Duration(seconds: 120));
      await postRes.drain<void>();
      if (postRes.statusCode == 403) throw const LanSyncException('wrong pairing code');
      if (postRes.statusCode != 200) throw LanSyncException('HTTP ${postRes.statusCode}');
      return {'ok': true, 'pulled': pulled.length, 'pushed': merged.length};
    } on SocketException catch (e) {
      throw LanSyncException('cannot reach device (${e.message})');
    } finally {
      client.close(force: true);
    }
  }
}
