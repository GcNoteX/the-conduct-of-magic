"""Makes every sound effect in audio/effects/ and every sound of a place in audio/ambience/.

Run from the project root:
    python3 tools/sounds/make_sounds.py               makes them all
    python3 tools/sounds/make_sounds.py quest_done    makes only the ones named
Needs numpy and scipy, ffmpeg with libvorbis on the PATH, and py7zr for two of the downloads.

The notes are made here from nothing, as a music box. Footsteps, paper, coins, water and birds
start from CC0 recordings, which are downloaded into a cache outside the project the first time
(see SOURCES and audio/CREDITS.md). A fixed random seed means a re-run gives the same files.

Everything goes through finish(), which keeps to the style: soft starts, little above 6 kHz, quiet
ends, and the same loudness for every file. How loud each one is in the game is set afterwards in
its .tres, by ear, on the sound board (tools/sound_board). check_sounds.py measures the result.
"""

import os
import subprocess
import sys
import zipfile

import numpy as np

import audio_kit as kit
from audio_kit import RATE, add, faded, felt_tap, in_a_room, low_pass, music_box, silence

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..")
EFFECTS = os.path.join(ROOT, "audio", "effects")
AMBIENCE = os.path.join(ROOT, "audio", "ambience")
CACHE = os.environ.get("SOUND_CACHE", os.path.expanduser("~/.cache/conduct-of-magic-sounds"))

## Where a file's loudest 0.4 s and its highest point end up
LOUDNESS = -26.0
PEAK = -6.0
## Overall loudness of the long ones
AMBIENCE_LOUDNESS = -30.0

OGA = "https://opengameart.org/sites/default/files/"
## Every recording used, all CC0. audio/CREDITS.md says who made them.
SOURCES = {
    "kenney": "RPGsounds_Kenney.zip",
    "fantozzi": "Fantozzi-footsteps.7z",
    "rustle": "qubodup-rustle.7z",
    "rpg80": "80-CC0-RPG-SFX_0.zip",
    "flips": "book_flips_-_starninjas.zip",
    "steps": "%5Bkdd%5DDifferentSteps_0.zip",
    "splash": "splash2_0.wav",
    "birds": "birds-isaiah658_0.ogg",
    "nature": "australwaves_cc0_ambience_pack.zip",
}

## Notes of a major pentatonic scale in C, where nothing clashes. SoundPlayer moves them to fit
## the song that's playing.
C4, D4, E4, G4, A4 = 60, 62, 64, 67, 69
C5, D5, E5, G5, A5 = 72, 74, 76, 79, 81
C6, D6, E6, G6, A6 = 84, 86, 88, 91, 93


def source(name, path=""):
    """A file from a download, fetched and unpacked the first time it's needed."""
    address = SOURCES[name]
    folder = os.path.join(CACHE, name)
    packed = os.path.join(folder, address)
    if not os.path.exists(packed):
        os.makedirs(folder, exist_ok=True)
        subprocess.run(["curl", "-fsSL", "-o", packed + ".part", OGA + address], check=True)
        if address.endswith(".zip"):
            zipfile.ZipFile(packed + ".part").extractall(folder)
        elif address.endswith(".7z"):
            import py7zr

            py7zr.SevenZipFile(packed + ".part").extractall(folder)
        os.rename(packed + ".part", packed)
    return os.path.join(folder, path) if path else packed


def finish(x, bright=5200, fade_in=0.004, fade_out=0.06, loudness=LOUDNESS):
    """Softens a sound and brings it to the same loudness as the others."""
    x = kit.high_pass(x, 60)
    x = low_pass(x, bright)
    end = np.nonzero(np.abs(x).max(axis=1) > np.abs(x).max() * 0.0015)[0][-1]
    x = faded(x[: end + int(0.02 * RATE)], fade_in, fade_out)
    for _ in range(3):
        x = kit.held_down(x * kit.gain(loudness - kit.loudest(x)), kit.gain(PEAK - 1.0))
    return faded(x, fade_in, 0.01)


def tune(notes, room=0.3, **how):
    """Plays (time, note, strength) on the music box, in a soft room."""
    out = silence(0.1)
    for at, note, strength in notes:
        out = add(out, music_box(note, **how), at, strength)
    return in_a_room(out, room)


