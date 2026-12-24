"""Every sound in the game, synthesised from scratch:  python3 tools/audio/synth.py  (needs numpy and ffmpeg)
Loops are built on a circle (whole periods, circular convolution, tails that wrap round), so they repeat
without a click. Written as Ogg Vorbis because, unlike MP3, it keeps a loop's exact length."""
import os, subprocess, sys
from concurrent.futures import ThreadPoolExecutor
import numpy as np

SR = 44100
OUT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../assets/audio"))
os.makedirs(OUT, exist_ok=True)
TAU = 2 * np.pi
jobs = []


def save(name, x, loud=0.16, peak=0.92, quality=4):
    """Normalise by loudness, then hold the peaks: sounds stay balanced against each other."""
    x = np.asarray(x, float)
    x = x - x.mean(axis=0)
    level = np.sqrt((x ** 2).mean()) if len(x) > SR else np.sqrt((x ** 2).mean() * len(x) / (SR * .5)) + 1e-9
    x = x / level * loud
    if np.abs(x).max() > peak:
        x = np.tanh(x / np.abs(x).max() * 1.5) / np.tanh(1.5) * peak
    jobs.append((name, x, quality))


def encode(job):
    name, x, quality = job
    raw = (x * 32767).astype("<i2").tobytes()
    subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-f", "s16le", "-ar", str(SR), "-ac", str(1 if x.ndim == 1 else 2), "-i", "-",
                    "-map_metadata", "-1", "-fflags", "+bitexact", "-flags:a", "+bitexact", "-c:a", "libvorbis", "-q:a", str(quality), f"{OUT}/{name}.ogg"], input=raw, check=True)
    return f"{name:18s} {len(x) / SR:5.2f}s  rms {np.sqrt((x ** 2).mean()):.3f}  peak {np.abs(x).max():.2f}"


def t(sec):
    return np.arange(int(round(SR * sec))) / SR


def seeded(name):
    return np.random.default_rng(sum(map(ord, name)))


def band(rng, sec, lo, hi, tilt=0.0):
    """Band-limited noise with soft edges, periodic over its own length, unit loudness."""
    n = int(round(SR * sec))
    f = np.maximum(np.fft.rfftfreq(n, 1 / SR), 1)
    mag = (f / lo) ** -tilt / (1 + (lo / f) ** 6) / (1 + (f / hi) ** 6)
    x = np.fft.irfft(mag * np.exp(1j * TAU * rng.random(len(f))), n)
    return x / x.std()


def circular(x, ir):
    """Convolve on a circle, so a loop's tail lands at its start."""
    n = len(x)
    h = np.zeros(n)
    for a in range(0, len(ir), n):
        piece = ir[a:a + n]
        h[:len(piece)] += piece
    return np.fft.irfft(np.fft.rfft(x) * np.fft.rfft(h), n)


def modes(sec, spec):
    x = t(sec)
    return sum(a * np.sin(TAU * f * x) * np.exp(-x / d) for f, a, d in spec)


def thin(x, corner, amount):
    """Ease off everything below `corner`: most players listen on a phone speaker, which has no bass."""
    f = np.maximum(np.fft.rfftfreq(len(x), 1 / SR), 1)
    return np.fft.irfft(np.fft.rfft(x, axis=0).T * np.minimum(1, f / corner) ** amount, len(x)).T


def fade(x, a=0.002, b=0.02):
    n, m = max(1, int(SR * a)), max(1, int(SR * b))
    x = x.copy()
    x[:n] *= np.linspace(0, 1, n)
    x[-m:] *= np.linspace(1, 0, m)
    return x


def mix(length, *parts):
    out = np.zeros(int(round(SR * length)))
    for at, x in parts:
        a = int(round(SR * at))
        x = x[:len(out) - a]
        out[a:a + len(x)] += x
    return out


