"""Measures every sound in the game and says what would be too loud, harsh, or clicking.

Run from the project root:  python3 tools/sounds/check_sounds.py [--pictures FOLDER]
Needs numpy and scipy, and ffmpeg on the PATH. --pictures also saves a spectrogram of every file,
which needs Pillow. Exits with an error if anything breaks a rule below.

Loudness is in LUFS, as people hear it, with every volume slider at full:
- an effect is measured by its loudest 0.4 s, and may not be louder than the music around it;
- a sound of a place is measured as a whole, and has to lie well under the music.
"""

import glob
import os
import re
import sys

import numpy as np

import audio_kit as kit

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..")
## The music is at -20 LUFS, and the town plays it this much quieter (volume_db in MusicPlaylist)
MUSIC = -20.0
PLAYLIST = os.path.join(ROOT, "audio", "music_playlist.gd")

LOUDEST_EFFECT = 0.0
## The button sounds are heard all the time
LOUDEST_INTERFACE = -8.0
LOUDEST_AMBIENCE = -9.0
HIGHEST_PEAK = -5.5
## The share of a sound that may lie above 6 kHz
MOST_ABOVE_6K = 0.03
## How big the first and last sample may be
QUIET_END = 0.004
## The biggest step from one sample to the next, for spotting clicks
BIGGEST_STEP = 0.25


def resources(folder):
    """Every .tres in a folder with the sounds in it and its volume_db"""
    for path in sorted(glob.glob(os.path.join(ROOT, folder, "*.tres"))):
        text = open(path).read()
        files = re.findall(r'type="AudioStream[^"]*"[^\n]*path="res://([^"]+)"', text)
        volume = re.search(r"^volume_db = (\S+)", text, re.M)
        bus = re.search(r'^bus = "(\w+)"', text, re.M)
        yield (
            os.path.basename(path)[:-5],
            files,
            float(volume.group(1)) if volume else -12.0,
            bus.group(1) if bus else "SFX",
        )


def picture(x, path):
    from PIL import Image

    mono = x.mean(axis=1)
    size, hop = 1024, max(64, len(mono) // 700)
    mono = np.concatenate([np.zeros(size // 2), mono, np.zeros(size)])
    frames = np.stack([mono[i : i + size] for i in range(0, len(mono) - size, hop)])
    power = np.abs(np.fft.rfft(frames * np.hanning(size))) / (size / 4)
    # Pitch goes up the picture evenly, from 60 Hz to 16 kHz
    rows = np.geomspace(60, 16000, 220) / (kit.RATE / size)
    shown = 20 * np.log10(np.maximum(power[:, rows.round().astype(int)], 1e-6)).T[::-1]
    shade = np.clip((shown + 100) / 80, 0, 1)
    line = 219 - int(np.searchsorted(rows, 6000 / (kit.RATE / size)))
    image = np.stack([255 * shade, 255 * shade**2, 90 * (1 - shade) + 120 * shade], axis=2)
    image[line, ::6] = (120, 220, 255)
    Image.fromarray(image.astype(np.uint8)).resize((350, 220)).save(path)


def main():
    pictures = sys.argv[2] if sys.argv[1:2] == ["--pictures"] else None
    playlist = re.search(r"volume_db: float = (\S+)", open(PLAYLIST).read())
    music = MUSIC + float(playlist.group(1))
    print(f"Music in the town is at {music:.1f} LUFS. Everything else, compared to that:\n")
    print(f"{'file':34}{'in game':>8}{'to music':>9}{'peak':>7}{'>6kHz':>7}{'seconds':>9}")
    problems = []
    for folder in ("audio/effects", "town/content/ambience"):
        is_place = folder.endswith("ambience")
        for name, files, volume, bus in resources(folder):
            if not files:
                problems.append(f"{name} has no sounds in it")
            for file in files:
                x = kit.read_as_heard(os.path.join(ROOT, file))
                own = kit.overall(x) if is_place else kit.loudest(x)
                heard = own + volume
                peak, high = kit.peak(x), kit.share_above(x, 6000)
                limit = LOUDEST_EFFECT
                if is_place:
                    limit = LOUDEST_AMBIENCE
                elif bus == "Interface":
                    limit = LOUDEST_INTERFACE
                title = os.path.basename(file)
                print(
                    f"{title:34}{heard:8.1f}{heard - music:+9.1f}{peak:7.1f}{high:7.1%}"
                    f"{len(x) / kit.RATE:9.2f}"
                )
                if heard - music > limit:
                    problems.append(f"{title} is too loud: {heard - music:+.1f} dB to the music")
                if peak > HIGHEST_PEAK:
                    problems.append(f"{title} peaks at {peak:.1f} dB")
                if high > MOST_ABOVE_6K:
                    problems.append(f"{title} is harsh: {high:.1%} lies above 6 kHz")
                step = np.abs(np.diff(x, axis=0)).max()
                if step > BIGGEST_STEP:
                    problems.append(f"{title} may click: it jumps by {step:.2f} at once")
                ends = [np.abs(x[0]).max(), np.abs(x[-1]).max()]
                if is_place:
                    # A loop may start and end anywhere, as long as the two fit together
                    ends = [np.abs(x[0] - x[-1]).max() / 8.0]
                if max(ends) > QUIET_END:
                    problems.append(f"{title} doesn't start and end in silence: {max(ends):.3f}")
                if pictures:
                    os.makedirs(pictures, exist_ok=True)
                    picture(x, os.path.join(pictures, title + ".png"))
    print("\n" + ("\n".join(problems) if problems else "Nothing is too loud, harsh or clicking."))
    sys.exit(1 if problems else 0)


if __name__ == "__main__":
    main()
