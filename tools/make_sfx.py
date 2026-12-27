#!/usr/bin/env python3
"""Sons das coisas: baixa pacotes CC0 do OpenGameArt e recorta em assets/audio/things/. O jogo NAO precisa deste script.
Uso: python3 tools/make_sfx.py [pasta_com_pacotes]   ("--feitos" refaz so os sintetizados)   Precisa de numpy, scipy e ffmpeg. Fontes em docs/creditos.md."""
import glob, os, subprocess, sys, tempfile, urllib.request, zipfile
import numpy as np
from scipy.io import wavfile
from scipy.signal import butter, sosfiltfilt

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "audio", "things")
CACHE = sys.argv[1] if len(sys.argv) > 1 else tempfile.mkdtemp(); SR = 44100
PACKS = ["RPGsounds_Kenney", "sfx_100_v2", "80-CC0-RPG-SFX_0", "water-splash-slime-sfx"]
# som do jogo: variacoes; cada variacao e uma soma de (arquivo, volume, atraso s, afinacao)
SOUNDS = {
    "door_open": [[("doorOpen_1", 1, 0, 1)], [("doorOpen_2", 1, 0, 1)]], "door_close": [[("doorClose_%d" % i, 1, 0, 1)] for i in (1, 2, 3, 4)],
    "drawer": [[("sfx100v2_wood_01", 1, 0, 1)], [("sfx100v2_wood_03", 1, 0, 1)]], "click": [[("sfx100v2_switch_01", 1, 0, 1)], [("sfx100v2_switch_02", 1, 0, 1)]],
    "take": [[("cloth%d" % i, 1, 0, 1)] for i in (2, 3, 4)], "place": [[("bookPlace%d" % i, 1, 0, 1)] for i in (1, 2, 3)], "page": [[("bookFlip1", 1, 0, 1)], [("bookFlip2", 1, 0, 1)]],
    "swing": [[("sfx100v2_air_03", 1, 0, 1)], [("sfx100v2_air_03", 1, 0, .85)]],
    "cut": [[("knifeSlice", .8, 0, 1), ("slime_%02d" % a, .9, .05, .9), ("cloth%d" % c, .7, .02, 1.25)] for a, c in ((1, 1), (4, 3), (8, 4))],
    "stab": [[("chop", .8, 0, .85), ("slime_%02d" % a, 1, .03, .75), ("cloth2", .5, 0, 1.1)] for a in (3, 9, 13)],
    "drip": [[("slime_12", 1, 0, 1.3)], [("bubble_02", 1, 0, 1.2)]],
    "thud": [[("dropLeather", 1, 0, .9)], [("sfx100v2_hit_03", .8, 0, .8)], [("sfx100v2_wood_hit_01", .7, 0, .8)]], "body": [[("dropLeather", 1, 0, .6), ("sfx100v2_hit_01", .6, .02, .6)], [("dropLeather", 1, 0, .5), ("sfx100v2_hit_02", .5, .02, .6)]],
    "bounce": [[("wood_02", 1, 0, .7)], [("sfx100v2_hit_03", .8, 0, 1.2)]], "clink": [[("sfx100v2_glass_04", 1, 0, 1)], [("sfx100v2_metal_03", .8, 0, 1)], [("sfx100v2_metal_06", .8, 0, 1)]],
    "bite": [[("item_wood_02", .8, 0, 1.4), ("slime_12", .5, .06, 1)], [("wood_01", .8, 0, 1.5), ("slime_06", .4, .06, 1.2)]], "gulp": [[("bubble_01", 1, 0, .8), ("bubble_02", .8, .5, .85)]],
    "pour": [[("splash_12", .8, 0, 1)], [("splash_13", .8, 0, 1)]], "water": [[("loop_water_01", .7, 0, 1)]], "pot": [[("metalPot2", 1, 0, 1)], [("metalPot3", 1, 0, 1)]],
    "sweep": [[("cloth1", 1, 0, .8)], [("clothBelt", 1, 0, .8)], [("clothBelt2", 1, 0, .75)]], "chair": [[("sfx100v2_wood_02", 1, 0, .9)], [("sfx100v2_wood_04", 1, 0, .8)]],
    "footstep": [[("footstep%02d" % i, 1, 0, .95)] for i in range(10)], "wings": [[("cloth4", 1, 0, 1.5), ("cloth4", .8, .13, 1.6), ("cloth2", .7, .26, 1.6)]],
}


def packs():
    for p in PACKS:
        d = os.path.join(CACHE, p)
        if os.path.isdir(d): continue
        z = d + ".zip"
        if not os.path.exists(z):
            r = urllib.request.Request("https://opengameart.org/sites/default/files/%s.zip" % p, headers={"User-Agent": "Mozilla/5.0"}); open(z, "wb").write(urllib.request.urlopen(r).read())
        os.makedirs(d); zipfile.ZipFile(z).extractall(d)
    return {os.path.basename(f)[:-4]: f for p in PACKS for f in glob.glob(os.path.join(CACHE, p, "**", "*.ogg"), recursive=True)}


