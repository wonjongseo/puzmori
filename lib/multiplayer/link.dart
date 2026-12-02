import 'dart:async';
import 'dart:convert';
import 'dart:math';

/// Only these small, versioned messages cross a transport boundary.
const protocolVersion = 1;
const maxMessageBytes = 16384;
typedef Message = Map<String, dynamic>;

String roomCode() {
  final random = Random.secure();
  return List.generate(
    6,
    (_) => '23456789ABCDEFGHJKLMNPQRSTUVWXYZ'[random.nextInt(32)],
  ).join();
}

String cleanName(String name) {
  final cleaned = name.trim().replaceAll(RegExp(r'[\x00-\x1f\x7f]'), '');
  return String.fromCharCodes(cleaned.runes.take(24));
}

class RoomOffer {
  const RoomOffer({
    required this.id,
    required this.name,
    required this.code,
    this.game = '',
    this.public = false,
  });
  final String id, name, code, game;
  final bool public;
}

sealed class LinkEvent {
  const LinkEvent();
}

class LinkMessage extends LinkEvent {
  const LinkMessage(this.peer, this.data);
  final String peer;
  final Message data;
}

class LinkLost extends LinkEvent {
  const LinkLost(this.peer);
  final String peer;
}

class LinkFailure extends LinkEvent {
  const LinkFailure(this.reason);
  final String reason;
}

abstract class RoomLink {
  final events = StreamController<LinkEvent>.broadcast();
  final discoveries = StreamController<List<RoomOffer>>.broadcast();
  String? get localAddress => null;
  Future<void> host(
    String name,
    String code, {
    required bool public,
    required String game,
  });
  Future<void> discover({String? code});
  Future<String> join(RoomOffer offer);
  Future<void> send(String peer, Message data);
  Future<void> kick(String peer);
  Future<void> close();
  void foreground(bool active) {}
  Future<void> dispose() async {
    await close();
    await events.close();
    await discoveries.close();
  }

  static Message decode(String raw) {
    if (utf8.encode(raw).length > maxMessageBytes) {
      throw const FormatException('Packet too large');
    }
    final decoded = jsonDecode(raw);
    if (decoded is! Map<String, dynamic> ||
        decoded['v'] != protocolVersion ||
        decoded['type'] is! String) {
      throw const FormatException('Unsupported multiplayer packet');
    }
    return decoded;
  }

  static String encode(Message data) {
    final raw = jsonEncode({...data, 'v': protocolVersion});
    if (utf8.encode(raw).length > maxMessageBytes) {
      throw const FormatException('Packet too large');
    }
    return raw;
  }
}