# engines ------------------------------------------------------------------------------------------
def engine(name, cycle, firing, pipe, sec=2.0, uneven=0.18, breath=0.25, drive=1.6, seed=""):
    """Each cylinder fires a pressure pulse into an exhaust that rings at its own notes.
    `cycle` is engine cycles a second (two crank turns); `firing` the moments in a cycle a cylinder fires."""
    rng = seeded(name + seed)
    n = int(SR * sec)
    f = np.fft.rfftfreq(n, 1 / SR)
    count = round(cycle * sec)
    strength = 1 + uneven * rng.uniform(-1, 1, len(firing))
    spectrum = np.zeros(len(f), complex)
    gate = np.zeros(n)
    x = t(sec)
    for k in range(count):
        for c, at in enumerate(firing):
            when = (k + at + rng.normal(0, 0.004)) / cycle
            power = strength[c] * (1 + rng.normal(0, 0.06))
            spectrum += power * np.exp(-1j * TAU * f * when)
            gate += power * np.exp(-((x - when) % sec) * cycle * len(firing) * 1.8)
    # a pulse is a sharp rise and a slower fall
    width = 0.10 / (cycle * len(firing)) + 0.0004
    pulse = 1 / (1 + 1j * TAU * f * width) ** 2
    blast = np.fft.irfft(spectrum * pulse, n)
    blast /= blast.std()
    ringing = circular(blast, modes(0.35, pipe))
    ringing /= ringing.std()
    air = band(rng, sec, 350, 3800, 0.55) * gate / gate.max()
    air /= air.std()
    mechanical = band(rng, sec, 1800, 6500, 0.3) * (0.6 + 0.4 * np.sin(TAU * cycle * 2 * x))
    y = np.tanh(drive * (0.55 * blast + 0.75 * ringing + breath * air)) + 0.05 * mechanical
    save(name, thin(y, 420, 0.85), 0.15)


four = [0, .25, .5, .75]
v8 = [0, .115, .25, .385, .5, .605, .75, .89]  # uneven banks give the burble
engine("engine_small_low", 17.5, four, [(92, 1, .05), (185, .8, .04), (390, .5, .025), (820, .25, .012), (1650, .1, .006)], uneven=.25)
engine("engine_small_high", 44, four, [(178, 1, .03), (352, .9, .025), (710, .7, .015), (1450, .45, .008), (2700, .25, .004)], breath=.35, drive=2.2)
engine("engine_big_low", 10, v8, [(48, 1, .09), (81, 1, .07), (164, .7, .05), (330, .35, .025), (700, .15, .01)], uneven=.4, breath=.2)
engine("engine_big_high", 25, v8, [(100, 1, .05), (202, 1, .04), (405, .7, .02), (900, .4, .01), (1900, .2, .005)], uneven=.3, breath=.35, drive=2.4)
x = t(2)
whine = sum(a * np.sin(TAU * f * x + .25 * np.sin(TAU * 5 * x)) for f, a in ((220, .8), (330, .35), (660, .5), (1320, .3), (1980, .12), (2640, .08)))
save("engine_electric", whine * (1 + .12 * np.sin(TAU * 11 * x)) + .35 * band(seeded("ev"), 2, 200, 1200, .5), .11)

# the road -----------------------------------------------------------------------------------------
rng = seeded("skid")
x = t(2)
wobble = 2.2 * np.sin(TAU * 6.5 * x) + 1.4 * np.sin(TAU * 11 * x + 1)
squeal = sum(a * np.sin(TAU * f * x + m * wobble + p) for f, a, m, p in ((842, 1, 1, 0), (1008, .8, 1.2, 1), (1684, .4, 2, 2), (2210, .18, 2.4, 3)))
save("skid_loop", squeal * (.75 + .25 * band(rng, 2, 2, 14)) + .9 * band(rng, 2, 600, 2600, .3), .12)
rng = seeded("wind")
save("wind_loop", band(rng, 4, 90, 900, .7) * (1 + .22 * band(rng, 4, .3, 2)) + .25 * band(rng, 4, 1200, 4000, .5), .13)
rng = seeded("nitro")
jet = band(rng, 2, 160, 5200, .35) * (1 + .3 * np.sin(TAU * 47 * x)) + .7 * np.tanh(2 * np.sin(TAU * 94 * x + .6 * np.sin(TAU * 3 * x)))
save("nitro_loop", jet, .14)

