"""Synthesises the placeholder sound effects. Run: python3 tools/make_sounds.py (needs numpy)"""
import numpy as np, wave, os
OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "assets", "sounds"); os.makedirs(OUT, exist_ok=True)
R = 22050; rng = np.random.default_rng(1)
def t(d): return np.arange(int(R * d)) / R
def sweep(a, b, d): x = t(d); return np.sin(2 * np.pi * np.cumsum(a * (b / a) ** (x / d)) / R)
def noise(d, k=1): return np.convolve(rng.uniform(-1, 1, int(R * d)), np.ones(k) / k, "same") * k ** .5
def env(x, p): return x * np.exp(-p * np.arange(len(x)) / R) * np.minimum(1, np.arange(len(x)) / 60)
def save(n, x, vol=.7):
    x = x / np.abs(x).max() * vol
    with wave.open(f"{OUT}/{n}.wav", "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(R); w.writeframes((x * 32767).astype("<i2").tobytes())
save("tick", env(sweep(900, 1100, .05), 60), .25)
save("shot", env(noise(.35, 3), 14) + env(sweep(240, 45, .35), 9))
save("death", env(np.tanh(4 * sweep(190, 38, .8)) * (1 + .5 * np.sin(2 * np.pi * 27 * t(.8))) + .5 * noise(.8, 8), 4))
save("growl", env(np.tanh(3 * sweep(75, 48, .9)) * (1 + .8 * np.sin(2 * np.pi * 21 * t(.9))) + .3 * noise(.9, 12), 3), .5)
save("hurt", env(np.tanh(3 * sweep(160, 70, .35)) + noise(.35, 6), 9))
save("wrong", env(np.sign(sweep(150, 110, .22)), 10), .25)
save("pickup", np.concatenate([env(sweep(f, f, .11), 9) for f in (523, 659, 784, 1047)]), .4)
save("bolt", env(noise(.6, 5) * np.linspace(.3, 1, int(R * .6)), 5) + env(sweep(700, 180, .6), 6) * .5, .5)
save("boom", env(noise(.9, 14), 6) + env(np.tanh(3 * sweep(110, 28, .9)), 5), .8)
noise(.09)                       # keeps the dice, and so every sound below, as they were
save("rise", env(noise(1.2, 30) * (1 + np.sin(2 * np.pi * 13 * t(1.2))), 2.2) + .4 * env(sweep(40, 90, 1.2), 2), .5)
save("ding", env(sweep(880, 880, .9), 5) + np.concatenate([np.zeros(int(R * .25)), env(sweep(698, 698, .9), 5)])[:int(R * .9)], .35)
save("clock", env(sweep(1900, 1500, .03), 120), .3)
save("heart", np.concatenate([env(sweep(70, 42, .16), 18), np.zeros(int(R * .06)), env(sweep(60, 38, .22), 15) * .7]), .75)
save("unlock", np.concatenate([env(noise(.07, 2), 50), env(sweep(180, 90, .1), 30), env(sweep(330, 660, .45), 5)]), .5)
save("chest", np.concatenate([env(noise(.12, 6), 25) * .6] + [env(sweep(f, f, .1) + .5 * sweep(2 * f, 2 * f, .1), 7) for f in (392, 494, 587, 784, 988)]), .45)
th = noise(2.6, 40) + .5 * noise(2.6, 9) * np.exp(-6 * t(2.6))
save("thunder", th * np.exp(-1.6 * t(2.6)) * (1 + .7 * np.sin(2 * np.pi * 3.1 * t(2.6))) * np.minimum(1, t(2.6) * 60), .7)
save("sizzle", env(noise(.4, 1), 7), .3)
save("fail", np.concatenate([env(np.sign(sweep(f, f * .97, .22)), 7) for f in (220, 185, 147)]), .35)
# Jump scare: a shriek of clashing voices over a thump, cut short.
d = 1.1; wob = 1 + .5 * np.sin(2 * np.pi * 33 * t(d))
save("shriek", (sum(np.tanh(4 * sweep(f, f * .72, d)) for f in (930, 987, 1390, 1475)) * wob + 2 * noise(d, 2)) * np.exp(-3.2 * t(d)) * np.minimum(1, t(d) * 200) + 5 * env(sweep(95, 30, d), 5), .8)
save("horn", np.concatenate([env(np.tanh(3 * (sweep(f, f, d) + .6 * sweep(f * 1.5, f * 1.5, d))), 2.5) for f, d in ((147, .25), (147, .25), (196, .7))]), .5)
# Paper: a soft rush of air that ends in a small slap; and a leather cover landing.
d = .26; x = t(d); air = noise(d, 2) - .6 * noise(d, 7)
save("page", air * np.sin(np.pi * np.minimum(1, x / .2)) ** 2 * (1 + .5 * np.sin(2 * np.pi * 38 * x)) + np.pad(env(noise(.08, 4), 60) * 1.2, (int(R * .17), len(x)))[:len(x)], .3)
save("book", np.concatenate([env(noise(.16, 18), 9) * .5, env(noise(.3, 9), 22) + env(sweep(130, 55, .3), 20)]), .45)
# Footsteps: a dull pat with no click at the front. "tread" is a heavier one, for everybody else.
def pat(d, k, low, slow, fall):
    x = t(d); return (noise(d, k) + .5 * np.convolve(noise(d, k), np.ones(k) / k, "same") + low * sweep(82, 48, d)) * np.minimum(1, x / slow) ** 2 * np.exp(-fall * x) * np.minimum(1, (d - x) / .02)
save("step", pat(.16, 34, .5, .014, 30), .1)
save("tread", pat(.24, 40, 1.0, .012, 20), .5)
