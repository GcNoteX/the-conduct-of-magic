"""Small building blocks for make_sounds.py and check_sounds.py: reading and writing audio,
filters, a music box note, a soft room, and measuring how loud something is.

Everything works on float arrays shaped (samples, channels) at RATE. Needs numpy and scipy, and
ffmpeg on the PATH for anything that isn't a 16-bit wav.
"""

import subprocess
import wave

import numpy as np
from scipy.signal import butter, fftconvolve, lfilter, resample_poly, sosfiltfilt

RATE = 44100


def db(amount):
    return 20.0 * np.log10(max(float(amount), 1e-9))


def gain(decibels):
    return 10.0 ** (decibels / 20.0)


def read(path, channels=1, start=0.0, length=None):
    command = ["ffmpeg", "-v", "error", "-ss", str(start)]
    if length:
        command += ["-t", str(length)]
    command += ["-i", path, "-ac", str(channels), "-ar", str(RATE), "-f", "f32le", "-"]
    raw = subprocess.run(command, capture_output=True, check=True).stdout
    return np.frombuffer(raw, np.float32).reshape(-1, channels).astype(float)


def read_as_heard(path):
    """Both speakers, the way the game plays it: one channel comes out of each at full strength."""
    command = ["ffprobe", "-v", "error", "-show_entries", "stream=channels", "-of", "csv=p=0", path]
    count = subprocess.run(command, capture_output=True, text=True, check=True).stdout
    x = read(path, int(count))
    return np.repeat(x, 2, axis=1) if x.shape[1] == 1 else x


def write_wav(path, x):
    """16-bit with a little dither, so quiet tails fade away smoothly instead of crumbling."""
    noise = np.random.default_rng(1).triangular(-1, 0, 1, x.shape) * (np.abs(x) > 0)
    data = np.clip(np.round(x * 32767.0 + noise), -32768, 32767).astype("<i2")
    data[0] = 0
    data[-1] = 0
    with wave.open(path, "wb") as out:
        out.setnchannels(x.shape[1])
        out.setsampwidth(2)
        out.setframerate(RATE)
        out.writeframes(data.tobytes())


