import 'dart:math' as math;
import 'dart:typed_data';
import 'package:flutter/services.dart';

enum GameCue { select, move, match, win, loss, hint }

/// Short original synthesized chimes. No external media or audio dependency.
class GameFeedback {
  static const channel = MethodChannel('puzmori/feedback');
  static const sampleRate = 22050;
  static final _waves = <GameCue, Uint8List>{};

  static Uint8List wave(GameCue cue) => _waves.putIfAbsent(cue, () {
    final notes = switch (cue) {
      GameCue.select => [(659.25, .075)],
      GameCue.move => [(523.25, .075), (783.99, .09)],
      GameCue.match => [(659.25, .08), (880.0, .08), (1046.5, .15)],
      GameCue.win => [(523.25, .12), (659.25, .12), (783.99, .12), (1046.5, .32)],
      GameCue.loss => [(440.0, .13), (329.63, .24)],
      GameCue.hint => [(783.99, .09), (1046.5, .18)],
    };
    final length = notes.fold<int>(0, (n, a) => n + (a.$2 * sampleRate).round());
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
        final envelope = math.min(1.0, time / .006) *
            math.min(1.0, (duration - time) / .018) *
            math.exp(-3 * time / duration);
        final phase = 2 * math.pi * frequency * time;
        final value = (math.sin(phase) + .22 * math.sin(phase * 2.0) +
            .08 * math.sin(phase * 3.0)) * envelope * 10500;
        data.setInt16(offset, value.round(), Endian.little);
        offset += 2;
      }
    }
    return data.buffer.asUint8List();
  });

  static Future<void> play(GameCue cue, {required bool sound, required bool haptic}) async {
    if (!sound && !haptic) return;
    try {
      await channel.invokeMethod<void>('play', {
        'cue': cue.name, 'sound': sound ? wave(cue) : null, 'haptic': haptic,
      });
    } on MissingPluginException {
      // Web, desktop and widget tests have no native bridge.
      await _fallback(cue, sound, haptic);
    } on PlatformException {
      await _fallback(cue, sound, haptic);
    }
  }

  static Future<void> _fallback(GameCue cue, bool sound, bool haptic) async {
    if (haptic) {
      final vibration = switch (cue) {
        GameCue.select => HapticFeedback.selectionClick(),
        GameCue.move || GameCue.hint => HapticFeedback.lightImpact(),
        GameCue.match => HapticFeedback.mediumImpact(),
        GameCue.win || GameCue.loss => HapticFeedback.heavyImpact(),
      };
      await vibration;
    }
    if (sound) await SystemSound.play(SystemSoundType.click);
  }

  static Future<void> stop() async {
    try {
      await channel.invokeMethod<void>('stop');
    } on MissingPluginException {
      // No native audio to stop.
    } on PlatformException {
      // Audio is optional, even if the platform service is interrupted.
    }
  }
}