def shutter():
    """Polaroid: o estalo do obturador e o motor que cospe a foto. Feito aqui, sem gravacao."""
    g = np.random.default_rng(9); n = int(SR * 1.15); t = np.arange(n) / SR; y = np.zeros(n)
    for at, vol in ((0, 1), (.045, .7)): y += vol * g.normal(size=n) * np.exp(-np.clip(t - at, 0, None) * 160) * (t >= at)
    m = np.clip((t - .12) / .04, 0, 1) * np.clip((1.05 - t) / .08, 0, 1); f = 2 * np.pi * np.cumsum(118 + 14 * np.clip((t - .12) * 5, 0, 1)) / SR
    y += m * .3 * (np.sign(np.sin(f)) * .5 + np.sin(f * 5.02) * .3 + g.normal(size=n) * .35)
    y = sosfiltfilt(butter(2, [160, 5200], "band", fs=SR, output="sos"), y); wavfile.write(os.path.join(OUT, "shutter_0.wav"), SR, (y / abs(y).max() * .7 * 32767).astype("<i2"))


def save(name, y, top=5200, loop=False):
    y = sosfiltfilt(butter(2, [90, top], "band", fs=SR, output="sos"), y); n = 400; y[-n:] *= 1 if loop else np.linspace(1, 0, n); wavfile.write(os.path.join(OUT, name + "_0.wav"), SR, (y / abs(y).max() * .7 * 32767).astype("<i2"))


def made():
    """Sino, apito, caixa de musica, giz e atadura: sintetizados aqui, sem gravacao."""
    g = np.random.default_rng(21); tm = lambda s: np.arange(int(SR * s)) / SR
    t = tm(2.6); save("bell", sum(a * np.sin(2 * np.pi * 1180 * k * t + k) * np.exp(-t * d) for k, a, d in ((1, 1, 1.9), (2.01, .5, 3), (2.74, .45, 4), (4.1, .25, 7), (5.4, .15, 11))) * np.clip(t * 900, 0, 1), 9000)
    t = tm(.75); w = 1 + .035 * np.sign(np.sin(2 * np.pi * 31 * t)); save("whistle", (np.sin(2 * np.pi * np.cumsum(2350 * w) / SR) + .25 * g.normal(size=len(t))) * np.clip(t / .03, 0, 1) * np.clip((.75 - t) / .12, 0, 1) * (.75 + .25 * np.sin(2 * np.pi * 31 * t)), 6000)
    t = tm(.32); save("chalk", g.normal(size=len(t)) * (.6 + .4 * np.sin(2 * np.pi * 47 * t)) * np.sin(np.pi * t / .32), 4200)
    t = tm(.9); save("wrap", g.normal(size=len(t)) * sum(np.exp(-((t - c) / .07) ** 2) for c in (.15, .42, .7)), 2600)
    # caixa de musica: os primeiros compassos do Preludio em do maior de Bach (BWV 846), nota por nota
    bars = ["C4 E4 G4 C5 E5", "C4 D4 A4 D5 F5", "B3 D4 G4 D5 F5", "C4 E4 G4 C5 E5", "C4 E4 A4 E5 A5", "C4 D4 F#4 A4 D5", "B3 D4 G4 D5 G5", "B3 C4 E4 G4 C5"]; step = .24; y = np.zeros(int(SR * (step * 16 * len(bars)))); name = "C C# D D# E F F# G G# A A# B".split()
    for b, bar in enumerate(bars):
        n = bar.split(); seq = [n[i] for i in (0, 1, 2, 3, 4, 2, 3, 4)] * 2
        for i, k in enumerate(seq):
            f = 440 * 2 ** ((name.index(k[:-1]) + 12 * (int(k[-1]) + 2) - 57) / 12); t = tm(1.6); v = (np.sin(2 * np.pi * f * t) * np.exp(-t * 3.4) + .35 * np.sin(2 * np.pi * f * 3.98 * t) * np.exp(-t * 11)) * np.clip(t * 700, 0, 1) * (.8 + .2 * (i % 4 == 0))
            at = int(SR * step * (b * 16 + i)) + int(g.normal(0, .004) * SR); y[np.arange(at, at + len(v)) % len(y)] += v  # a cauda da a volta: o laco nao tem emenda
    wavfile.write(os.path.join(OUT, "music_box_0.wav"), SR, (y / abs(y).max() * .6 * 32767).astype("<i2"))


