import 'dart:async';
import 'dart:convert';
import 'dart:ffi';
import 'dart:io';

import 'package:ffi/ffi.dart';
import 'package:flutter/services.dart';

import 'eos_free_policy.dart';
import 'link.dart';

typedef _OpenNative =
    Int32 Function(
      Pointer<Utf8>,
      Pointer<Utf8>,
      Pointer<Utf8>,
      Pointer<Utf8>,
      Pointer<Utf8>,
      Pointer<Utf8>,
    );
typedef _OpenDart =
    int Function(
      Pointer<Utf8>,
      Pointer<Utf8>,
      Pointer<Utf8>,
      Pointer<Utf8>,
      Pointer<Utf8>,
      Pointer<Utf8>,
    );
typedef _HostNative =
    Void Function(Pointer<Utf8>, Pointer<Utf8>, Pointer<Utf8>, Int32, Int32);
typedef _HostDart =
    void Function(Pointer<Utf8>, Pointer<Utf8>, Pointer<Utf8>, int, int);
typedef _StringNative = Void Function(Pointer<Utf8>);
typedef _StringDart = void Function(Pointer<Utf8>);
typedef _SendNative = Int32 Function(Pointer<Utf8>, Pointer<Utf8>);
typedef _SendDart = int Function(Pointer<Utf8>, Pointer<Utf8>);
typedef _VoidNative = Void Function();
typedef _VoidDart = void Function();
typedef _EventNative = Pointer<Utf8> Function();
typedef _EventDart = Pointer<Utf8> Function();
typedef _ForegroundNative = Void Function(Int32);
typedef _ForegroundDart = void Function(int);

class _Sdk {
  _Sdk(DynamicLibrary lib)
    : open = lib.lookupFunction<_OpenNative, _OpenDart>('puz_eos_open'),
      host = lib.lookupFunction<_HostNative, _HostDart>('puz_eos_host'),
      search = lib.lookupFunction<_StringNative, _StringDart>('puz_eos_search'),
      join = lib.lookupFunction<_StringNative, _StringDart>('puz_eos_join'),
      send = lib.lookupFunction<_SendNative, _SendDart>('puz_eos_send'),
      kick = lib.lookupFunction<_StringNative, _StringDart>('puz_eos_kick'),
      tick = lib.lookupFunction<_VoidNative, _VoidDart>('puz_eos_tick'),
      event = lib.lookupFunction<_EventNative, _EventDart>('puz_eos_event'),
      leave = lib.lookupFunction<_VoidNative, _VoidDart>('puz_eos_leave'),
      close = lib.lookupFunction<_VoidNative, _VoidDart>('puz_eos_close'),
      foreground = lib.lookupFunction<_ForegroundNative, _ForegroundDart>(
        'puz_eos_foreground',
      );
  final _OpenDart open;
  final _HostDart host;
  final _StringDart search, join, kick;
  final _SendDart send;
  final _VoidDart tick, leave, close;
  final _EventDart event;
  final _ForegroundDart foreground;
}

/// EOS SDK supplies authentication, lobbies, NAT traversal and relay; match
/// authority stays on the host phone. Never fall back to a billable service.
class EosLink extends RoomLink {
  static const _product = String.fromEnvironment('EOS_PRODUCT_ID');
  static const _sandbox = String.fromEnvironment('EOS_SANDBOX_ID');
  static const _deployment = String.fromEnvironment('EOS_DEPLOYMENT_ID');
  static const _client = String.fromEnvironment('EOS_CLIENT_ID');
  static const _secret = String.fromEnvironment('EOS_CLIENT_SECRET');
  static const _confirmed = bool.fromEnvironment(
    'EOS_FREE_SERVICES_CONFIRMED',
    defaultValue: false,
  );
  static final configured = EosFreePolicy.allows(
    freeServicesConfirmed: _confirmed,
    credentials: [_product, _sandbox, _deployment, _client, _secret],
  );
  static final _policy = EosFreePolicy();
  static EosUsageLimited? get activeLimit => _policy.activeLimit;