x = t(.75)
sweep = np.cumsum(180 + 1500 * (x / .75) ** 1.6) / SR
rng = seeded("nitro start")
rush = band(rng, .75, 300, 8000, .3) * np.sin(np.pi * np.clip(x / .75, 0, 1) ** .55) ** 2
save("nitro_start", fade(.9 * rush + .45 * np.sin(TAU * sweep) * np.exp(-x * 4) + 1.4 * np.sin(TAU * (60 * x - 30 * x * x)) * np.exp(-x * 9), .003, .1), .2)
rng = seeded("shift")
x = t(.26)
save("gear_shift", fade(np.sin(TAU * 95 * x) * np.exp(-x * 38) + .5 * band(rng, .26, 900, 5200, .4) * np.exp(-x * 26) * (x > .02) + .35 * modes(.26, [(410, 1, .02), (1240, .6, .01)]), .001, .05), .1)
for name, sec, low, count, size in (("crash_light", .7, 110, 7, .7), ("crash_heavy", 1.5, 62, 24, 1.3)):
    rng = seeded(name)
    x = t(sec)
    body = 1.6 * np.sin(TAU * (low * x - low * .35 * x * x)) * np.exp(-x * 9 / size) + 1.5 * band(rng, sec, 80, 2600, .5) * np.exp(-x * 13 / size)
    metal = modes(sec, [(rng.uniform(320, 3400), rng.uniform(.1, .35), rng.uniform(.03, .16) * size) for _ in range(16)])
    glass = np.zeros(len(x))
    for _ in range(count):  # bits landing afterwards
        at = .05 + rng.random() ** 1.7 * (sec - .25)
        glass += mix(sec, (at, rng.uniform(.08, .3) * modes(.09, [(rng.uniform(2600, 7600), 1, .018), (rng.uniform(1800, 5200), .6, .012)])))
    save(name, fade(np.tanh(1.5 * (body + metal)) + glass, .001, .12), .2 if size > 1 else .16)
rng = seeded("landing")
x = t(.45)
save("landing", fade(1.5 * np.sin(TAU * (78 * x - 50 * x * x)) * np.exp(-x * 13) + .7 * band(rng, .45, 70, 900, .6) * np.exp(-x * 20) + .3 * np.sin(TAU * 19 * x) * modes(.45, [(640, .5, .05), (910, .4, .04)]), .001, .08), .15)
rng = seeded("whoosh")
x = t(.5)
shape = np.exp(-((x - .2) / .085) ** 2)
save("whoosh", fade(band(rng, .5, 250, 2400, .4) * shape + .4 * band(rng, .5, 2400, 7000, .3) * np.exp(-((x - .17) / .05) ** 2), .01, .05), .13)
x = t(.55)
honk = sum(np.tanh(2.2 * np.sin(TAU * f * x)) * a + .35 * np.sin(TAU * f * 3 * x) * a for f, a in ((415.3, 1), (523.3, .9)))
save("horn", fade(circular(np.pad(honk, (0, 4000)), modes(.05, [(900, 1, .006), (1700, .7, .004)])) + 0, .012, .12), .13)
honk = sum(np.tanh(3 * np.sin(TAU * f * t(1.1))) * a for f, a in ((155.6, 1), (185, .9), (233.1, .8), (311.1, .4)))
save("horn_big", fade(honk, .05, .2), .15)
# the horn pack: a truck, a tune, a duck and a train
def horn(notes, sec, drive=2.4):
    x = t(sec)
    return sum(np.tanh(drive * np.sin(TAU * f * x + .15 * np.sin(TAU * 5 * x))) * a for f, a in notes)


