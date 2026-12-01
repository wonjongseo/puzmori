"""Original Puzmori background-music loops. Reproducible with numpy + ffmpeg."""
from pathlib import Path
import subprocess
import tempfile
import wave
import numpy as np

RATE = 44100
ROOT = Path(__file__).resolve().parents[1] / "assets" / "audio"
ROOT.mkdir(parents=True, exist_ok=True)

def compose(name, bpm, chords, melody, lively=False):
    beat = 60 / bpm
    duration = len(chords) * 4 * beat
    count = round(duration * RATE)
    music = np.zeros(count, dtype=np.float64)

    def note(start, length, midi, gain, timbre):
        n = round(length * beat * RATE)
        t = np.arange(n) / RATE
        f = 440 * 2 ** ((midi - 69) / 12)
        if timbre == "bass":
            wavelet = np.sin(2 * np.pi * f * t) + .16 * np.sin(4 * np.pi * f * t)
            decay = np.exp(-1.7 * t)
        elif timbre == "pad":
            wavelet = (.6 * np.sin(2 * np.pi * f * t) + .2 * np.sin(2 * np.pi * f * 2.001 * t))
            decay = np.ones_like(t)
        else:
            wavelet = (np.sin(2 * np.pi * f * t) +
                       .22 * np.sin(2 * np.pi * f * 2.003 * t) * np.exp(-3*t) +
                       .08 * np.sin(2 * np.pi * f * 3.001 * t) * np.exp(-5*t))
            decay = np.exp(-3.2*t)
        attack = (.045 if timbre == "pad" else .008)
        release = (.18 if timbre == "pad" else .09)
        envelope = np.minimum(1, t / attack) * np.minimum(1, (n / RATE - t) / release)
        samples = wavelet * envelope * decay * gain
        indexes = (round(start * beat * RATE) + np.arange(n)) % count
        np.add.at(music, indexes, samples)

    for bar, chord in enumerate(chords):
        root, third, fifth = chord
        pos = bar * 4
        for pitch in chord:
            note(pos, 3.85, pitch, .033, "pad")
        note(pos, 1.8, root - 12, .105, "bass")
        note(pos + 2, 1.8, fifth - 12, .075, "bass")
        pattern = [root, fifth, third + 12, fifth, root + 12, third, fifth + 12, third]
        for i, pitch in enumerate(pattern):
            note(pos + i * .5, .75, pitch, .072 if lively else .045, "pluck")
        for i, pitch in enumerate(melody[bar]):
            if pitch is not None:
                note(pos + i * .5, .86, pitch, .14 if lively else .125, "pluck")
    # Soft limited mix with a loop-friendly edge and comfortable music volume.
    music = np.tanh(music * 1.5)
    music *= .68 / max(.001, np.max(np.abs(music)))
    fade = round(RATE * .008)
    music[:fade] *= np.linspace(0, 1, fade)
    music[-fade:] *= np.linspace(1, 0, fade)
    with tempfile.TemporaryDirectory() as temp:
        source = Path(temp) / "loop.wav"
        with wave.open(str(source), "wb") as output:
            output.setnchannels(1); output.setsampwidth(2); output.setframerate(RATE)
            output.writeframes(np.int16(music * 32767).tobytes())
        subprocess.run(["ffmpeg", "-hide_banner", "-loglevel", "error", "-y",
                        "-i", str(source), "-c:a", "aac", "-b:a", "48k",
                        "-movflags", "+faststart", str(ROOT / name)], check=True)

compose("garden.m4a", 112,
        [(60,64,67),(57,60,64),(53,57,60),(55,59,62),
         (60,64,67),(64,67,71),(53,57,60),(55,59,62)],
        [[76,None,79,None,74,None,72,None],[69,None,72,76,None,74,72,None],
         [77,None,76,None,72,None,69,None],[71,74,None,79,None,74,71,None],
         [72,None,76,79,None,81,79,None],[76,None,74,None,71,74,None,76],
         [77,None,72,None,69,72,None,77],[74,71,None,67,69,None,71,None]])
compose("playful.m4a", 138,
        [(62,66,69),(59,62,66),(55,59,62),(57,61,64),
         (62,66,69),(54,57,61),(55,59,62),(57,61,64)],
        [[78,81,None,78,76,74,None,76],[74,None,78,83,None,81,78,None],
         [79,74,71,None,74,79,None,81],[76,73,69,None,73,76,81,None],
         [81,None,78,76,74,76,None,78],[73,76,None,81,78,76,73,None],
         [74,None,79,83,None,81,79,74],[76,73,None,69,73,76,73,None]], True)
