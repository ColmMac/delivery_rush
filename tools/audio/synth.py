"""Original sound effects, synthesised from scratch:  python tools/audio/synth.py  (needs numpy)
Looped files are built from whole periods or circular noise, so they repeat without a click."""
import os, wave
import numpy as np

SR = 44100
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../assets/audio")
os.makedirs(OUT, exist_ok=True)
rng = np.random.default_rng(4)


def save(name, x, peak=0.8):
    x = x / np.max(np.abs(x)) * peak
    with wave.open(f"{OUT}/{name}.wav", "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes((x * 32767).astype("<i2").tobytes())
    print(name, f"{len(x) / SR:.2f}s")


def t(sec):
    return np.arange(int(SR * sec)) / SR


def noise_loop(sec, lo, hi, tilt=0.0):
    """Band-limited noise that is periodic over its own length."""
    n = int(SR * sec)
    f = np.fft.rfftfreq(n, 1 / SR)
    mag = np.where((f > lo) & (f < hi), (np.maximum(f, 1) / lo) ** -tilt, 0)
    return np.fft.irfft(mag * np.exp(2j * np.pi * rng.random(len(f))), n)


def note(freq, sec, decay, bright=0.3):
    x = t(sec)
    return sum(a * np.sin(2 * np.pi * freq * k * x) * np.exp(-x * decay * k) for k, a in ((1, 1), (2, bright), (3, bright * .5), (4.02, bright * .2)))


def seq(notes, gap, tail, decay=6, bright=0.3):
    out = np.zeros(int(SR * (gap * len(notes) + tail)))
    for i, f in enumerate(notes):
        n = note(f, tail, decay, bright)
        a = int(i * gap * SR)
        out[a:a + len(n)] += n
    out[:60] *= np.linspace(0, 1, 60)
    return out * np.minimum(1, np.linspace(40, 0, len(out)))


# engine: four-stroke firing pulses at 55 Hz with a little per-cylinder unevenness; 1 s = 55 whole periods
x = t(1.0)
base = sum(a * np.sin(2 * np.pi * 27.5 * k * x + p) for k, a, p in ((2, 1, 0), (4, .7, .6), (6, .45, 1.1), (1, .35, .3), (3, .25, 2), (8, .25, .4), (12, .12, 1), (5, .15, .2)) if (27.5 * k) % 1 in (0, .5) and k % 2 == 0)
sub = 0.3 * np.sin(2 * np.pi * 28 * x) + 0.15 * np.sin(2 * np.pi * 84 * x)
n = noise_loop(1.0, 90, 1400, 0.6)
save("engine_loop", np.tanh(1.8 * (base + sub)) + 0.18 * n / n.std() * (0.6 + 0.4 * np.sin(2 * np.pi * 55 * x)), 0.7)
growl = np.tanh(3 * sum(np.sin(2 * np.pi * 55 * k * x + k) / k for k in range(1, 12)))
n = noise_loop(1.0, 400, 3500, 0.5)
save("accelerate_loop", growl + 0.35 * n / n.std(), 0.7)
n = noise_loop(1.0, 700, 2600, 0.2)
save("skid_loop", n / n.std() * (1 + 0.25 * np.sin(2 * np.pi * 31 * x)) + 0.8 * np.sin(2 * np.pi * 1130 * x + 2 * np.sin(2 * np.pi * 7 * x)), 0.6)

# city: distant traffic wash, two passing cars and a few birds over 16 s
L = 16.0
x = t(L)
bed = noise_loop(L, 60, 500, 1.0)
city = bed / bed.std() * (0.8 + 0.2 * np.sin(2 * np.pi * x / L * 3))
for at in (4.5, 11.5):
    n = noise_loop(L, 150, 1200, 0.6)
    city += 1.1 * n / n.std() * np.exp(-((x - at) / 1.1) ** 2)
for at, f0 in ((2.0, 3400), (2.25, 3700), (2.5, 3300), (8.1, 2900), (8.3, 3200), (13.4, 3600), (13.6, 3900)):
    a = x - at
    city += np.where((a > 0) & (a < .16), 0.35 * np.sin(2 * np.pi * (f0 * a + 2500 * a * a)) * np.sin(np.pi * np.clip(a / .16, 0, 1)), 0)
save("city_ambience", city, 0.5)

n = noise_loop(4.0, 500, 9000, 0.35)
save("rain_loop", n / n.std() + 0.5 * noise_loop(4.0, 120, 600, 0.5) / noise_loop(4.0, 120, 600, 0.5).std(), 0.5)

save("pickup", seq([659.3, 987.8], 0.09, 0.45, 7))
save("complete", seq([523.3, 659.3, 784.0, 1046.5], 0.1, 0.9, 4, 0.4))
save("late", seq([392.0, 311.1], 0.16, 0.6, 5, 0.5))
save("purchase", seq([1318.5, 1760.0, 2093.0], 0.06, 0.6, 8, 0.5))
save("notify", seq([880.0, 1174.7], 0.07, 0.35, 9))
x = t(0.05)
save("click", np.sin(2 * np.pi * 1500 * x) * np.exp(-x * 130) + 0.3 * rng.standard_normal(len(x)) * np.exp(-x * 400), 0.5)
save("tick", np.sin(2 * np.pi * 2100 * x) * np.exp(-x * 160), 0.5)