save("horn_truck", fade(np.concatenate([horn(((138.6, 1), (174.6, .9), (207.7, .7)), .28, 3), np.zeros(2600), horn(((138.6, 1), (174.6, .9), (207.7, .7)), .7, 3)]), .03, .12), .15)
save("horn_tune", fade(np.concatenate([np.pad(fade(horn(((f, 1), (f * 1.26, .6)), d), .008, .03), (0, 700)) for f, d in ((392, .13), (392, .13), (392, .13), (523.3, .3), (659.3, .16), (784, .42))]), .01, .06), .13)
x = t(.2)
quack = np.tanh(4 * np.sin(TAU * np.cumsum(330 - 420 * x) / SR)) * (.6 + .4 * np.sin(TAU * 58 * x)) * np.sin(np.pi * x / .2) ** .5
save("horn_duck", fade(np.concatenate([quack, np.zeros(3600), quack]), .006, .03), .12)
save("horn_train", fade(horn(((311.1, 1), (370, .9), (415.3, .8), (493.9, .8), (622.3, .5)), 1.5, 1.8), .09, .4), .14)
rng = seeded("door")
x = t(.35)
save("door", fade(1.2 * np.sin(TAU * 84 * x) * np.exp(-x * 24) + .8 * band(rng, .35, 120, 1500, .5) * np.exp(-x * 34) + mix(.35, (.045, .4 * modes(.1, [(1900, 1, .008), (870, .8, .012)]))), .001, .05), .11)

# places -------------------------------------------------------------------------------------------
L = 24.0
x = t(L)
rng = seeded("city")
city = .8 * band(rng, L, 55, 420, 1.0) * (.8 + .2 * np.sin(TAU * x / L * 3))
for at, w, a in ((3.5, 1.2, .8), (10.5, .9, .6), (17.5, 1.4, .9)):
    far = np.minimum(np.abs(x - at), L - np.abs(x - at))
    city += a * band(rng, L, 150, 1200, .6) * np.exp(-(far / w) ** 2)
for start in (1.2, 6.4, 7.1, 13.2, 14.0, 20.5, 21.6):
    f0 = rng.uniform(2700, 3900)
    for k in range(rng.integers(2, 6)):  # a bird, saying something short several times
        a = x - start - k * .17
        city += np.where((a > 0) & (a < .1), .22 * np.sin(TAU * (f0 * a + rng.uniform(1500, 5000) * a * a)) * np.sin(np.pi * np.clip(a / .1, 0, 1)) ** 2, 0)
save("city_ambience", city, .09, quality=3)
rng = seeded("rain")
drops = np.zeros(int(SR * 6))
for _ in range(900):
    at = rng.integers(0, len(drops))
    d = modes(.02, [(rng.uniform(1800, 7000), rng.uniform(.2, 1), .0025)])
    drops[(at + np.arange(len(d))) % len(drops)] += d
save("rain_loop", .7 * band(rng, 6, 700, 9000, .45) + .5 * band(rng, 6, 120, 600, .5) + 1.6 * drops, .1, quality=3)


# rewards and interface: one family of soft mallets, all in C -------------------------------------------
def midi(n):
    return 440 * 2 ** ((n - 69) / 12)


def mallet(n, sec=.9, decay=5.0, bright=.4):
    f, x = midi(n), t(sec)
    hit = np.exp(-x * decay)
    y = np.sin(TAU * f * x + bright * np.exp(-x * 18) * np.sin(TAU * f * 3 * x)) * hit
    y += .28 * np.sin(TAU * f * 2 * x) * hit ** 1.7 + .12 * np.sin(TAU * f * 5.4 * x) * np.exp(-x * 40) + .06 * np.sin(TAU * f * 1.003 * x) * hit
    return fade(y, .0015, .05)


