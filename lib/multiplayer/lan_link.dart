import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/services.dart';

import 'link.dart';

/// Real TCP transport. Bonjour/NSD is discovery only; packets use the same
/// framed connection on every supported platform. No Internet is required.
class LanLink extends RoomLink {
  static const _channel = MethodChannel('puzmori/lan');
  ServerSocket? _server;
  StreamSubscription<Socket>? _serverSub;
  final _sockets = <String, Socket>{};
  final _offers = <String, RoomOffer>{};
  int _serial = 0;
  bool _closed = false;
  String? _address;
  @override
  String? get localAddress => _address;
  int? get boundPort => _server?.port;

  Future<void> _authorize() async {
    if (Platform.isAndroid) await _channel.invokeMethod<void>('authorize');
    if (_closed) throw StateError('Connection closed');
  }

  @override
  Future<void> host(
    String name,
    String code, {
    required bool public,
    required String game,
  }) async {
    _closed = false;
    await _authorize();
    _server = await ServerSocket.bind(InternetAddress.anyIPv4, 0);
    // Address enumeration can fail even when a socket binds. Keep Bonjour
    // publishing usable and prefer a Wi-Fi interface for manual joining.
    try {
      final interfaces = await NetworkInterface.list(
        type: InternetAddressType.IPv4,
      );
      interfaces.sort((a, b) {
        bool wifi(String name) =>
            name == 'en0' || name.startsWith('wlan') || name.startsWith('wifi');
        return (wifi(b.name) ? 1 : 0).compareTo(wifi(a.name) ? 1 : 0);
      });
      final addresses = interfaces
          .expand((i) => i.addresses)
          .where((a) => !a.isLoopback)
          .toList();
      if (addresses.isNotEmpty) {
        _address = '${addresses.first.address}:${_server!.port}';
      }
    } on SocketException {
      _address = null;
    }
    _serverSub = _server!.listen(
      (socket) {
        if (_sockets.length >= 8) {
          socket.destroy();
          return;
        }
        _attach('lan-${++_serial}', socket);
      },
      onError: (Object e) {
        if (!_closed) events.add(const LinkFailure('mpError'));
      },
    );
    await _channel
        .invokeMethod<void>('advertise', {
          'name': 'Puzmori-$code',
          'port': _server!.port,
        })
        .catchError((Object _) {});
  }

  @override
  Future<void> discover({String? code}) async {
    _closed = false;
    await _authorize();
    _offers.clear();
    _channel.setMethodCallHandler((call) async {
      if (_closed) return;
      final args = Map<String, dynamic>.from(call.arguments as Map);
      if (call.method == 'error') {
        events.add(const LinkFailure('mpError'));
        return;
      }
      final id = args['id'] as String;
      if (call.method == 'found') {
        final name = args['name'] as String;
        if (!name.startsWith('Puzmori-') || name.length < 14) return;
        final pin = name.substring(8, 14);
        if (code != null && pin != code) return;
        _offers[id] = RoomOffer(id: id, name: name, code: pin);
      } else if (call.method == 'lost') {
        _offers.remove(id);
      }
      discoveries.add(_offers.values.toList());
    });
    await _channel.invokeMethod<void>('discover');
  }

  @override
  Future<String> join(RoomOffer offer) async {
    _closed = false;
    final parts = offer.id.split(':');
    if (parts.length != 2 ||
        InternetAddress.tryParse(parts.first)?.type !=
            InternetAddressType.IPv4) {
      throw const FormatException('Enter an IPv4 address and port');
    }
    final port = int.tryParse(parts.last);
    if (port == null || port < 1 || port > 65535) {
      throw const FormatException('Invalid port');
    }
    await _authorize();
    final socket = await Socket.connect(
      parts.first,
      port,
      timeout: const Duration(seconds: 8),
    );
    _attach('host', socket);
    return 'host';
  }

  void _attach(String id, Socket socket) {
    _sockets[id] = socket;
    unawaited(socket.done.then<void>((_) {}, onError: (Object _) {}));
    socket.setOption(SocketOption.tcpNoDelay, true);
    final buffer = BytesBuilder(copy: false);
    void lost() {
      if (_sockets.remove(id) != null) {
        socket.destroy();
        if (!_closed) events.add(LinkLost(id));
      }
    }

    socket.listen(
      (chunk) {
        try {
          for (final byte in chunk) {
            if (byte == 10) {
              final raw = utf8.decode(buffer.takeBytes());
              events.add(LinkMessage(id, RoomLink.decode(raw)));
            } else {
              buffer.addByte(byte);
              if (buffer.length > maxMessageBytes) {
                throw const FormatException('Packet too large');
              }
            }
          }
        } catch (_) {
          lost();
        }
      },
      onDone: lost,
      onError: (Object _) => lost(),
      cancelOnError: true,
    );
  }

  @override
  Future<void> send(String peer, Message data) async {
    final socket = _sockets[peer];
    if (socket == null) throw StateError('Disconnected');
    socket.write('${RoomLink.encode(data)}\n');
  }

  @override
  Future<void> kick(String peer) async {
    final socket = _sockets.remove(peer);
    if (socket != null) {
      socket.destroy();
      if (!_closed) events.add(LinkLost(peer));
    }
  }

  @override
  Future<void> close() async {
    _closed = true;
    _channel.setMethodCallHandler(null);
    await _channel.invokeMethod<void>('stop').catchError((Object _) {});
    await _serverSub?.cancel();
    await _server?.close();
    final sockets = _sockets.values.toList();
    _sockets.clear();
    for (final socket in sockets) {
      socket.destroy();
    }
    _server = null;
  }
}