def recorded(name, path, bright=3600, start=0.0, length=0.45, thump=0.0, fade=0.12, **how):
    """A piece of a recording, darkened, that starts at once and dies away.
    `thump` adds a soft low knock under it."""
    x = kit.trimmed(low_pass(kit.read(source(name, path), 1, start), bright))
    x = kit.dying(x[: int(length * RATE)], length * 0.3, fade)
    x = faded(x / np.abs(x).max(), 0.008, 0.05)
    if thump:
        x = add(x, felt_tap(95, 0.16, 0.006, 0.03), 0.0, thump)
    return finish(x, bright, 0.006, **how)


# Interface


def button_hover():
    return [finish(felt_tap(f, 0.06, 0.006, 0.010), 2600) for f in (880, 932, 988)]


def button_press():
    return [finish(felt_tap(f, 0.14, 0.005, 0.024), 3200) for f in (494, 523, 554)]


def panel_open():
    return [
        recorded("flips", f"book_flip.{i}.ogg", 3400, length=0.5, fade=0.15, fade_out=0.15)
        for i in (2, 4, 7)
    ]


def panel_close():
    return [
        recorded("kenney", f"OGG/{n}.ogg", bright=2200, fade_out=0.08)
        for n in ("bookPlace1", "bookPlace2", "dropLeather")
    ]


# Footsteps


def step_stone():
    return [
        recorded("fantozzi", f"Fantozzi-footsteps/flac/Fantozzi-Stone{n}.flac", bright=2600)
        for n in ("L1", "R1", "L2", "R2", "L3", "R3")
    ]


def step_dirt():
    return [
        recorded("fantozzi", f"Fantozzi-footsteps/flac/Fantozzi-Sand{n}.flac", bright=2200)
        for n in ("L1", "R1", "L2", "R2", "L3", "R3")
    ]


def _rustle(number, start, length, bright, thump):
    """One footfall cut out of a long rustle: the heel, and then the rest of the foot."""
    x = low_pass(kit.read(source("rustle", f"rustle/rustle{number:02}.flac"), 1, start), bright)
    x = x[: int(length * RATE)] / np.abs(x).max()
    t = np.arange(len(x)) / RATE
    foot = np.exp(-(((t - 0.03) / 0.022) ** 2)) + 0.6 * np.exp(-(((t - 0.11) / 0.045) ** 2))
    x = add(x * foot[:, None], felt_tap(95, 0.16, 0.006, 0.03), 0.015, thump)
    return finish(x, bright, 0.006)


def step_grass():
    pieces = [(1, 0.2, 0.26), (12, 0.04, 0.26), (20, 0.0, 0.28), (4, 0.08, 0.26), (10, 0.0, 0.26)]
    return [_rustle(n, start, length, 2600, 0.5) for n, start, length in pieces]


def step_leaves():
    pieces = [(2, 0.0, 0.38), (11, 0.04, 0.38), (17, 0.07, 0.38), (15, 0.18, 0.38), (18, 0.1, 0.36)]
    return [_rustle(n, start, length, 4200, 0.35) for n, start, length in pieces]


def step_wood():
    return [
        recorded("kenney", f"OGG/footstep0{i}.ogg", bright=1800, thump=0.2) for i in (0, 1, 2, 4, 7)
    ]


def step_rock():
    gravel = [(0.0, 0.24), (0.17, 0.24), (0.33, 0.26)]
    out = [
        recorded("steps", "gravel.ogg", 3000, start, length, 0.3, 0.07)
        for start, length in gravel
    ]
    return out + [recorded("steps", "stone01.ogg", 2600, 0.0, 0.25, 0.3, 0.06)]


def step_water():
    out = []
    for semitones in (-5, -3, -1, 1):
        x = kit.trimmed(low_pass(kit.read(source("splash"), 1, 0.5), 3500), 0.02)
        x = kit.dying(kit.pitched(x[: int(0.45 * RATE)], semitones), 0.06, 0.11)
        out.append(finish(x, 2600, 0.02, 0.15))
    return out


# Trading


