#!/usr/bin/env python3
"""Baixa gravacoes CC0 do Freesound e recorta os sons do corpo em assets/audio/body/. O jogo NAO precisa deste script.
Precisa de numpy, scipy e ffmpeg. Fontes e licencas em docs/creditos.md."""
import os, subprocess, sys, tempfile, urllib.request
import numpy as np
from scipy.io import wavfile
from scipy.signal import butter, sosfiltfilt

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "audio", "body")
CACHE = sys.argv[1] if len(sys.argv) > 1 else tempfile.mkdtemp()
SR = 44100
SRC = {"calm": "471/471080_3248005", "pant": "514/514224_5632650", "gasp": "831/831389_3248005", "heart": "249/249716_1432235",
       "gulp_a": "189/189566_3527874", "gulp_b": "368/368711_5632532", "gulp_c": "150/150442_1480854", "walk": "459/459964_6253486", "run": "418/418545_8333239"}


def load(k, lo=0):
    n = SRC[k].split("/")[1].split("_")[0] + ".mp3"
    p = os.path.join(CACHE, n)
    if not os.path.exists(p):
        r = urllib.request.Request("https://cdn.freesound.org/previews/%s-hq.mp3" % SRC[k], headers={"User-Agent": "Mozilla/5.0"})
        open(p, "wb").write(urllib.request.urlopen(r).read())
    x = np.frombuffer(subprocess.run(["ffmpeg", "-v", "error", "-i", p, "-ac", "1", "-ar", str(SR), "-f", "f32le", "-"], capture_output=True).stdout, "f4").astype(float)
    return sosfiltfilt(butter(2, lo, "high", fs=SR, output="sos"), x) if lo else x


def envelope(x, ms=25):
    n = int(SR * ms / 1000)
    return np.sqrt(np.convolve(x * x, np.ones(n) / n, "same"))


def cut(x, a, b, fin=.02, fout=.08):
    y = x[int(max(0, a) * SR):int(b * SR)].copy()
    i, o = min(int(fin * SR), len(y) // 4), min(int(fout * SR), len(y) // 3)
    y[:i] *= np.linspace(0, 1, i) ** 2
    y[-o:] *= np.linspace(1, 0, o) ** 2
    return y


def between_valleys(x, peaks, reach=.7, drop=.06):
    """Recorta em volta de cada pico ate o som cair para `drop` do pico ou ate o vale mais fundo antes do vizinho."""
    e = envelope(x, 60)
    out = []
    for p in peaks:
        c = int(p * SR); w = int(.12 * SR); c = max(0, c - w) + int(np.argmax(e[max(0, c - w):c + w]))
        lim = e[c] * drop
        ends = []
        for d in (-1, 1):
            seg = e[c:c + int(reach * SR)] if d > 0 else e[max(0, c - int(reach * SR)):c][::-1]
            below = np.nonzero(seg < lim)[0]
            up = np.nonzero(seg > np.minimum.accumulate(seg) * 1.6 + lim * .2)[0]  # comecou outro som
            k = min(below[0] if len(below) else len(seg) - 1, int(np.argmin(seg[:up[0]])) if len(up) else len(seg) - 1)
            ends.append(c + d * k)
        out.append((ends[0] / SR, ends[1] / SR))
    return out


def save(name, y, rms=None, peak=None):
    g = rms / envelope(y, 60).max() if rms else peak / abs(y).max()
    y = y * g
    y = y * min(1, .95 / abs(y).max())
    wavfile.write(os.path.join(OUT, name + ".wav"), SR, (y * 32767).astype("<i2"))
    print("%-10s %.2fs  rms max %.3f pico %.2f" % (name, len(y) / SR, envelope(y, 60).max(), abs(y).max()))


def bank(prefix, x, peaks, **k):
    for i, (a, b) in enumerate(between_valleys(x, peaks)):
        save("%s_%d" % (prefix, i), cut(x, a, b), **k)


def main():
    os.makedirs(OUT, exist_ok=True)
    x = load("calm", 90)
    pairs = [(.2, 1.5, 0), (2.1, 3.0, 1), (4.05, 5.6, 0), (6.2, 7.65, 1), (8.6, 10.0, 0), (10.75, 11.6, 1), (12.2, 13.6, 0), (14.3, 15.9, 1), (17.0, 18.4, 0), (18.7, 19.8, 1)]
    for i, (a, b, ex) in enumerate(pairs):
        save("%s_%d" % ("exhale" if ex else "inhale", i // 2), cut(x, a, b, .06, .15), rms=.10 if ex else .075)
    x = load("pant", 120)
    bank("pant_out", x, [5.45, 6.75, 7.95, 9.1, 10.35, 11.45], rms=.16)
    bank("pant_in", x, [4.95, 6.2, 7.5, 8.65, 9.85, 11.0], rms=.075)
    x = load("gasp", 120)
    bank("gasp_out", x, [4.42, 4.87, 5.55, 6.18, 6.95], rms=.2)
    bank("gasp_in", x, [4.65, 5.18, 5.86, 6.55], rms=.11)
    x = load("heart")
    # a gravacao e muito lenta: aproxima os dois sons para caber no pulso acelerado
    lub, dub = cut(x, 2.52, 2.86, .004, .1), cut(x, 3.02, 3.2, .004, .05)
    y = np.zeros(int(.5 * SR)); y[:len(lub)] += lub; s = int(.29 * SR); y[s:s + len(dub)] += dub
    save("heart", y, peak=.8)
    for i, k in enumerate(("gulp_a", "gulp_b", "gulp_c")):
        x = load(k, 60); c = np.argmax(envelope(x)) / SR
        save("swallow_%d" % i, cut(x, c - .22, min(c + .4, len(x) / SR), .03, .1), rms=.1)
    for k, name, peaks in (("walk", "step", [1.25, 3.35, 7.9, 9.0, 11.8, 12.7, 15.05, 16.05]), ("run", "run_step", [2.25, 2.78, 3.35, 3.88, 5.0, 5.55, 6.38, 7.2, 8.3, 9.9])):
        x = load(k, 50); e = envelope(x, 8)
        for i, p in enumerate(peaks):
            w = e[int((p - .1) * SR):int((p + .1) * SR)]
            on = p - .1 + np.nonzero(w > w.max() * .2)[0][0] / SR
            save("%s_%d" % (name, i), cut(x, on - .012, on + .22, .004, .1), rms=.12)


main()