def room(x, amount=.22, sec=.5, seed="room"):
    ir = seeded(seed).standard_normal(len(t(sec))) * np.exp(-t(sec) / (sec * .22))
    n = len(x) + len(ir)
    wet = np.fft.irfft(np.fft.rfft(x, n) * np.fft.rfft(ir, n), n)
    out = np.pad(x, (0, len(ir)))
    return out + wet / (wet.std() + 1e-9) * out.std() * amount


def tune(notes, step, tail=1.0, **kw):
    """notes: (beat, midi, volume)"""
    end = max(b for b, _, _ in notes) * step + tail
    return fade(room(mix(end, *((b * step, v * mallet(n, tail, **kw)) for b, n, v in notes))), .001, .15)


def swell(sec, up=True):
    rng = seeded("swell")
    x = t(sec)
    return band(rng, sec, 1500, 9000, .2) * ((x / sec) ** 3 if up else (1 - x / sec) ** 2)


save("pickup", tune([(0, 76, .8), (1, 83, 1)], .075, .6), .12)
save("complete", tune([(0, 72, .7), (1, 76, .75), (2, 79, .8), (3, 84, 1), (3, 76, .5), (5, 88, .55)], .085, 1.1), .15)
save("perfect", tune([(0, 79, .7), (.5, 84, .75), (1, 88, .8), (1.5, 91, .9), (2, 96, 1)], .1, .9, bright=.7), .13)
save("late", tune([(0, 67, .9), (1.6, 63, .9), (1.6, 58, .5)], .12, .9, bright=.15), .12)
save("coin", tune([(0, 88, .6), (.7, 93, 1)], .07, .35, decay=11, bright=.9), .08)
save("purchase", mix(1.4, (0, .5 * modes(.08, [(210, 1, .02), (1900, .5, .008)])), (.05, tune([(0, 84, .8), (1, 88, .8), (2, 91, 1), (2, 79, .6)], .06, .8, bright=.8))), .14)
save("notify", tune([(0, 81, .7), (1, 86, .8)], .08, .45, bright=.2), .08)
save("step_done", tune([(0, 79, .8), (1, 84, 1), (1, 76, .4)], .09, .7, bright=.6), .12)
save("click", fade(modes(.05, [(1250, 1, .008), (2500, .4, .004), (320, .6, .01)]), .0005, .01), .05)
save("tick", fade(modes(.07, [(1760, 1, .013), (3520, .3, .006)]), .0005, .01), .05)
save("streak", tune([(0, 84, .7), (.6, 86, .8), (1.2, 91, 1)], .08, .5, bright=.9), .1)
save("level_up", mix(2.6, (0, .10 * swell(.5)), (.45, tune([(0, 60, .8), (0, 72, .8), (0, 76, .7), (0, 79, .7), (1, 79, .7), (2, 84, .8), (3, 88, .9), (4, 91, 1), (4, 84, .6), (4, 72, .6)], .1, 1.5, decay=3.2))), .17)
brass = lambda n, sec: fade(np.tanh(1.6 * sum(np.sin(TAU * midi(n) * k * t(sec) + .02 * np.sin(TAU * 5.5 * t(sec)) * k) / k ** 1.25 for k in range(1, 9))), .03, .12)
chord = lambda ns, sec: sum(brass(n, sec) for n in ns) / len(ns)
save("fanfare", fade(room(mix(3.0, (0, chord([60, 64, 67], .16)), (.2, chord([60, 64, 67], .16)), (.4, chord([62, 65, 69], .3)), (.75, 1.15 * chord([60, 64, 67, 72], 1.6)),
                                    *((.75 + i * .09, .5 * mallet(n, 1.2)) for i, n in enumerate((72, 76, 79, 84, 88, 91, 96)))), .3, .7), .003, .4), .19)