def _coins(number, semitones, length=0.6):
    x = kit.trimmed(kit.read(source("rpg80", f"item_coins_0{number}.ogg"), 1, 0.0, length))
    return faded(low_pass(kit.pitched(x / np.abs(x).max(), semitones), 4200), 0.005, 0.1)


def coins_paid():
    return [finish(_coins(n, s), 4400) for n, s in ((1, -4), (2, -5), (3, -5))]


def coins_earned():
    """A longer pour than paying, since it's the happier of the two."""
    out = []
    for number, semitones in ((2, -4), (3, -4), (2, -6)):
        x = add(_coins(number, semitones), _coins(1, -3), 0.11, 0.8)
        x = add(x, _coins(3, semitones - 1), 0.24, 0.6)
        out.append(finish(in_a_room(x, 0.15, 0.7), 4400, fade_out=0.2))
    return out


def goods():
    names = ("handleSmallLeather", "cloth2", "dropLeather")
    return [recorded("kenney", f"OGG/{n}.ogg", bright=2600, thump=0.15) for n in names]


def _thing(name, bright=2400):
    x = kit.trimmed(low_pass(kit.read(source("kenney", f"OGG/{name}.ogg")), bright))
    return faded(x / np.abs(x).max(), 0.006, 0.06)


def stall_set_up():
    x = add(silence(0.1), _thing("cloth1"), 0.0, 0.7)
    for at, name, amount in ((0.42, "bookPlace1", 0.7), (0.66, "bookPlace2", 0.55)):
        x = add(x, _thing(name, 1800), at, amount)
    for at, note in ((0.86, E5), (1.0, G5)):
        x = add(x, music_box(note, 1.1), at, 0.3)
    return [finish(in_a_room(x, 0.2), 3600, fade_out=0.3)]


def stall_packed():
    x = add(silence(0.1), _thing("bookPlace3", 1800), 0.0, 0.55)
    x = add(x, _thing("cloth1"), 0.16, 0.7)
    x = add(x, _thing("dropLeather", 1800), 0.62, 0.6)
    return [finish(in_a_room(x, 0.15), 2800, fade_out=0.15)]


def visitor_arrives():
    return [finish(tune([(0.0, a, 1.0), (0.17, b, 0.8)])) for a, b in ((G5, E5), (A5, G5), (G5, D5))]


def offer_right():
    return [finish(tune([(0.0, C5, 0.8), (0.11, E5, 0.85), (0.22, G5, 0.9), (0.36, C6, 0.8)]))]


def offer_wrong():
    """Two low wooden notes that go down a step: a shake of the head, not a buzzer."""
    out = []
    for first, second in ((E4, D4), (D4, C4)):
        x = silence(0.1)
        for at, note in ((0.0, first), (0.16, second)):
            x = add(x, music_box(note, 0.6, 0.01, 0.15), at, 0.5)
            x = add(x, felt_tap(kit.hertz(note), 0.2, 0.01, 0.05), at, 0.7)
        out.append(finish(in_a_room(x, 0.2), 2200, fade_out=0.2))
    return out


def written_down():
    """A pen: three short soft strokes on paper."""
    rng = np.random.default_rng(3)
    out = []
    for lengths in ((0.09, 0.06, 0.13), (0.07, 0.12, 0.08)):
        x, at = silence(0.1), 0.0
        for length in lengths:
            stroke = kit.band_pass(rng.standard_normal((int(length * RATE), 1)), 900, 2800)
            x = add(x, faded(stroke, length * 0.4, length * 0.5), at)
            at += length + 0.035
        out.append(finish(x, 3000, 0.01, 0.05))
    return out


# Quests and days


def quest_step():
    return [finish(tune([(0.0, G4, 0.7), (0.13, C5, 0.8), (0.26, E5, 0.8)], warmth=0.8))]


def quest_done():
    """A small tune that comes home, over two held chords."""
    notes = [(0.0, G4), (0.16, C5), (0.32, E5), (0.48, G5), (0.80, E5), (0.96, G5), (1.12, C6)]
    x = [(at, note, 0.75) for at, note in notes]
    for chord, at in (((C4, G4), 0.0), ((C4, E4, G4, C5), 1.12)):
        x += [(at + 0.02 * i, note, 0.4) for i, note in enumerate(chord)]
    return [finish(tune(x, 0.4, seconds=2.4, warmth=0.8), fade_out=0.8)]


