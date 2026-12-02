import 'dart:async';
import 'package:flutter/services.dart';
import 'link.dart';

/// Native Android and iOS both use Google's Nearby Connections protocol,
/// NOT Apple's incompatible MultipeerConnectivity protocol.
class NearbyLink extends RoomLink {
  NearbyLink({required this.confirm});
  final Future<bool> Function(String code) confirm;
  static const _channel = MethodChannel('puzmori/nearby');
  final _offers = <String, RoomOffer>{};
  final _pending = <String, Completer<String>>{};
  bool _closed = false;
  String? _filter;
  void _listen() {
    _closed = false;
    _channel.setMethodCallHandler((call) async {
      if (_closed) return;
      final m = Map<String, dynamic>.from(call.arguments as Map);
      final id = m['id'] as String? ?? '';
      switch (call.method) {
        case 'found':
          final parts = (m['name'] as String).split('|');
          if (parts.length < 2 ||
              parts.first.length != 6 ||
              (_filter != null && _filter != parts.first)) {
            return;
          }
          _offers[id] = RoomOffer(
            id: id,
            name: parts.skip(1).join('|'),
            code: parts.first,
          );
          discoveries.add(_offers.values.toList());
        case 'lost':
          _offers.remove(id);
          discoveries.add(_offers.values.toList());
        case 'verify':
          final accepted = await confirm(m['code'] as String);
          if (!_closed) {
            await _channel.invokeMethod<void>('confirm', {
              'id': id,
              'accept': accepted,
            });
          }
        case 'connected':
          final pending = _pending.remove(id);
          if (pending != null && !pending.isCompleted) pending.complete(id);
        case 'disconnected':
          final pending = _pending.remove(id);
          if (pending != null && !pending.isCompleted) {
            pending.completeError(StateError('Connection rejected or lost'));
          }
          events.add(LinkLost(id));
        case 'message':
          try {
            events.add(LinkMessage(id, RoomLink.decode(m['data'] as String)));
          } catch (_) {}
        case 'error':
          events.add(
            LinkFailure(m['reason'] as String? ?? 'Nearby connection failed'),
          );
      }
    });
  }

  @override
  Future<void> host(
    String name,
    String code, {
    required bool public,
    required String game,
  }) async {
    _listen();
    await _channel.invokeMethod<void>('host', {
      'name': '$code|${cleanName(name)}',
    });
  }

  @override
  Future<void> discover({String? code}) async {
    _filter = code;
    _offers.clear();
    _listen();
    await _channel.invokeMethod<void>('discover');
  }

  @override
  Future<String> join(RoomOffer offer) async {
    final pending = Completer<String>();
    _pending[offer.id] = pending;
    final result = pending.future.timeout(const Duration(seconds: 30));
    try {
      await _channel.invokeMethod<void>('join', {'id': offer.id});
      return await result;
    } catch (_) {
      if (!pending.isCompleted) {
        pending.completeError(StateError('Connection not established'));
      }
      // Drain the timeout future when native request itself failed.
      await result.catchError((Object _) => '');
      rethrow;
    } finally {
      _pending.remove(offer.id);
    }
  }

  @override
  Future<void> send(String peer, Message data) => _channel.invokeMethod<void>(
    'send',
    {'id': peer, 'data': RoomLink.encode(data)},
  );
  @override
  Future<void> kick(String peer) =>
      _channel.invokeMethod<void>('disconnect', {'id': peer});
  @override
  Future<void> close() async {
    _closed = true;
    _channel.setMethodCallHandler(null);
    for (final pending in _pending.values) {
      if (!pending.isCompleted) {
        pending.completeError(StateError('Nearby closed'));
      }
    }
    _pending.clear();
    await _channel.invokeMethod<void>('stop').catchError((Object _) {});
  }
}
