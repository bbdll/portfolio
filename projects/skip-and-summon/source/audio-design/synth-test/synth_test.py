# Free local procedural test clips (numpy only). Original synthesis, no samples.
import wave, numpy as np
SR = 48000
rng = np.random.default_rng(7)

def env_exp(n, attack, decay):
    t = np.arange(n) / SR
    return np.clip(t / attack, 0, 1) * np.exp(-np.maximum(t - attack, 0) / decay)

def lowpass(x, cutoff):
    # one-pole lowpass
    a = np.exp(-2 * np.pi * cutoff / SR)
    y = np.empty_like(x); acc = 0.0
    for i, v in enumerate(x):
        acc = (1 - a) * v + a * acc; y[i] = acc
    return y

def write(name, x, peak_db=-3.0):
    x = x / max(np.max(np.abs(x)), 1e-9) * 10 ** (peak_db / 20)
    f = min(len(x), int(0.01 * SR)); x[-f:] *= np.linspace(1, 0, f)
    with wave.open(name, "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes((x * 32767).astype("<i2").tobytes())

# 1) Cute catch "plink": rising bubble chirp + small bell partials (0.45 s)
n = int(0.45 * SR); t = np.arange(n) / SR
f = 520 * (2.6 ** (t / 0.09)).clip(max=2.6)          # quick upward bubble sweep
ph = 2 * np.pi * np.cumsum(f) / SR
bubble = np.sin(ph) * env_exp(n, 0.003, 0.06)
bell = sum(a * np.sin(2 * np.pi * 1318.5 * r * t) * env_exp(n, 0.002, d)
           for r, a, d in [(1, 0.5, 0.18), (2.76, 0.18, 0.09), (5.4, 0.06, 0.05)])
write("test_cute_catch_plink.wav", bubble * 0.9 + bell * 0.7)

# 2) True-form reveal sting (2.6 s): toy-music-box note detunes, drops into a low growl,
#    with a reversed-swell inhale and a wet click. Horror-lite, no screams.
n = int(2.6 * SR); t = np.arange(n) / SR
# music-box note (cute) for first 0.35 s, pitch bending down after
bend = np.where(t < 0.35, 1.0, 2 ** (-(t - 0.35) * 1.1))
mb = sum(a * np.sin(2 * np.pi * np.cumsum(1046.5 * r * bend) / SR) for r, a in [(1, 1), (3.0, 0.25), (6.1, 0.08)])
mb *= env_exp(n, 0.002, 0.5)
# reverse swell: noise band rising into the drop at 0.9 s
noise = lowpass(rng.standard_normal(n), 1800) - lowpass(rng.standard_normal(n), 300)
swell = noise * np.clip((t - 0.3) / 0.6, 0, 1) ** 2 * (t < 0.9)
# growl: detuned saw-ish partials around 70 Hz with amplitude wobble 9 Hz, formant-ish band
growl = np.zeros(n)
g0 = 72 * 2 ** (-0.25 * np.clip((t - 0.9) / 1.5, 0, 1))
for det, a in [(-0.6, 0.6), (0, 1.0), (0.7, 0.5)]:
    ph = 2 * np.pi * np.cumsum(g0 * 2 ** (det / 12)) / SR
    growl += a * sum(np.sin(k * ph) / k for k in range(1, 9))
wob = 0.65 + 0.35 * np.sin(2 * np.pi * 9 * t)
genv = np.clip((t - 0.88) / 0.05, 0, 1) * np.exp(-np.maximum(t - 1.6, 0) / 0.45)
growl = np.tanh(growl * wob * genv * 1.6)
# wet click at the drop
click = lowpass(rng.standard_normal(n), 2500) * env_exp(n, 0.001, 0.02) * (np.abs(t - 0.9) < 0.2)
out = mb * 0.6 + swell * 1.2 + growl * 0.9 + click * 0.5
write("test_true_form_reveal_sting.wav", out)
print("ok")