def something_learned():
    notes = [C5, D5, E5, G5, A5, C6, E6]
    return [finish(tune([(0.085 * i, n, 0.6) for i, n in enumerate(notes)], 0.45), fade_out=0.6)]


def house_bought():
    """The longest tune there is, for the one thing the whole run is about."""
    melody = [(0.0, G4), (0.2, C5), (0.4, E5), (0.6, G5), (1.0, A5), (1.2, G5), (1.4, E5)]
    melody += [(1.8, D5), (2.0, E5), (2.2, G5), (2.6, C6)]
    x = [(at, note, 0.75) for at, note in melody]
    for at, chord in ((0.0, (C4, G4)), (1.0, (A4 - 12, E4, A4)), (1.8, (G4 - 12, D4, G4))):
        x += [(at + 0.02 * i, note, 0.4) for i, note in enumerate(chord)]
    x += [(2.6 + 0.035 * i, note, 0.4) for i, note in enumerate((C4, G4, C5, E5, G5))]
    return [finish(tune(x, 0.45, seconds=2.8, warmth=0.8), fade_out=1.0)]


def falling_asleep():
    notes = [(0.0, G5, 0.6), (0.34, E5, 0.55), (0.68, D5, 0.5), (1.12, C5, 0.5), (1.14, G4, 0.3)]
    return [finish(tune(notes, 0.5, seconds=2.0, softness=0.012, warmth=0.9), 3600, fade_out=0.8)]


def waking_up():
    notes = [(0.0, C5, 0.5), (0.2, D5, 0.55), (0.4, G5, 0.6), (0.62, E5, 0.5), (0.84, C6, 0.55)]
    return [finish(tune(notes, 0.4, seconds=1.8, softness=0.008), fade_out=0.6)]


# Enchanting


def reagent_in():
    """A small stone dropped into something that rings."""
    out = []
    for first, second in ((E5, C6), (D5, A5), (G5, D6)):
        x = add(silence(0.1), felt_tap(330, 0.14, 0.005, 0.03), 0.0, 0.5)
        x = add(x, music_box(first, 1.0), 0.015, 0.45)
        x = add(x, music_box(second, 1.2), 0.07, 0.5)
        out.append(finish(in_a_room(x, 0.35), fade_out=0.3))
    return out


def reagent_out():
    notes = ((A5, E5), (G5, D5))
    return [finish(tune([(0.0, a, 0.4), (0.07, b, 0.5)], seconds=0.8), 3400) for a, b in notes]


## Up to twelve threads rise through two and a half octaves, then stay at the top
LADDER = [C5 - 12, D4, E4, G4, A4, C5, D5, E5, G5, A5, C6, D6]


def thread_drawn():
    return [finish(tune([(0.0, n, 1.0)], 0.3, seconds=0.9, softness=0.008)) for n in LADDER]


def enchantment_lit():
    """A chord that opens like a flower over a slow breath."""
    notes = [(0.07 * i, n, 0.55) for i, n in enumerate((C5, G5, C6, E6))]
    x = tune(notes, 0.5, seconds=2.0)
    t = np.arange(int(1.9 * RATE)) / RATE
    breath = sum(np.sin(2 * np.pi * kit.hertz(n) * t) for n in (C4, G4, C5, E5))[:, None]
    x = add(x, np.repeat(faded(breath, 0.35, 1.3), 2, axis=1), 0.0, 0.09)
    return [finish(x, fade_out=0.5)]


def rune_wrong():
    """Soft and a little unsure: the same note twice, the second one lower in the room."""
    x = tune([(0.0, D5, 0.5), (0.15, C5, 0.4)], 0.2, seconds=0.5, warmth=0.2, softness=0.012)
    return [finish(x, 2400, fade_out=0.15)]


def item_enchanted():
    """Everything falls into place: a run up, a held chord, and two bells far above."""
    notes = [(0.07 * i, n, 0.45) for i, n in enumerate((C5, D5, E5, G5, A5))]
    notes += [(0.40 + 0.025 * i, n, 0.5) for i, n in enumerate((C4, G4, C5, E5, G5, C6))]
    notes += [(0.95, E6, 0.22), (1.2, G6, 0.16)]
    return [finish(tune(notes, 0.5, seconds=2.6, warmth=0.8), fade_out=0.9)]