x = t(1.3)
save("alarm", fade(room(np.tanh(1.8 * np.sin(TAU * np.cumsum(np.where((x * 3.1) % 1 < .5, 587.3, 440)) / SR)) * np.exp(-x * .8) + .8 * np.sin(TAU * 55 * x) * np.exp(-((x * 3.1) % .5) * 5), .2), .004, .3), .14)
save("event", fade(room(mix(2.2, *((i * .11, .7 * mallet(n, 1.3, 3.5, .7)) for i, n in enumerate((67, 72, 76, 79))), (.5, 1.0 * chord([72, 76, 79], .5)), (.5, .1 * swell(.6, False))), .3, .6), .002, .3), .16)


# music --------------------------------------------------------------------------------------------
class Song:
    """A loop of `bars` 4/4 bars. Notes that ring past the end wrap round to the start."""

    def __init__(self, name, bpm, bars, swing=0.0):
        self.name, self.beat, self.n = name, 60 / bpm, int(round(SR * 60 / bpm * 4 * bars))
        self.bus = {}
        self.swing = swing
        self.rng = seeded(name)

    def put(self, beat, x, pan=0.0, send=0.0, bus="dry"):
        half = beat * 2
        if self.swing and abs(half - round(half)) < 1e-6 and round(half) % 2 == 1:
            beat += self.swing / 2
        at = int(beat * self.beat * SR)
        for key, gain in ((bus, 1.0), ("room", send)):
            if gain:
                out = self.bus.setdefault(key, np.zeros((self.n, 2)))
                where = (at + np.arange(len(x))) % self.n
                out[where, 0] += x * gain * np.cos((pan + 1) * np.pi / 4)
                out[where, 1] += x * gain * np.sin((pan + 1) * np.pi / 4)

    def finish(self, loud, duck=None, wet=.5, room_time=1.4):
        out = sum(v for k, v in self.bus.items() if k != "room")
        if duck is not None:  # everything but the drums breathes with the kick
            env = np.ones(self.n)
            x = t(.28)
            for beat in duck:
                at = int(beat * self.beat * SR)
                env[(at + np.arange(len(x))) % self.n] *= .55 + .45 * (x / .28)
            drums = self.bus.get("drums", 0)
            out = (out - drums) * env[:, None] + drums
        if "room" in self.bus:
            for ch in (0, 1):
                ir = seeded(f"{self.name}{ch}").standard_normal(len(t(room_time))) * np.exp(-t(room_time) / (room_time * .2))
                ir /= np.sqrt((ir ** 2).sum())
                out[:, ch] += wet * circular(self.bus["room"][:, ch], ir)
        f = np.fft.rfftfreq(self.n, 1 / SR)
        shape = 1 / (1 + (32 / np.maximum(f, 1)) ** 4) / (1 + (f / 13500) ** 6)
        for ch in (0, 1):
            out[:, ch] = np.fft.irfft(np.fft.rfft(out[:, ch]) * shape, self.n)
        out = thin(out, 170, 0.7)
        out = np.tanh(out / np.percentile(np.abs(out), 99.5) * .9)
        save(self.name, out, loud)


def kick(deep=48, sec=.3, snap=.35):
    x = t(sec)
    return fade(np.sin(TAU * (deep * x + 5.5 * (1 - np.exp(-x * 34)) / 1.6)) * np.exp(-x * 11) + snap * np.exp(-x * 300), .0005, .05)


def snare(rng, sec=.22, tone=185, noise=.8):
    x = t(sec)
    return fade(.6 * np.sin(TAU * tone * x) * np.exp(-x * 26) + noise * .4 * band(rng, sec, 900, 7500, .25) * np.exp(-x * 19), .0005, .03)


def hat(rng, sec=.06, decay=70):
    x = t(sec)
    return fade(.3 * band(rng, sec, 6500, 13000) * np.exp(-x * decay), .0005, .01)


