import 'dart:math' as math;
import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart';

enum GameCue {
  select,
  move,
  match,
  win,
  loss,
  hint,
  swipe,
  drop,
  bounce,
  ready,
}

/// Short original synthesized chimes. No external media or audio dependency.
class GameFeedback {
  static const channel = MethodChannel('puzmori/feedback');
  static const sampleRate = 22050;
  static final _waves = <GameCue, Uint8List>{};
  static final _musicBytes = <String, Future<ByteData>>{};
  static int _musicRequest = 0;

  static Uint8List wave(GameCue cue) => _waves.putIfAbsent(cue, () {
    final notes = switch (cue) {
      GameCue.select => [(659.25, .075)],
      GameCue.move => [(523.25, .075), (783.99, .09)],
      GameCue.match => [(659.25, .08), (880.0, .08), (1046.5, .15)],
      GameCue.win => [
        (523.25, .12),
        (659.25, .12),
        (783.99, .12),
        (1046.5, .32),
      ],
      GameCue.loss => [(440.0, .13), (329.63, .24)],
      GameCue.hint => [(783.99, .09), (1046.5, .18)],
      GameCue.swipe => [(740.0, .055), (554.37, .10)],
      GameCue.drop => [(392.0, .055), (261.63, .13)],
      GameCue.bounce => [(587.33, .045), (880.0, .085)],
      GameCue.ready => [(523.25, .08), (659.25, .09), (783.99, .14)],
    };
    final length = notes.fold<int>(
      0,
      (n, a) => n + (a.$2 * sampleRate).round(),
    );
    final data = ByteData(44 + length * 2);
    void ascii(int start, String value) {
      for (var i = 0; i < value.length; i++) {
        data.setUint8(start + i, value.codeUnitAt(i));
      }
    }

    ascii(0, 'RIFF');
    data.setUint32(4, data.lengthInBytes - 8, Endian.little);
    ascii(8, 'WAVEfmt ');
    data.setUint32(16, 16, Endian.little);
    data.setUint16(20, 1, Endian.little);
    data.setUint16(22, 1, Endian.little);
    data.setUint32(24, sampleRate, Endian.little);
    data.setUint32(28, sampleRate * 2, Endian.little);
    data.setUint16(32, 2, Endian.little);
    data.setUint16(34, 16, Endian.little);
    ascii(36, 'data');
    data.setUint32(40, length * 2, Endian.little);
    var offset = 44;
    for (final (frequency, duration) in notes) {
      final count = (duration * sampleRate).round();
      for (var i = 0; i < count; i++) {
        final time = i / sampleRate;
        final envelope =
            math.min(1.0, time / .006) *
            math.min(1.0, (duration - time) / .018) *
            math.exp(-1.65 * time / duration);
        final phase = 2 * math.pi * frequency * time;
        final value =
            (math.sin(phase) +
                .22 * math.sin(phase * 2.0) +
                .08 * math.sin(phase * 3.0)) *
            envelope *
            18500;
        data.setInt16(offset, value.round(), Endian.little);
        offset += 2;
      }
    }
    return data.buffer.asUint8List();
  });

  static Future<void> play(
    GameCue cue, {
    required bool sound,
    required bool haptic,
    bool playInSilent = true,
  }) async {
    if (!sound && !haptic) return;
    try {
      await channel.invokeMethod<void>('play', {
        'cue': cue.name,
        'sound': sound ? wave(cue) : null,
        'haptic': haptic,
        'playInSilent': playInSilent,
      });
    } on MissingPluginException {
      // Web, desktop and widget tests have no native bridge.
      await _fallback(cue, sound, haptic);
    } on PlatformException catch (e) {
      debugPrint('Puzmori effect: ${e.code}');
      await _fallback(cue, sound, false);
    }
  }

  static Future<void> _fallback(GameCue cue, bool sound, bool haptic) async {
    if (haptic) {
      final vibration = switch (cue) {
        GameCue.select => HapticFeedback.selectionClick(),
        GameCue.move ||
        GameCue.hint ||
        GameCue.swipe ||
        GameCue.drop ||
        GameCue.bounce ||
        GameCue.ready => HapticFeedback.lightImpact(),
        GameCue.match => HapticFeedback.mediumImpact(),
        GameCue.win || GameCue.loss => HapticFeedback.heavyImpact(),
      };
      await vibration;
    }
    if (sound) await SystemSound.play(SystemSoundType.click);
  }

  /// Bundled original audio; no network, plugin or remote media required.
  /// A generation token prevents a late asset load from starting music after
  /// a pause, close, advertisement or newer request.
  static Future<void> startMusic({
    required bool arcade,
    bool playInSilent = true,
  }) async {
    final request = ++_musicRequest;
    final path = 'assets/audio/${arcade ? 'playful' : 'garden'}.m4a';
    try {
      final data = await _musicBytes.putIfAbsent(
        path,
        () => rootBundle.load(path),
      );
      if (request != _musicRequest) return;
      await channel.invokeMethod<void>('startMusic', {
        'track': path,
        'bytes': data.buffer.asUint8List(
          data.offsetInBytes,
          data.lengthInBytes,
        ),
        'playInSilent': playInSilent,
      });
    } on MissingPluginException {
      // Widget tests/non-mobile platforms have no music bridge.
    } catch (e) {
      _musicBytes.remove(path);
      debugPrint('Puzmori music: $e');
    }
  }

  static Future<void> stopMusic() async {
    _musicRequest++;
    await _command('stopMusic');
  }

  static Future<void> stopEffects() => _command('stopEffects');

  static Future<void> stop() async {
    _musicRequest++;
    await _command('stop');
  }

  static Future<void> _command(String method) async {
    try {
      await channel.invokeMethod<void>(method);
    } on MissingPluginException {
      // No native audio to stop.
    } on PlatformException {
      // Audio is optional, even if the platform service is interrupted.
    }
  }
}
