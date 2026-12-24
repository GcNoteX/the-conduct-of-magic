"""Writes the placeholder music loops in audio/placeholder_music/ (Claude-made stand-ins until real
music arrives).

Run from the project root:  python3 tools/placeholder_audio/make_placeholder_music.py
Needs numpy (pip install numpy) and ffmpeg with libvorbis on the PATH.

Each loop is synthesised from scratch with a fixed random seed, so a re-run gives the same files.
Notes that ring past the end of a loop are wrapped round to its start, so the loop is seamless.
Both are music box pieces, which Gavin picked: slow, chill and homey, with no drums.
- counter_theme.ogg: the counter tune on a music box, with a gently rocking accompaniment and a
  soft warm pad underneath, in D major at 72 bpm, 16 bars.
- table_theme.ogg: a slower, sparser music box lullaby over a quiet pad, for the inscribing table,
  in D major at 60 bpm, 16 bars.
"""

import os
import subprocess
import tempfile
import wave

import numpy as np

OUT = os.path.join(os.path.dirname(__file__), "..", "..", "audio", "placeholder_music")
RATE = 44100
TARGET_RMS = 0.06  # final loudness: quiet, so the music sits well under the SFX
PEAK = 0.5  # hard ceiling for the loudest moments


def midi_hz(note):
    return 440.0 * 2.0 ** ((note - 69) / 12.0)


def envelope(n, attack, release):
    """Linear attack, then a release over the last `release` seconds."""
    env = np.ones(n)
    a = min(int(attack * RATE), n)
    r = min(int(release * RATE), n - a)
    if a > 0:
        env[:a] = np.linspace(0.0, 1.0, a)
    if r > 0:
        env[n - r :] *= np.linspace(1.0, 0.0, r)
    return env


def pad(freq, seconds):
    """Three slightly detuned soft tones with slow swells."""
    n = int(seconds * RATE)
    t = np.arange(n) / RATE
    sig = np.zeros(n)
    for detune in (-0.12, 0.0, 0.12):
        f = freq * 2.0 ** (detune / 12.0)
        sig += np.sin(2 * np.pi * f * t) + 0.15 * np.sin(4 * np.pi * f * t)
    tremolo = 1.0 + 0.08 * np.sin(2 * np.pi * 0.25 * t)
    return sig / 3.0 * tremolo * envelope(n, 1.6, 1.8)


class Track:
    """A mono mix bus the length of one loop, plus a tail that is wrapped to the start."""

    def __init__(self, bpm, bars, beats_per_bar=4, tail_seconds=4.0):
        self.beat = 60.0 / bpm
        self.length = int(round(bars * beats_per_bar * self.beat * RATE))
        self.buf = np.zeros(self.length + int(tail_seconds * RATE))

    def add(self, sig, at_beat, gain):
        start = int(round(at_beat * self.beat * RATE))
        end = min(start + len(sig), len(self.buf))
        self.buf[start:end] += sig[: end - start] * gain

    def render(self):
        """The loop with its tail wrapped to the start, before any mastering."""
        loop = self.buf[: self.length].copy()
        tail = self.buf[self.length :]
        loop[: len(tail)] += tail
        return loop


def finish(loop):
    """Sets the loop to TARGET_RMS, softly limiting any peaks above PEAK."""
    loop = loop - loop.mean()
    loop *= TARGET_RMS / np.sqrt(np.mean(loop**2))
    return np.tanh(loop / PEAK) * PEAK


# --- Tune: D major, shared by both loops ----------------------------------------------------------

D, E, Fs, G, A, B, Cs = 62, 64, 66, 67, 69, 71, 73
REST = None

COUNTER_CHORDS = [
    # (root, third, fifth) as MIDI notes around octave 3, one chord per bar
    (50, 54, 57),  # D
    (45, 49, 52),  # A
    (47, 50, 54),  # Bm
    (43, 47, 50),  # G
    (50, 54, 57),  # D
    (43, 47, 50),  # G
    (45, 49, 52),  # A
    (50, 54, 57),  # D
    (47, 50, 54),  # Bm
    (42, 45, 49),  # F#m
    (43, 47, 50),  # G
    (50, 54, 57),  # D
    (40, 43, 47),  # Em
    (45, 49, 52),  # A
    (43, 47, 50),  # G
    (50, 54, 57),  # D
]

# One list of (note, beats) per bar
COUNTER_MELODY = [
    [(Fs + 12, 1), (E + 12, 0.5), (D + 12, 0.5), (A, 1), (D + 12, 1)],
    [(Cs, 1.5), (B, 0.5), (A, 2)],
    [(B, 1), (D + 12, 1), (Fs + 12, 1), (E + 12, 1)],
    [(D + 12, 1), (B, 1), (G, 2)],
    [(A, 1), (D + 12, 0.5), (E + 12, 0.5), (Fs + 12, 1), (A + 12, 1)],
    [(G + 12, 1), (Fs + 12, 0.5), (E + 12, 0.5), (D + 12, 1), (B, 1)],
    [(Cs, 1), (E + 12, 1), (A, 1), (Cs, 1)],
    [(D + 12, 3), (REST, 1)],
    [(D + 12, 1.5), (Cs, 0.5), (B, 2)],
    [(Cs, 1), (A, 1), (Fs, 2)],
    [(B, 1), (D + 12, 1), (G + 12, 1.5), (Fs + 12, 0.5)],
    [(Fs + 12, 2), (A, 2)],
    [(G, 1), (B, 1), (E + 12, 1), (G + 12, 1)],
    [(Fs + 12, 1), (E + 12, 1), (Cs, 2)],
    [(B, 1), (D + 12, 1), (Cs, 1), (E + 12, 1)],
    [(D + 12, 2), (REST, 2)],
]