def street():
    """Tiro, gatilho em falso, recarga, motor, buzina, batida e freada: tambem sintetizados."""
    g = np.random.default_rng(33); tm = lambda s: np.arange(int(SR * s)) / SR
    t = tm(1.5); n = g.normal(size=len(t)); low = sosfiltfilt(butter(2, 420, "low", fs=SR, output="sos"), g.normal(size=len(t)))
    save("shot", n * np.exp(-t * 60) * 1.4 + low * np.exp(-t * 7) * 5 + n * np.exp(-t * 5) * .06 + np.sin(2 * np.pi * 70 * t * np.exp(-t * 3)) * np.exp(-t * 14), 7000)
    tick = lambda t, c, f, d: np.sin(2 * np.pi * f * (t - c)) * np.exp(-np.clip(t - c, 0, None) * d) * (t >= c)
    t = tm(.16); save("dry", tick(t, .01, 2600, 90) + .5 * g.normal(size=len(t)) * np.exp(-t * 160), 7000)
    t = tm(1.35); save("reload", sum(tick(t, c, f, 60) + .3 * g.normal(size=len(t)) * np.exp(-np.clip(t - c, 0, None) * 110) * (t >= c) for c, f in ((.02, 1700), (.4, 2500), (.55, 2300), (.7, 2600), (.85, 2400), (1.2, 1300))), 6500)
    t = tm(2.0); y = sum(a * np.sin(2 * np.pi * 34 * k * t + 1.7 * k) for k, a in ((1, .7), (2, 1), (3, .5), (4, .42), (6, .2), (8, .12))) * (1 + .16 * np.sin(2 * np.pi * 17 * t)); y += .12 * np.interp(t, np.linspace(0, 2, 4001), np.r_[(q := g.normal(size=4000)), q[0]]); save("engine", y, 1500, True)
    t = tm(.55); save("horn", sum(np.sign(np.sin(2 * np.pi * f * t)) for f in (349, 440)) * np.clip(t / .02, 0, 1) * np.clip((.55 - t) / .08, 0, 1), 2600)
    t = tm(.9); save("crash", sosfiltfilt(butter(2, 900, "low", fs=SR, output="sos"), g.normal(size=len(t))) * np.exp(-t * 9) * 3 + g.normal(size=len(t)) * np.exp(-t * 16) * .8 + sum(tick(t, c, f, 14) * .3 for c, f in ((.02, 610), (.07, 930), (.16, 1370))), 5200)
    t = tm(.8); save("skid", sosfiltfilt(butter(2, [900, 1900], "band", fs=SR, output="sos"), g.normal(size=len(t))) * np.sin(np.pi * t / .8) + .25 * np.sin(2 * np.pi * (1150 - 180 * t) * t) * np.sin(np.pi * t / .8), 4000)


def main():
    if CACHE == "--rua":
        street(); return
    if CACHE == "--feitos":
        shutter(); made(); return
    files = packs(); os.makedirs(OUT, exist_ok=True); g = np.random.default_rng(4)
    def load(n, pitch):
        x = np.frombuffer(subprocess.run(["ffmpeg", "-v", "error", "-i", files[n], "-ac", "1", "-ar", str(SR), "-f", "f32le", "-"], capture_output=True).stdout, "f4").astype(float)
        return np.interp(np.arange(0, len(x) - 1, pitch), np.arange(len(x)), x)
    for name, variants in SOUNDS.items():
        for i, parts in enumerate(variants):
            y = np.zeros(1)
            for f, vol, late, pitch in parts:
                x = load(f, pitch); x = x / (abs(x).max() + 1e-9) * vol; a = int(late * SR); y = np.pad(y, (0, max(0, a + len(x) - len(y)))); y[a:a + len(x)] += x
            y = sosfiltfilt(butter(2, 9000, "low", fs=SR, output="sos"), y); n = min(400, len(y) // 5); y[-n:] *= np.linspace(1, 0, n)
            wavfile.write(os.path.join(OUT, "%s_%d.wav" % (name, i)), SR, (y / abs(y).max() * .7 * 32767).astype("<i2"))
    # vento da rua: ruido lento, feito aqui
    n = SR * 9; w = sosfiltfilt(butter(2, [180, 900], "band", fs=SR, output="sos"), g.normal(size=n + SR)); t = np.arange(n + SR) / SR; w *= .55 + .45 * np.sin(2 * np.pi * t / 4.5) * np.sin(2 * np.pi * t / 9 + 1)
    f = np.linspace(0, 1, SR); w[:SR] = w[:SR] * f + w[-SR:] * (1 - f); w = w[:-SR]; wavfile.write(os.path.join(OUT, "wind_0.wav"), SR, (w / abs(w).max() * .5 * 32767).astype("<i2"))
    shutter(); made(); street()
    print(len(os.listdir(OUT)), "arquivos")


main()
