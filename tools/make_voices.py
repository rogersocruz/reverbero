#!/usr/bin/env python3
"""Sintetiza os murmurios dos moradores: silabas de boca quase fechada, sem palavra. -> assets/audio/voice/{m,f}_N.wav
Fonte glotal + tres formantes que deslizam de uma consoante nasal a uma vogal. O jogo NAO precisa deste script. Precisa de numpy e scipy."""
import os, wave
import numpy as np
from scipy.signal import butter, sosfilt

SR = 32000; OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "audio", "voice")
NASAL = (260, 1100, 2300)
VOWELS = [(620, 1180, 2500), (480, 1550, 2500), (440, 900, 2400), (340, 1900, 2650), (350, 780, 2300), (560, 1350, 2450), (420, 1250, 2350), (520, 1050, 2400)]


def resonate(x, f, bw):
    """Ressonador de dois polos com frequencia variavel."""
    r = np.exp(-np.pi * bw / SR); c = 2 * r * np.cos(2 * np.pi * f / SR); y = np.zeros(len(x)); a = b = 0.
    for i in range(len(x)):
        v = x[i] * (1 - r) + c[i] * a - r * r * b; y[i] = v; b, a = a, v
    return y


def syllable(k, woman, g):
    T = g.uniform(.17, .27); n = int(T * SR); t = np.arange(n) / SR; u = t / T; base = g.uniform(185, 215) if woman else g.uniform(98, 118)
    f0 = base * (1 + g.uniform(-.07, .05) * u + .06 * np.sin(np.pi * u)) * (1 + .008 * np.cumsum(g.normal(size=n)) / np.sqrt(n)); p = np.cumsum(f0) / SR; q = p % 1
    src = np.where(q < .6, .5 - .5 * np.cos(np.pi * np.minimum(q / .45, 1)), 0) * np.where(q < .45, 1, np.clip(1 - (q - .45) / .15, 0, 1)); src = np.diff(src, prepend=0) * 14  # pulso de Rosenberg, derivado
    src += g.normal(size=n) * .035 * (.4 + src.clip(0, 1)); scale = 1.16 if woman else 1.; v = VOWELS[k % len(VOWELS)]
    s = np.clip((u - .12) / .3, 0, 1); s = s * s * (3 - 2 * s) * (1 - .5 * np.clip((u - .7) / .3, 0, 1)); y = 0
    for i, (a, b, bw, gain) in enumerate(zip(NASAL, v, (90, 130, 190), (1, .5, .16))): y = y + gain * resonate(src, (a + (b - a) * s) * scale, bw + 0.)
    env = np.minimum(1, u / .14) * np.minimum(1, (1 - u) / .35); y = sosfilt(butter(2, 2600 if woman else 2100, "low", fs=SR, output="sos"), y) * env * (.55 + .45 * s)
    return y / abs(y).max() * .7


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True); g = np.random.default_rng(11)
    for kind in "mf":
        for k in range(12):
            y = syllable(k, kind == "f", g)
            with wave.open(os.path.join(OUT, "%s_%d.wav" % (kind, k)), "wb") as w: w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes((y * 32767).astype("<i2").tobytes())