  void _reserve(String operation) {
    if (!configured) throw StateError('EOS free services not approved');
    _policy.reserve(operation);
  }

  static const _setup = MethodChannel('puzmori/eos_setup');
  _Sdk? _sdk;
  Timer? _timer;
  final _pending = <String, Completer<Message>>{};
  final _fragments = <String, _Fragments>{};
  int _serial = 0;
  bool _closing = false;
  int maxPlayers = 4;
  Future<void> _initialize() async {
    if (!configured) throw StateError('EOS free services not approved');
    if (_sdk != null) return;
    _reserve('login');
    final cache = await _setup.invokeMethod<String>('prepare');
    if (cache == null) throw StateError('EOS platform initialization failed');
    final lib = Platform.isAndroid
        ? DynamicLibrary.open('libpuzmori_eos.so')
        : DynamicLibrary.open(
            '${File(Platform.resolvedExecutable).parent.path}/Frameworks/PuzmoriEOS.framework/PuzmoriEOS',
          );
    final sdk = _Sdk(lib);
    _sdk = sdk;
    _timer = Timer.periodic(const Duration(milliseconds: 32), (_) => _poll());
    try {
      await _call('login', () {
        final result = using(
          (arena) => sdk.open(
            _product.toNativeUtf8(allocator: arena),
            _sandbox.toNativeUtf8(allocator: arena),
            _deployment.toNativeUtf8(allocator: arena),
            _client.toNativeUtf8(allocator: arena),
            _secret.toNativeUtf8(allocator: arena),
            cache.toNativeUtf8(allocator: arena),
          ),
        );
        if (result != 0) {
          throw StateError('EOS platform initialization failed ($result)');
        }
      });
    } catch (_) {
      await close();
      rethrow;
    }
  }

  Future<Message> _call(String op, void Function() fn) async {
    if (_pending.containsKey(op)) throw StateError('EOS operation in progress');
    final completer = Completer<Message>();
    _pending[op] = completer;
    try {
      fn();
      return await completer.future.timeout(const Duration(seconds: 20));
    } finally {
      _pending.remove(op);
    }
  }

  void _poll() {
    final sdk = _sdk;
    if (sdk == null) return;
    try {
      sdk.tick();
      for (var n = 0; n < 256; n++) {
        final ptr = sdk.event();
        if (ptr == nullptr) break;
        final event = Map<String, dynamic>.from(
          jsonDecode(ptr.toDartString()) as Map,
        );
        if (event['type'] == 'packet') {
          if (!_closing) {
            _packet(event['peer'] as String, event['data'] as String);
          }
        } else {
          final reason = event['reason'].toString();
          // Also honor late errors and background SDK auth refresh failures.
          final limited =
              event['type'] == 'error' && _policy.observeFailure(reason);
          final pending = _pending[event['op']];
          if (pending != null && !pending.isCompleted) {
            if (event['type'] == 'ok') {
              pending.complete(event);
            } else {
              pending.completeError(
                limited
                    ? _policy.activeLimit!
                    : StateError('EOS ${event['op']}: $reason'),
              );
            }
          } else if (limited && !_closing) {
            events.add(const LinkFailure('mpOnlineLimited'));
          }
        }
      }
      final now = DateTime.now();
      _fragments.removeWhere((_, v) => now.difference(v.created).inSeconds > 8);
    } catch (_) {
      if (!_closing) events.add(const LinkFailure('connectionLost'));
    }
  }

  @override
  Future<void> host(
    String name,
    String code, {
    required bool public,
    required String game,
  }) async {
    _reserve('host');
    await _initialize();
    await _call(
      'host',
      () => using(
        (arena) => _sdk!.host(
          name.toNativeUtf8(allocator: arena),
          code.toNativeUtf8(allocator: arena),
          game.toNativeUtf8(allocator: arena),
          public ? 1 : 0,
          maxPlayers,
        ),
      ),
    );
  }