# Places


def _place(x, bright, overlap=3.0):
    """Finishes a long sound that goes round and round."""
    x = kit.looped(low_pass(x, bright), overlap)
    for _ in range(3):
        x = kit.held_down(x * kit.gain(AMBIENCE_LOUDNESS - kit.overall(x)), kit.gain(-18.0))
    return x * kit.gain(AMBIENCE_LOUDNESS - kit.overall(x))


def _nature(name, start, seconds):
    return kit.read(source("nature", f"{NATURE}/{name}.mp3"), 2, start, seconds)


NATURE = "AustralWaves_CC0_Ambience_Pack"


def river():
    return _place(kit.high_pass(_nature("02_River_High_Flow", 60, 31), 220), 2400)


def forest():
    return _place(kit.high_pass(_nature("08_Autumn_Forest_Morasko", 20, 35), 180), 3200)


def birds():
    """Single calls out of a dense recording, lower and further away, with quiet in between."""
    x = kit.pitched(kit.high_pass(kit.read(source("birds")), 1200), -5)
    size = int(0.08 * RATE)
    loud = np.convolve(np.abs(x[:, 0]), np.ones(size) / size, "same") > 0.018
    edges = np.flatnonzero(np.diff(loud.astype(int)))
    calls = []
    for start, end in zip(edges[:-1], edges[1:]):
        if loud[(start + end) // 2] and 0.15 * RATE < end - start < 1.3 * RATE:
            call = faded(x[max(0, start - 2000) : end + 2000], 0.03, 0.08)
            calls.append(call / np.sqrt((call**2).mean()))
    rng = np.random.default_rng(5)
    out, at = silence(50, 2), 0.5
    while at < 47:
        call = calls[rng.integers(len(calls))]
        side, far = rng.uniform(0.2, 0.8), rng.uniform(0.3, 0.75)
        both = np.hstack([call * np.sqrt(1 - side), call * np.sqrt(side)])
        for again in range(rng.integers(1, 3)):
            out = add(out, both, at + again * (len(call) / RATE + 0.25), far)
        at += rng.uniform(0.8, 3.2)
    out = in_a_room(out, 0.5, 1.6)[: 50 * RATE]
    air = kit.band_pass(_nature("08_Autumn_Forest_Morasko", 20, 50), 150, 900)
    out = out / kit.gain(kit.overall(out)) + 0.3 * air / kit.gain(kit.overall(air))
    return _place(out, 4600)


def crickets():
    """A handful of crickets that each keep their own slow time, the far ones softer."""
    rng = np.random.default_rng(11)
    seconds = 36
    out = silence(seconds + 2, 2)
    for i in range(7):
        pitch, far = rng.uniform(2700, 3500), rng.uniform(0.15, 1.0) ** 1.5
        rest, pulses, side = rng.uniform(0.75, 1.5), rng.integers(3, 5), rng.uniform(0.1, 0.9)
        t = np.arange(int(0.021 * RATE)) / RATE
        at = rng.uniform(0, 1.5)
        while at < seconds:
            for j in range(pulses):
                sweep = pitch * (1 - 0.02 * t / t[-1])
                pulse = faded(np.sin(2 * np.pi * sweep * t)[:, None], 0.009, 0.011)
                both = np.hstack([pulse * np.sqrt(1 - side), pulse * np.sqrt(side)])
                out = add(out, both, at + j * 0.034, far * (0.6 + 0.15 * j))
            at += rest * rng.uniform(0.94, 1.06) * (1 if rng.random() > 0.08 else 3)
    out = in_a_room(out, 0.8, 1.4)[: seconds * RATE]
    air = kit.band_pass(_nature("08_Autumn_Forest_Morasko", 60, seconds), 120, 700)
    out = out / kit.gain(kit.overall(out)) + 0.5 * air / kit.gain(kit.overall(air))
    return _place(out, 4200)


## The three strongest pitches in six vowels, which is what makes a murmur sound like people
VOWELS = (
    (730, 1090, 2440), (530, 1840, 2480), (390, 1990, 2550),
    (570, 840, 2410), (440, 1020, 2240), (500, 1500, 2500),
)  # fmt: skip


def _talker(rng, seconds):
    """Somebody talking too far away to make out a word."""
    n = int(seconds * RATE)
    t = np.arange(n) / RATE
    low = rng.uniform(95, 215)
    marks = np.arange(0, seconds + 1, 0.22)
    tune_of = np.interp(t, marks, low * 2 ** rng.uniform(-0.22, 0.28, len(marks)))
    phase = np.cumsum(tune_of) / RATE
    voice = (1 - 2 * (phase % 1.0))[:, None] + 0.05 * rng.standard_normal((n, 1))
    out = np.zeros((n, 1))
    shapes = np.zeros((len(VOWELS), n))
    at = rng.uniform(0, 2.0)
    while at < seconds - 3:
        for _ in range(rng.integers(3, 11)):
            length = rng.uniform(0.10, 0.24)
            a, b = int(at * RATE), int((at + length * 1.25) * RATE)
            bump = np.sin(np.linspace(0, np.pi, b - a)) ** 0.8 * rng.uniform(0.5, 1.0)
            end = min(b, n)
            shapes[rng.integers(len(VOWELS)), a:end] += bump[: end - a]
            at += length
        at += rng.uniform(0.4, 2.8)
    for vowel, shape in zip(VOWELS, shapes):
        for strength, pitch in zip((1.0, 0.5, 0.2), vowel):
            band = kit.band_pass(voice, pitch * 0.9, pitch * 1.1, 1)
            out += strength * band * shape[:, None]
    return out / max(np.sqrt((out**2).mean()), 1e-6)


def market():
    """A murmur of people, with now and then something being put down, picked up or unfolded."""
    rng = np.random.default_rng(21)
    seconds = 42
    out = silence(seconds, 2)
    for _ in range(12):
        side, far = rng.uniform(0.15, 0.85), rng.uniform(0.25, 1.0)
        talk = _talker(rng, seconds)
        out += np.hstack([talk * np.sqrt(1 - side), talk * np.sqrt(side)]) * far
    out = in_a_room(low_pass(out, 1500, 2), 0.9, 1.5)[: seconds * RATE]
    out /= np.sqrt((out**2).mean())
    names = ("bookPlace1", "bookPlace3", "cloth1", "cloth2", "handleSmallLeather", "metalPot2")
    at = 1.0
    while at < seconds - 3:
        thing = in_a_room(_thing(names[rng.integers(len(names))], 1700), 1.0)
        out = add(out, thing, at, rng.uniform(0.4, 1.0))
        at += rng.uniform(0.9, 3.5)
    return _place(out[: seconds * RATE], 1900)


PLACES = [river, forest, birds, crickets, market]

MADE = [
    button_hover, button_press, panel_open, panel_close, step_stone, step_dirt, step_grass,
    step_leaves, step_wood, step_rock, step_water, coins_paid, coins_earned, goods, stall_set_up,
    stall_packed, visitor_arrives, offer_right, offer_wrong, written_down, quest_step, quest_done,
    something_learned, house_bought, falling_asleep, waking_up, reagent_in, reagent_out,
    thread_drawn, enchantment_lit, rune_wrong, item_enchanted,
]  # fmt: skip


def main():
    wanted = sys.argv[1:]
    os.makedirs(EFFECTS, exist_ok=True)
    os.makedirs(AMBIENCE, exist_ok=True)
    for make in MADE:
        name = make.__name__
        if wanted and name not in wanted:
            continue
        for i, x in enumerate(make()):
            # Short knocks start soonest as a wav; the ringing ones are much smaller as an ogg
            path = os.path.join(EFFECTS, f"{name}_{i + 1}")
            if x.shape[1] == 1:
                kit.write_wav(path + ".wav", x)
            else:
                kit.write_ogg(path + ".ogg", x, 5)
        print(name)
    for make in PLACES:
        if not wanted or make.__name__ in wanted:
            kit.write_ogg(os.path.join(AMBIENCE, make.__name__ + ".ogg"), make())
            print(make.__name__)


if __name__ == "__main__":
    main()
