"""Chuva, trovao, agua, vidro, madeira e coisas moles: sintetizados aqui, so com a biblioteca padrao. Escreve em assets/audio/things/."""
import array, math, os, random, wave
SR = 22050
OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "assets", "audio", "things")
R = random.Random(77)
noise = lambda n: [R.gauss(0, 1) for _ in range(n)]


def low(x, hz):
    a = 1 - math.exp(-2 * math.pi * hz / SR); y = 0.0; out = []
    for v in x: y += a * (v - y); out.append(y)
    return out


def high(x, hz): return [a - b for a, b in zip(x, low(x, hz))]


def band(x, lo, hi): return high(low(low(x, hi), hi), lo)


def save(name, y, vol=.7, tail=400):
    top = max(map(abs, y)) or 1; n = len(y); f = min(tail, n // 4)
    a = array.array("h", (int(v / top * vol * 32767 * (min(1, (n - i) / f) if f else 1)) for i, v in enumerate(y)))
    with wave.open(os.path.join(OUT, name + ".wav"), "wb") as w: w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes(a.tobytes())


def ring(y, at, f, d, a):
    i0 = int(at * SR)
    for i in range(i0, min(len(y), i0 + int(5 / d * SR))): t = (i - i0) / SR; y[i] += a * math.sin(2 * math.pi * f * t) * math.exp(-t * d)


def rain():
    n = SR * 6; m = SR // 2; y = band(noise(n + m), 700, 6000); b = low(noise(n + m), 500); y = [.5 * a + .5 * c for a, c in zip(y, b)]
    for _ in range(1500): ring(y, R.uniform(0, 6.3), R.uniform(900, 3800), R.uniform(150, 420), R.uniform(.2, 1.1))
    for i in range(m): k = i / m; y[i] = y[i] * k + y[n + i] * (1 - k)  # a ponta encaixa no comeco
    save("rain_0", y[:n], .5, 0)


def thunder(k):
    n = int(SR * 4.5); y = low(low(noise(n), 160), 160); c = band(noise(n), 200, 1800); bumps = [(R.uniform(0, 1.8), R.uniform(.3, 1)) for _ in range(6)] + [(.03, 1.3)]
    save("thunder_%d" % k, [(a * 6 * sum(g * math.exp(-max(0, i / SR - s) * 1.5) * (i / SR >= s) for s, g in bumps) + v * .5 * math.exp(-i / SR * 6)) for i, (a, v) in enumerate(zip(y, c))], .8, 4000)


def splash(k):
    n = int(SR * .9); y = [v * (math.exp(-i / SR * 7) * min(1, i / 200)) for i, v in enumerate(band(noise(n), 350, 3600))]
    for _ in range(22): f = R.uniform(380, 1300); ring(y, R.uniform(.04, .6), f, R.uniform(28, 60), R.uniform(.05, .22))
    save("splash_%d" % k, y)


def wade(k):
    n = int(SR * .5); save("wade_%d" % k, [v * math.sin(math.pi * i / n) ** 2 for i, v in enumerate(band(noise(n), 300 + 80 * k, 2000 + 300 * k))], .6)


def glass(k):
    n = int(SR * 1.1); y = [v * math.exp(-i / SR * 42) * 1.3 for i, v in enumerate(high(noise(n), 2200))]
    for _ in range(46): ring(y, min(.8, R.expovariate(7)), R.uniform(2300, 8200), R.uniform(16, 60), R.uniform(.08, .5))
    save("glass_%d" % k, y)


def crack(k):
    n = int(SR * .45); y = [0.0] * n
    for s, a in [(0, 1.2)] + [(R.uniform(.01, .2), R.uniform(.2, .8)) for _ in range(6)]:
        i0 = int(s * SR); b = band(noise(1800), 350, 2600)
        for i, v in enumerate(b):
            if i0 + i < n: y[i0 + i] += v * a * math.exp(-i / SR * 70)
        ring(y, s, R.uniform(210, 520), 45, a * .5)
    save("crack_%d" % k, y)


def splat(k):
    n = int(SR * .4); save("splat_%d" % k, [v * (math.exp(-i / SR * 16) + .5 * math.exp(-((i / SR - .13) / .03) ** 2)) for i, v in enumerate(low(low(noise(n), 900 + 200 * k), 1200))])


def hiss():
    n = int(SR * 1.8); save("hiss_0", [v * math.exp(-i / SR * 1.7) * min(1, i / 300) for i, v in enumerate(high(noise(n), 2500))], .5)


def sniff(k):
    n = int(SR * .55); save("sniff_%d" % k, [v * min(1, i / (n * .55)) ** 1.5 * (1 if i < n * .8 else max(0, 1 - (i - n * .8) / (n * .2))) for i, v in enumerate(band(noise(n), 900 + 250 * k, 5200))], .55)


def puff():
    n = int(SR * 1.7); y = [0.0] * n; b = band(noise(n), 300, 2600)
    for s in (.02, .14): ring(y, s, 3100, 260, 1.6)
    for i in range(n): t = i / SR; y[i] += b[i] * (.5 * math.exp(-((t - .5) / .16) ** 2) + .8 * math.exp(-((t - 1.2) / .22) ** 2))
    save("puff_0", y, .5)


def fire():
    n = SR * 5; m = SR // 2; y = low(noise(n + m), 420); c = [0.0] * (n + m)
    y = [a * (1 + .35 * math.sin(i / SR * 5.1) * math.sin(i / SR * 1.7 + 1)) for i, a in enumerate(y)]
    for _ in range(170): ring(c, R.uniform(0, 5.3), R.uniform(700, 3600), R.uniform(180, 700), R.uniform(.15, .9) * (R.random() ** 2))
    y = [a + b for a, b in zip(y, c)]
    for i in range(m): k = i / m; y[i] = y[i] * k + y[n + i] * (1 - k)
    save("fire_0", y[:n], .6, 0)


def ignite():
    n = int(SR * 1.3); a = low(noise(n), 700)
    save("ignite_0", [v * min(1, i / SR * 11) * math.exp(-max(0, i / SR - .12) * 3.6) for i, v in enumerate(a)], .7)


def lighter():
    n = int(SR * .9); y = [0.0] * n; f = band(noise(n), 1800, 7000); w = band(noise(n), 200, 900)
    ring(y, .02, 4200, 90, .8); ring(y, .05, 2600, 60, .5)
    for i in range(n):
        t = i / SR
        y[i] += f[i] * (.9 * math.exp(-((t - .16) / .025) ** 2) + .5 * math.exp(-((t - .3) / .02) ** 2)) + (w[i] * .5 * min(1, (t - .3) * 9) * math.exp(-(t - .3) * 4) if t > .3 else 0)
    save("lighter_0", y, .5)


def retch():
    n = int(SR * 1.5); y = band(noise(n), 160, 1100); t0 = [.08, .62]
    y = [v * sum(math.exp(-((i / SR - t - .14) / .1) ** 2) * (1 + .7 * math.sin(2 * math.pi * 74 * i / SR)) for t in t0) for i, v in enumerate(y)]
    d = low(noise(n), 1400); save("retch_0", [a + (.9 * b * math.exp(-(i / SR - .8) * 7) if i / SR > .8 else 0) for i, (a, b) in enumerate(zip(y, d))], .6)


def cry(name, dur, pitch, tone, amp, breath=.0, buzz=0.0, vol=.6):
    """Uma voz: `pitch(t)` em Hz e `amp(t)`, com t de 0 a 1; `tone` = peso de cada harmonico."""
    n = int(SR * dur); ph = 0.0; y = []; h = band(noise(n), 500, 4000)
    for i in range(n):
        t = i / n; ph += pitch(t) / SR
        v = sum(k * math.sin(2 * math.pi * ph * (j + 1)) for j, k in enumerate(tone))
        y.append(amp(t) * (v * (1 + buzz * math.sin(2 * math.pi * 38 * i / SR)) + breath * h[i]))
    save(name, y, vol)


def animals():
    bump = lambda t, a, b: max(0.0, math.sin(math.pi * min(1, max(0, (t - a) / (b - a)))))
    for k in range(2):
        cry("bark_%d" % k, .26, lambda t: 330 - 40 * k + 260 * bump(t, 0, .5) - 90 * t, [1, .8, .7, .45, .3, .2], lambda t: min(1, t * 22) * math.exp(-t * 4.5), 1.1, .5, .7)
        cry("coo_%d" % k, 1.1, lambda t: 300 + 25 * k + 70 * bump(t, .3, .75), [1, .18, .05], lambda t: .7 * bump(t, 0, .22) + bump(t, .3, .72) + .5 * bump(t, .78, 1), .02, .25, .5)
        cry("gull_%d" % k, .62 + .2 * k, lambda t: 820 + 520 * bump(t, 0, .7) - 160 * t, [.7, 1, .6, .35, .2], lambda t: min(1, t * 14) * (1 - t) ** .7, .15, .15, .5)
        cry("quack_%d" % k, .22, lambda t: 260 - 60 * t + 12 * k, [.5, .8, 1, .9, .6, .5, .3], lambda t: min(1, t * 18) * (1 - t) ** .8, .35, .6, .5)
        cry("meow_%d" % k, .75 + .15 * k, lambda t: 520 + 210 * bump(t, 0, .8) - 90 * t, [1, .7, .9 * .5, .3, .12], lambda t: min(1, t * 7) * (1 - t) ** .6, .05, .06, .5)
    cry("whine_0", 1.1, lambda t: 780 + 160 * bump(t, 0, .6) - 180 * t, [1, .25, .1], lambda t: bump(t, 0, 1) ** .7, .04, .12, .4)
    cry("purr_0", 1.6, lambda t: 26 + 2 * math.sin(t * 12), [1, .9, .8, .7, .6, .5], lambda t: .5 + .5 * abs(math.sin(math.pi * t * 2)), .12, 0, .35)


def surf():
    n = SR * 9; m = SR; a = band(noise(n + m), 120, 900); b = band(noise(n + m), 900, 5000)
    y = [p * (.35 + .65 * max(0, math.sin(2 * math.pi * i / SR / 9 * 1)) ** 2) + .7 * q * max(0, math.sin(2 * math.pi * (i / SR / 9) - .9)) ** 3 for i, (p, q) in enumerate(zip(a, b))]
    for i in range(m): k = i / m; y[i] = y[i] * k + y[n + i] * (1 - k)
    save("surf_0", y[:n], .5, 0)


animals(); surf(); rain(); hiss(); puff(); lighter(); fire(); ignite(); retch()
for k in range(2): sniff(k)
for k in range(2): thunder(k); splash(k); splat(k)
for k in range(3): wade(k); glass(k); crack(k)