  @override
  Future<void> discover({String? code}) async {
    _reserve('search');
    await _initialize();
    final response = await _call(
      'search',
      () => using(
        (arena) => _sdk!.search((code ?? '').toNativeUtf8(allocator: arena)),
      ),
    );
    final list = (response['rooms'] as List)
        .whereType<Map>()
        .map(
          (m) => RoomOffer(
            id: m['id'] as String,
            name: cleanName(m['name'] as String),
            code: m['code'] as String,
            game: m['game'] as String,
            public: code == null,
          ),
        )
        .toList();
    discoveries.add(list);
  }

  @override
  Future<String> join(RoomOffer offer) async {
    _reserve('join');
    await _initialize();
    final response = await _call(
      'join',
      () =>
          using((arena) => _sdk!.join(offer.id.toNativeUtf8(allocator: arena))),
    );
    return response['peer'] as String;
  }

  @override
  Future<void> send(String peer, Message data) async {
    if (_sdk == null || _closing) throw StateError('Not connected');
    final bytes = utf8.encode(RoomLink.encode(data)), id = ++_serial;
    const chunkSize = 600;
    final count = (bytes.length + chunkSize - 1) ~/ chunkSize;
    for (var i = 0; i < count; i++) {
      final end = ((i + 1) * chunkSize).clamp(0, bytes.length);
      final part =
          '$id:$i:$count:${base64Encode(bytes.sublist(i * chunkSize, end))}';
      final result = using(
        (arena) => _sdk!.send(
          peer.toNativeUtf8(allocator: arena),
          part.toNativeUtf8(allocator: arena),
        ),
      );
      if (result != 0) throw StateError('EOS send failed');
    }
  }

  void _packet(String peer, String raw) {
    try {
      final parts = raw.split(':');
      if (parts.length != 4) return;
      final serial = int.parse(parts[0]),
          index = int.parse(parts[1]),
          count = int.parse(parts[2]);
      if (serial <= 0 ||
          index < 0 ||
          index >= count ||
          count < 1 ||
          count > 28 ||
          parts[3].length > 800) {
        return;
      }
      final key = '$peer:$serial';
      if (_fragments.length >= 100 && !_fragments.containsKey(key)) return;
      final group = _fragments.putIfAbsent(key, () => _Fragments(count));
      if (group.parts.length != count) return;
      group.parts[index] = base64Decode(parts[3]);
      if (group.parts.any((p) => p == null)) return;
      _fragments.remove(key);
      final bytes = group.parts.expand((v) => v!).toList();
      if (bytes.length > maxMessageBytes) return;
      events.add(LinkMessage(peer, RoomLink.decode(utf8.decode(bytes))));
    } catch (_) {}
  }

  @override
  Future<void> kick(String peer) async {
    if (_sdk == null) return;
    using((arena) => _sdk!.kick(peer.toNativeUtf8(allocator: arena)));
  }

  @override
  void foreground(bool active) => _sdk?.foreground(active ? 1 : 0);
  @override
  Future<void> close() async {
    final sdk = _sdk;
    if (sdk == null) return;
    _closing = true;
    // SDK leave/destroy is asynchronous; continue ticking until callback.
    try {
      await _call('leave', sdk.leave).timeout(const Duration(seconds: 3));
    } catch (_) {}
    _timer?.cancel();
    _timer = null;
    sdk.close();
    _sdk = null;
    _fragments.clear();
    for (final pending in _pending.values) {
      if (!pending.isCompleted) pending.completeError(StateError('EOS closed'));
    }
    _pending.clear();
    _closing = false;
  }
}

class _Fragments {
  _Fragments(int count) : parts = List.filled(count, null);
  final List<Uint8List?> parts;
  final DateTime created = DateTime.now();
}