def write_ogg(path, x, quality=3):
    subprocess.run(
        ["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(RATE), "-ac", str(x.shape[1])]
        + ["-i", "-", "-c:a", "libvorbis", "-q:a", str(quality), "-bitexact", path],
        input=x.astype("<f4").tobytes(),
        check=True,
    )


def silence(seconds, channels=1):
    return np.zeros((int(seconds * RATE), channels))


def low_pass(x, hertz, order=4):
    return sosfiltfilt(butter(order, hertz, "low", fs=RATE, output="sos"), x, axis=0)


def high_pass(x, hertz, order=2):
    return sosfiltfilt(butter(order, hertz, "high", fs=RATE, output="sos"), x, axis=0)


def band_pass(x, low, high, order=2):
    return sosfiltfilt(butter(order, [low, high], "band", fs=RATE, output="sos"), x, axis=0)


def faded(x, fade_in, fade_out):
    """Eases both ends to zero along a raised cosine, so nothing clicks."""
    x = x.copy()
    a, b = min(int(fade_in * RATE), len(x)), min(int(fade_out * RATE), len(x))
    if a:
        x[:a] *= (0.5 - 0.5 * np.cos(np.pi * np.arange(a) / a))[:, None]
    if b:
        x[-b:] *= (0.5 + 0.5 * np.cos(np.pi * np.arange(1, b + 1) / b))[:, None]
    return x


def trimmed(x, lead=0.012, amount=0.15):
    """Cuts off the quiet before a sound really starts, so it's heard when it's asked for."""
    size = int(0.01 * RATE)
    shape = np.sqrt(np.convolve((x**2).mean(axis=1), np.ones(size) / size, "same"))
    first = np.argmax(shape > shape.max() * amount)
    return x[max(0, first - int(lead * RATE)) :]


def dying(x, hold, fade):
    """Lets a sound die away after a while, the way a footstep does."""
    t = np.maximum(np.arange(len(x)) / RATE - hold, 0.0)
    return x * np.exp(-t / fade)[:, None]


def held_down(x, top):
    """Turns down only the moments that stick out above `top`, smoothly, so they don't crackle."""
    from scipy.ndimage import minimum_filter1d, uniform_filter1d

    size = int(0.006 * RATE)
    need = np.minimum(1.0, top / np.maximum(np.abs(x).max(axis=1), 1e-9))
    turned = uniform_filter1d(uniform_filter1d(minimum_filter1d(need, size * 2), size), size)
    return x * turned[:, None]


def add(into, x, at=0.0, amount=1.0):
    """Mixes x into a longer array, growing it if needed."""
    start = int(at * RATE)
    if start + len(x) > len(into):
        into = np.vstack([into, np.zeros((start + len(x) - len(into), into.shape[1]))])
    into[start : start + len(x)] += x * amount
    return into


def pitched(x, semitones):
    """Plays faster or slower, which moves the pitch with it."""
    ratio = 2.0 ** (semitones / 12.0)
    return resample_poly(x, 1000, int(round(1000 * ratio)), axis=0)


def hertz(note):
    """The pitch of a MIDI note number; 60 is middle C."""
    return 440.0 * 2.0 ** ((note - 69) / 12.0)


def music_box(note, seconds=1.6, softness=0.006, warmth=0.5, strength=1.0):
    """One tine of a music box: a pure note, a warm octave, and a faint ring that dies at once."""
    t = np.arange(int(seconds * RATE)) / RATE
    f = hertz(note)
    fade = 1.1 * (523.0 / f) ** 0.5
    x = np.sin(2 * np.pi * f * t) * np.exp(-t / (fade * 0.42))
    # The two sides of a real tine are never quite in tune, which gives a slow shimmer
    x += 0.35 * np.sin(2 * np.pi * f * 1.0015 * t) * np.exp(-t / (fade * 0.6))
    x += warmth * 0.35 * np.sin(2 * np.pi * f * 2.0 * t) * np.exp(-t / (fade * 0.18))
    x += warmth * 0.3 * np.sin(2 * np.pi * f * 0.5 * t) * np.exp(-t / (fade * 0.25))
    if f * 6.27 < 6000:
        x += 0.05 * np.sin(2 * np.pi * f * 6.27 * t) * np.exp(-t / 0.03)
    return faded(x[:, None] * strength, softness, seconds * 0.35)


def felt_tap(f, seconds=0.12, softness=0.004, fade=0.022):
    """A soft knock on wood through felt."""
    t = np.arange(int(seconds * RATE)) / RATE
    x = np.sin(2 * np.pi * f * (1 + 0.15 * np.exp(-t / 0.008)) * t) * np.exp(-t / fade)
    x += 0.3 * np.sin(2 * np.pi * f * 2.71 * t) * np.exp(-t / (fade * 0.4))
    return faded(x[:, None], softness, seconds * 0.4)


def in_a_room(x, amount=0.25, seconds=1.1, seed=7):
    """Puts a sound in a small, soft, wide room. Gives stereo back."""
    rng = np.random.default_rng(seed)
    t = np.arange(int(seconds * RATE)) / RATE
    room = rng.standard_normal((len(t), 2)) * np.exp(-t / (seconds * 0.22))[:, None]
    room = band_pass(faded(room, 0.012, 0.2), 250, 3200)
    room /= np.sqrt((room**2).sum(axis=0))
    dry = np.repeat(x, 2, axis=1) if x.shape[1] == 1 else x
    wet = np.stack([fftconvolve(dry[:, c], room[:, c]) for c in (0, 1)], axis=1)
    out = np.zeros_like(wet)
    out[: len(dry)] = dry
    return out + wet * amount


def looped(x, overlap):
    """Folds the end of a recording into its beginning, so it repeats without a seam."""
    n = int(overlap * RATE)
    rise = np.sin(np.linspace(0, np.pi / 2, n))[:, None]
    out = x[:-n].copy()
    out[:n] = x[:n] * rise + x[-n:] * rise[::-1]
    return out


# Measuring


def _hear(x):
    """The K-weighting of ITU-R BS.1770, which is how loud each pitch sounds to people."""
    # The published coefficients are for 48 kHz; these are the same filters at 44.1 kHz
    shelf = ([1.53084, -2.65098, 1.16917], [1.0, -1.66365, 0.71268])
    high = ([1.0, -2.0, 1.0], [1.0, -1.98917, 0.98920])
    return lfilter(*high, lfilter(*shelf, x, axis=0), axis=0)


def moments(x, window=0.4, hop=0.05):
    """Loudness in LUFS of every 0.4 s stretch (mono counts as coming from both speakers)."""
    if x.shape[1] == 1:
        x = np.repeat(x, 2, axis=1)
    n, step = int(window * RATE), int(hop * RATE)
    x = np.vstack([np.zeros((n // 2, 2)), x, np.zeros((n, 2))])
    total = np.concatenate([[0.0], np.cumsum((_hear(x) ** 2).sum(axis=1))])
    starts = np.arange(0, len(x) - n, step)
    power = (total[starts + n] - total[starts]) / n
    return -0.691 + 10.0 * np.log10(np.maximum(power, 1e-12))


def loudest(x):
    """The loudest 0.4 s in LUFS, which fits how loud a short sound seems."""
    return float(moments(x).max())


def overall(x):
    """Integrated loudness in LUFS, which fits something that goes on for a while."""
    m = moments(x, hop=0.1)
    m = m[m > -70.0]
    if not len(m):
        return -70.0
    mean = lambda v: 10.0 * np.log10(np.mean(10.0 ** (v / 10.0)))
    return float(mean(m[m > mean(m) - 10.0]))


def peak(x):
    """The highest point of the wave between samples too, in dBFS."""
    return db(np.abs(resample_poly(x, 4, 1, axis=0)).max())


def share_above(x, hertz_limit):
    """How much of what people hear lies above a pitch, from 0 to 1."""
    heard = _hear(x)
    power = (np.abs(np.fft.rfft(heard, axis=0)) ** 2).sum(axis=1)
    pitches = np.fft.rfftfreq(len(x), 1 / RATE)
    return float(power[pitches > hertz_limit].sum() / max(power.sum(), 1e-12))