# --- Music box ----------------------------------------------------------------------------------


def tine(freq, seconds=2.5):
    """A music box tine: a sine with quickly fading inharmonic overtones and a tiny pluck click."""
    t = np.arange(int(seconds * RATE)) / RATE
    sig = (
        np.sin(2 * np.pi * freq * t)
        + 0.3 * np.sin(2 * np.pi * freq * 3.01 * t) * np.exp(-t * 5)
        + 0.1 * np.sin(2 * np.pi * freq * 5.4 * t) * np.exp(-t * 10)
    )
    click = np.random.default_rng(int(freq)).normal(0.0, 1.0, len(t)) * np.exp(-t * 500) * 0.12
    return (sig * np.exp(-t * 1.4) + click) * envelope(len(t), 0.0005, 0.1)


def lowpass(sig, cutoff):
    spec = np.fft.rfft(sig)
    f = np.fft.rfftfreq(len(sig), 1.0 / RATE)
    spec /= np.sqrt(1.0 + (f / cutoff) ** 4)
    return np.fft.irfft(spec, len(sig))


def reverb(loop, seconds, wet, seed=5):
    """A decaying-noise reverb applied by circular convolution, so the tail wraps and the loop stays
    seamless."""
    n = len(loop)
    t = np.arange(int(seconds * RATE)) / RATE
    ir = np.random.default_rng(seed).normal(0.0, 1.0, len(t)) * np.exp(-t * 6.9 / seconds)
    ir = lowpass(ir, 4500)
    ir /= np.sqrt(np.sum(ir**2))
    padded = np.zeros(n)
    padded[: min(len(ir), n)] = ir[:n]
    return loop + wet * np.fft.irfft(np.fft.rfft(loop) * np.fft.rfft(padded), n)


def music_box_loop(track, chords, melody, rocking, pad_gain):
    """Lays the melody an octave up on tines over a rocking broken chord and a soft pad."""
    for bar, (root, third, fifth) in enumerate(chords):
        start = bar * 4
        for i, note in enumerate(rocking(root, third, fifth)):
            track.add(tine(midi_hz(note)), start + i, 0.09 if i else 0.11)
        for note in (root, third + 12):
            track.add(pad(midi_hz(note), 4 * track.beat + 1.0), start - 0.25 if bar else start, pad_gain)
    for bar, notes in enumerate(melody):
        at = bar * 4.0
        for note, beats in notes:
            if note is not None:
                track.add(tine(midi_hz(note + 12), 3.0), at, 0.16)
            at += beats
    return finish(reverb(lowpass(track.render(), 6000), 2.8, 0.4))


def make_counter():
    track = Track(bpm=72, bars=len(COUNTER_CHORDS), tail_seconds=5.0)
    return music_box_loop(
        track,
        COUNTER_CHORDS,
        COUNTER_MELODY,
        lambda r, t, f: [r + 12, f + 12, t + 24, f + 12],
        0.05,
    )


def make_table():
    # A slower lullaby: the counter's chords with a sparser tune that keeps only each bar's
    # first note and its longest note, so it breathes more
    melody = []
    for notes in COUNTER_MELODY:
        sounding = [(n, b) for n, b in notes if n is not None]
        first = sounding[0]
        longest = max(sounding[1:], key=lambda nb: nb[1]) if len(sounding) > 1 else None
        bar = [(first[0], 2)]
        bar.append((longest[0] - 12 if longest else None, 2))
        melody.append(bar)
    track = Track(bpm=60, bars=len(COUNTER_CHORDS), tail_seconds=6.0)
    return music_box_loop(
        track, COUNTER_CHORDS, melody, lambda r, t, f: [r + 12, t + 12, f + 12, t + 12], 0.07
    )


def write_ogg(name, samples):
    path = os.path.normpath(os.path.join(OUT, name))
    pcm = (np.clip(samples, -1.0, 1.0) * 32767).astype("<i2")
    with tempfile.TemporaryDirectory() as tmp:
        wav_path = os.path.join(tmp, "loop.wav")
        with wave.open(wav_path, "wb") as w:
            w.setnchannels(1)
            w.setsampwidth(2)
            w.setframerate(RATE)
            w.writeframes(pcm.tobytes())
        subprocess.run(
            ["ffmpeg", "-y", "-loglevel", "error", "-i", wav_path, "-c:a", "libvorbis", "-q:a", "4", path],
            check=True,
        )
    print("wrote %s (%.1f s)" % (path, len(samples) / RATE))


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    write_ogg("counter_theme.ogg", make_counter())
    write_ogg("table_theme.ogg", make_table())