def keys(n, sec):
    """A mellow electric piano."""
    f, x = midi(n), t(sec + .25)
    body = np.sin(TAU * f * x + .9 * np.exp(-x * 4) * np.sin(TAU * f * x) + .22 * np.exp(-x * 25) * np.sin(TAU * f * 14 * x))
    return fade(body * np.exp(-x * 1.4) * (1 + .12 * np.sin(TAU * 4.6 * x)), .004, .22)


def bass(n, sec, grit=1.2):
    f, x = midi(n), t(sec)
    return fade(np.tanh(grit * (np.sin(TAU * f * x) + .35 * np.sin(TAU * f * 2 * x) * np.exp(-x * 6) + .12 * np.sin(TAU * f * 3 * x) * np.exp(-x * 9))) * np.exp(-x * 1.2), .004, .04)


def pluck(n, sec=.5, cut=6):
    f, x = midi(n), t(sec)
    return fade(sum(np.sin(TAU * f * k * x + k) / k * np.exp(-x * (3 + cut * k * .55)) for k in range(1, 8)), .001, .05)


def cruise(name, bpm, chords, roots, melody, swing):
    s = Song(name, bpm, len(chords) * 2, swing)
    kicks = []
    for bar in range(len(chords) * 2):
        b = bar * 4
        notes, root = chords[bar // 2], roots[bar // 2]
        for at, long in ((0, 1.4), (1.5, .4), (2.5, 1.1)) if bar % 2 == 0 else ((0, .9), (1.5, 1.6)):
            for i, n in enumerate(notes):
                s.put(b + at, .16 * keys(n, long * s.beat), pan=-.35 + .23 * i, send=.35)
        for at, n, long in ((0, root, .9), (1.5, root, .35), (2, root + 7, .4), (2.75, root + 12, .2), (3.25, root + 10, .3)) if bar % 2 == 0 else ((0, root, .9), (1.5, root + 7, .4), (2.5, root + 3 if bar % 4 == 1 else root + 5, .4), (3.5, root + 7, .3)):
            s.put(b + at, .38 * bass(n, long * s.beat))
        for at in (0, 1.75, 2.5) if bar % 2 == 0 else (0, 2.5, 2.75):
            s.put(b + at, .5 * kick(), bus="drums")
            kicks.append(b + at)
        for at in (1, 3):
            s.put(b + at, .5 * snare(s.rng), pan=.05, send=.22, bus="drums")
        for i in range(8):
            s.put(b + i * .5, (.32 if i % 2 else .22) * hat(s.rng, .16 if i == 7 and bar % 4 == 3 else .06, 22 if i == 7 and bar % 4 == 3 else 70), pan=.25, bus="drums")
        if bar % 8 == 7:
            for i, v in enumerate((.18, .24, .3)):
                s.put(b + 3.25 + i * .25, v * snare(s.rng, .15), send=.2, bus="drums")
    for at, n, v in melody:
        s.put(at, .17 * v * mallet(n, 1.0, 3.8, .5), pan=.3 if int(at) % 2 else -.25, send=.6)
        s.put(at + .75, .05 * v * mallet(n, .8, 4.5, .3), pan=-.5, send=.5)
    s.finish(.115, kicks)


# Sunday Round: easy, sunny; I-vi-ii-V with colour, tune leaves space every other phrase
cruise("music_cruise_1", 92,
       [(64, 67, 71, 74), (60, 64, 67, 71), (60, 65, 69, 72), (59, 65, 69, 74), (64, 67, 71, 74), (62, 67, 69, 72), (60, 65, 69, 76), (59, 62, 65, 69)],
       [36, 33, 38, 31, 36, 33, 38, 31],
       [(2, 79, 1), (2.5, 83, .8), (3, 81, .9), (4.5, 79, .8), (6, 76, .9), (10, 76, .8), (10.5, 79, .9), (11, 81, 1), (12.5, 79, .7), (13, 76, .7),
        (18, 77, .8), (18.5, 81, .9), (19, 84, 1), (20.5, 83, .8), (21, 81, .8), (26, 79, .9), (27, 77, .8), (28.5, 74, .9),
        (34, 79, 1), (34.5, 83, .8), (35, 86, 1), (36.5, 83, .8), (38, 79, .8), (42, 84, .9), (43, 81, .8), (44.5, 79, .9), (46, 76, .7),
        (50, 77, .8), (50.5, 81, .9), (51, 88, 1), (52.5, 86, .8), (53, 84, .8), (58, 83, .9), (59, 81, .8), (60, 79, 1)], .12)
# Late Shift: a touch quicker and moodier
cruise("music_cruise_2", 104,
       [(60, 64, 67, 71), (59, 62, 66, 69), (57, 60, 64, 67), (55, 59, 62, 66), (60, 64, 67, 71), (59, 62, 66, 69), (62, 64, 67, 72), (57, 62, 66, 69)],
       [33, 35, 28, 31, 33, 35, 36, 38],
       [(1, 76, .8), (1.5, 79, .8), (2, 81, 1), (3.5, 79, .7), (4, 76, .8), (9, 78, .8), (9.5, 81, .8), (10, 83, 1), (12, 81, .7), (17, 76, .9), (18, 74, .8), (18.5, 71, .8), (20, 74, .9),
        (25, 74, .8), (25.5, 78, .8), (26, 79, 1), (28, 78, .7), (33, 83, .9), (34, 81, .8), (34.5, 79, .8), (36, 76, .8), (41, 78, .8), (42, 81, .9), (44, 86, 1), (45, 83, .7),
        (49, 88, .9), (50, 84, .8), (52, 79, .9), (57, 81, .8), (58, 78, .9), (60, 74, .8)], .08)


def chase():
    s = Song("music_chase", 148, 16)
    kicks = []
    line = [0, 0, 12, 0, 0, 10, 0, 12, 0, 0, 12, 0, 3, 0, 10, 7]
    for bar in range(16):
        b, root = bar * 4, (33, 33, 36, 31)[bar // 2 % 4]
        for i, n in enumerate(line):
            x = pluck(root + n, .2, 3) + .3 * bass(root + n, .2, 2)
            s.put(b + i * .25, (.4 if i % 4 == 0 else .3) * x)
        for at in (0, 1, 2, 3) if bar % 4 != 3 else (0, 1, 2, 2.75, 3, 3.5):
            s.put(b + at, .42 * kick(56, .2, .7), bus="drums")
            kicks.append(b + at)
        for at in (1, 3):
            s.put(b + at, .55 * snare(s.rng, .2, 200, 1.1), send=.18, bus="drums")
        for i in range(16):
            s.put(b + i * .25, (.34 if i % 4 == 2 else .17) * hat(s.rng, .05, 80), pan=.3 if i % 2 else -.3, bus="drums")
        minor = (57, 60, 64) if bar // 2 % 4 != 3 else (55, 59, 62)
        minor = (60, 64, 67) if bar // 2 % 4 == 2 else minor
        for at in (0, .75, 1.5) if bar % 2 == 0 else (0, .75, 1.5, 3, 3.5):
            for i, n in enumerate(minor):
                s.put(b + at, .2 * brass(n, .16), pan=-.4 + .4 * i, send=.5)
        if bar >= 8:
            for i, n in enumerate((69, 72, 76, 72, 81, 76, 72, 76)):
                s.put(b + i * .5, .2 * pluck(n + (0 if bar % 4 < 3 else -2), .3, 5), pan=.5 if i % 2 else -.5, send=.5)
    s.finish(.14, kicks, .35, 1.0)


chase()

with ThreadPoolExecutor(4) as pool:
    for line in pool.map(encode, jobs):
        print(line)
