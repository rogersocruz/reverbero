#!/usr/bin/env python3
"""Compoe e renderiza a trilha com o SoundCraft (soundcraft-cli) e o ffmpeg. O jogo NAO precisa deste script.
Uso: python3 tools/make_music.py

Forma: 24 compassos de 4/4 a 60 bpm (96 s), 12 acordes de 2 compassos. Uma faixa por SITUACAO, todas sincronizadas;
o jogo (scripts/music.gd) so muda o volume de cada uma. Referencias e tecnicas: music_session/LEIAME.md.
So Bach (dominio publico) e citado nota por nota. Das outras referencias usa-se a tecnica; as notas sao nossas.

  base          Re lidio. O IV# (sol#) deixa tudo claro e sem peso. No 10o acorde, iv menor emprestado: a dor aparece.
  home          caixa de musica: cada compasso e um palindromo. Motivo la-fa#-mi, que nunca resolve.
                erro: uma unica nota desafinada por ciclo.
  tv            o mesmo compasso gasto, repetido 12 vezes identico, e silabas recortadas numa grade.
  mirror        Bach, Canone Caranguejo (BWV 1079): a 2a voz e a 1a de tras para a frente. 2 voltas a 90 bpm = 96 s.
  street        fase: dois marimbas com a mesma celula; um adianta 1/16 por acorde e so se reencontram no fim do ciclo.
  plaza         processo aditivo: orgao em grupos de 3 contra 4, sem respirar.
  silent        maquina: tudo na grade, velocidade constante, sem reverberacao.
  edge          Bach, Aria das Goldberg (BWV 988) sem repeticoes: 32 compassos de 3/4 = 96 tempos. A unica musica quente.
  run           respiracao circular: arpejo grave ininterrupto que incha e murcha. So notas neutras (re, mi, la).
  tension       pulso de coracao e cluster.
  ritual        duas notas (re, mib), rigidas, enquanto a cidade acusa.
  grief_*       Re eolio com bII (mib). O canone perde uma voz; a caixa de musica toca ao contrario."""
import array, json, os, re, subprocess, tempfile, wave

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
OUT = os.path.join(ROOT, "assets", "audio", "music")
SESSION = os.path.join(ROOT, "music_session")
SR, BPM, BEATS, TICKS = 44100, 60, 96, 960
LOOP = BEATS * 60 * SR // BPM

SEMI = {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}


def midi(n):
    m = re.fullmatch(r"([A-G])([#b]?)(\d)", n)
    return 12 * (int(m[3]) + 1) + SEMI[m[1]] + {"#": 1, "b": -1, "": 0}[m[2]]


# baixo | vozes superiores (conducao por grau conjunto ou nota comum)
CALM = ["D2|A3 C#4 E4 F#4", "D2|G#3 B3 E4 F#4", "B1|A3 D4 E4 F#4", "C#2|A3 C#4 E4 F#4",
        "G2|F#3 A3 B3 D4", "A1|E3 B3 C#4 F#4", "F#1|A3 B3 C#4 E4", "B1|A3 C#4 D4 F#4",
        "E2|G3 B3 D4 F#4", "G1|Bb3 D4 F#4 A4", "A1|A3 D4 E4 F#4", "A1|G#3 B3 E4 F#4"]
GRIEF = ["D2|A3 C4 E4 F4", "D2|G3 Bb3 D4 Eb4", "Bb1|A3 C4 D4 F4", "C2|G3 A3 C4 E4",
         "G1|F3 A3 Bb3 D4", "A1|E3 G3 D4 E4", "F2|A3 C4 E4 G4", "Bb1|A3 D4 E4 F4",
         "G1|Bb3 D4 F4 A4", "Eb2|Bb3 D4 G4 A4", "A1|A3 D4 E4 F4", "A1|A3 Bb3 D4 E4"]
# (batida, nota, duracao, velocidade)
KEYS = [(2, "A4", 1, 62), (3, "F#4", 1, 54), (4, "E4", 4, 58), (10, "B4", 1, 60), (11, "G#4", 1, 52), (12, "E4", 4, 56),
        (18, "A4", 1, 60), (19, "F#4", 1, 52), (20, "E4", 4, 54), (26, "C#5", 1.5, 58), (27.5, "E5", 4, 50),
        (34, "B4", 1, 62), (35, "A4", 1, 54), (36, "F#4", 4, 56), (42, "C#5", 1, 60), (43, "B4", 1, 54), (44, "E4", 4, 54),
        (50, "E5", 1, 58), (51, "C#5", 1, 52), (52, "A4", 4, 54), (59, "D5", 4, 44),
        (66, "B4", 1, 60), (67, "G4", 1, 54), (68, "F#4", 4, 56), (74, "Bb4", 1, 64), (75, "A4", 1, 58), (76, "F#4", 4, 56),
        (82, "A4", 1, 54), (83, "F#4", 1, 48), (84, "E4", 4, 50)]
WRONG = [(91, "E5", 4, 60)]
CALM_THEME = ["A4 F#4", "B4 G#4", "A4 F#4", "C#5 A4", "B4 D5", "C#5 B4", "A4 C#5", "D5 F#4", "G4 B4", "Bb4 A4", "A4 F#4", "B4 E4"]
GRIEF_THEME = ["A4 C5", "G4 Bb4", "A4 C5", "G4 C5", "A4 D5", "D4 E4", "A4 C5", "D5 E5", "Bb4 D5", "A4 Bb4", "F4 A4", "E4 Bb4"]


def chords(prog, vel):
    return [(8 * i, n, 8, vel - 3 * k) for i, c in enumerate(prog) for k, n in enumerate(c.split("|")[1].split())]


def bass(prog):
    return [(8 * i, c.split("|")[0], 7.5, 70) for i, c in enumerate(prog)]


def left_hand(prog):
    # raiz uma oitava acima do baixo e, dois tempos depois, a voz mais grave do acorde
    out = []
    for i, c in enumerate(prog):
        b, up = c.split("|")
        out += [(8 * i, b[:-1] + str(int(b[-1]) + 1), 6, 40), (8 * i + 1, up.split()[0], 5, 34)]
    return out


def theme(pairs, delay, vel):
    out = []
    for i, p in enumerate(pairs):
        a, b = p.split()
        out += [(8 * i + delay, a, 3, vel), (8 * i + 3 + delay, b, 3, vel - 6)]
    return out


PULSE = [(b, "D2", 0.3, 88 if b % 4 == 0 else 68) for b in range(0, BEATS, 2)] + [(b + .32, "D2", .3, 50) for b in range(0, BEATS, 2)]
CLUSTER = [(b, n, 11, 55) for b in range(0, BEATS, 12) for n in ("D4", "Eb4", "A4", "Bb4")]



def voices(prog, up=0):
    """Vozes superiores de cada acorde, em numeros midi."""
    return [[midi(n) + up for n in c.split("|")[1].split()] for c in prog]


def music_box(prog, vel, up=12, backwards=False):
    """Cada compasso sobe e desce pelo mesmo caminho: lido de tras para a frente, e igual."""
    out = []
    for i, v in enumerate(voices(prog, up)):
        for bar in range(2):
            way = [0, 1, 2, 3, 3, 2, 1, 0] if not backwards else [3, 2, 1, 0, 0, 1, 2, 3]
            out += [(8 * i + 4 * bar + k / 2, v[w], .45, vel - (6 if k % 4 else 0)) for k, w in enumerate(way)]
    return out


CELL = [0, 2, 1, 3, 2, 0, 3, 1, 2, 3, 0, 1] # 12 passos: 12 deslocamentos ate voltar a fase, um por acorde


def phase(shift, vel):
    v = voices(CALM)
    return [(s / 4, v[s // 32][CELL[(s + shift * (s // 32)) % 12]] + 12, .2, vel) for s in range(BEATS * 4)]


def additive(vel):
    """Mao direita em grupos de 3 semicolcheias, esquerda em grupos de 4 colcheias: so coincidem a cada 3 tempos."""
    out = []
    for s in range(BEATS * 4):
        v = voices(CALM)[s // 32]
        out.append((s / 4, v[1 + s % 3] + 12, .24, vel - (8 if s % 3 else 0)))
        if s % 2 == 0:
            out.append((s / 4, v[[0, 2, 1, 2][s // 2 % 4]], .48, vel - 10))
    return out


ROBOT = ["D3", "D3", "A3", "D3", "E3", "D3", "A3", "D4"]
MACHINE = [(b / 2, ROBOT[b % 8], .12, 70) for b in range(BEATS * 2)]
KICK = [(b, "D2", .2, 90) for b in range(BEATS)]
CLICK = [(b / 4, "D6", .03, 60) for b in range(BEATS * 4) if b % 16 in (2, 6, 10, 14, 15)]
CIRCULAR = [(s / 6, ["D2", "A2", "E3", "D3", "E3", "A2"][s % 6], .16, 46 + round(34 * abs((s / 24) % 1 * 2 - 1))) for s in range(BEATS * 6)]
# 8 tempos, 12 vezes iguais: a memoria presa. Terças paralelas de baile antigo.
WORN = [(8 * i + b, n, l, 60) for i in range(12) for b, n, l in [(0, "F#4", 1.4), (0, "A4", 1.4), (1.5, "E4", .5), (1.5, "G4", .5), (2, "F#4", 2), (2, "A4", 2), (4, "B4", 1.4), (4, "D5", 1.4), (5.5, "A4", .5), (5.5, "C#5", .5), (6, "E4", 2), (6, "A4", 2),
                                                                   (0, "D3", 2), (2, "A2", 2), (4, "G2", 2), (6, "A2", 2)]]
CHOPS = [(8 * i + b, n, .16, 64) for i in range(12) for b, n in [(.75, "A4"), (1, "A4"), (2.75, "E5"), (4.75, "D5"), (5, "D5"), (5.25, "D5"), (7.5, "A4")]]
# duas notas, em oitavas, sempre o mesmo gesto de 8 tempos
RITUAL = [(8 * i + b, n + o, l, v) for i in range(12) for b, n, l, v in [(0, "D", .9, 92), (1, "D", .9, 74), (2, "D", 1.8, 80), (4, "Eb", 2.6, 96), (7, "D", .4, 66), (7.5, "D", .4, 62)] for o in ("3", "5")]

# J. S. Bach, Canon a 2 cancrizans (Oferenda Musical, 1747): (nota, tempos); None = pausa
CRAB = [("C4", 2), ("Eb4", 2), ("G4", 2), ("Ab4", 2), ("B3", 2), (None, 1), ("G4", 2), ("F#4", 2), ("F4", 2), ("E4", 2), ("Eb4", 2), ("D4", 1), ("Db4", 1), ("C4", 1),
        ("B3", 1), ("G3", 1), ("C4", 1), ("F4", 1), ("Eb4", 2), ("D4", 2), ("C4", 2), ("Eb4", 2)]
CRAB += [(n, .5) for n in ("G4 F4 G4 C5 G4 Eb4 D4 Eb4 F4 G4 A4 B4 C5 Eb4 F4 G4 Ab4 D4 Eb4 F4 G4 F4 Eb4 D4 Eb4 F4 G4 Ab4 Bb4 Ab4 G4 F4 G4 Ab4 Bb4 C5 Db5 Bb4 Ab4 G4 "
                          "A4 B4 C5 D5 Eb5 C5 B4 A4 B4 C5 D5 Eb5 F5 D5 G4 D5 C5 D5 Eb5 F5 Eb5 D5 C5 B4").split()] + [("C5", 1), ("G4", 1), ("Eb4", 1), ("C4", 1)]


def crab(backwards, vel):
    """Uma voz do canone, um tom acima (re menor), a 90 bpm, duas voltas."""
    assert sum(d for _, d in CRAB) == 72
    out, b = [], 0
    for n, d in (CRAB[::-1] if backwards else CRAB) * 2:
        if n:
            out.append((b / 1.5, midi(n) + 2, d / 1.5 * .95, vel))
        b += d
    return out


def read_midi(path):
    """Leitor minimo: [(tempo em seminimas, nota, duracao, velocidade)]."""
    d = open(path, "rb").read(); div = int.from_bytes(d[12:14], "big"); p, out = 14, []
    while p < len(d):
        end = p + 8 + int.from_bytes(d[p + 4:p + 8], "big"); p += 8; now, status, on = 0, 0, {}
        while p < end:
            v = 0
            while True:
                c = d[p]; p += 1; v = v << 7 | c & 127
                if c < 128: break
            now += v
            if d[p] >= 128: status = d[p]; p += 1
            if status in (0xFF, 0xF0, 0xF7):
                if status == 0xFF: p += 1
                n = 0
                while True:
                    c = d[p]; p += 1; n = n << 7 | c & 127
                    if c < 128: break
                p += n; continue
            kind = status >> 4; a = d[p]; b = d[p + 1] if kind not in (12, 13) else 0; p += 1 if kind in (12, 13) else 2
            if kind == 9 and b: on.setdefault(a, []).append((now, b))
            elif kind in (8, 9) and on.get(a):
                s, vel = on[a].pop(0); out.append((s / div, a, (now - s) / div, vel))
        p = end
    return sorted(out)


def aria():
    n = read_midi(os.path.join(SESSION, "partituras", "bach", "bwv-988-aria.mid"))
    # a edicao pode trazer as repeticoes por extenso; aqui cada metade (48 tempos) toca uma vez
    total = round(max(b + l for b, _, l, _ in n) / 3) * 3
    if total > 100:
        n = [x for x in n if x[0] < 48] + [(b - 48, *r) for b, *r in n if 96 <= b < 144]
    return [(b, k, max(l, .2), 62 if k >= 67 else 48) for b, k, l, _ in n if b < BEATS]


PAD = dict(osc1_wave=0, osc2_wave=0, osc2_detune=9, cutoff=750, resonance=5, filter_env_amount=8, amp_attack=2200, amp_sustain=85, amp_release=3500, filter_attack=3000, filter_sustain=60)
DARK = dict(PAD, cutoff=480, osc2_detune=15)
SUB = dict(osc1_wave=2, osc2_wave=3, osc_mix=30, cutoff=500, filter_env_amount=0, amp_attack=600, amp_sustain=80, amp_release=1800)
FELT = dict(osc1_wave=3, osc2_wave=2, osc2_semitones=12, osc2_detune=2, osc_mix=22, cutoff=1300, resonance=0, filter_env_amount=18, amp_attack=5, amp_decay=2600, amp_sustain=0, amp_release=1600, filter_decay=500, filter_sustain=0)
VOICE = dict(osc1_wave=3, osc2_wave=0, osc2_detune=6, osc_mix=25, cutoff=1000, resonance=12, filter_env_amount=6, amp_attack=450, amp_decay=1500, amp_sustain=70, amp_release=1500)
BEAT = dict(osc1_wave=2, osc2_wave=2, cutoff=300, filter_env_amount=0, amp_attack=4, amp_decay=260, amp_sustain=0, amp_release=200)
STRING = dict(osc1_wave=0, osc2_wave=0, osc2_detune=18, cutoff=1100, resonance=8, amp_attack=5000, amp_sustain=70, amp_release=3000)
OFFKEY = dict(FELT, osc_mix=100, osc2_semitones=0, osc2_detune=-42)

BOX = dict(osc1_wave=2, osc2_wave=2, osc2_semitones=19, osc2_detune=3, osc_mix=24, cutoff=5200, resonance=0, filter_env_amount=0, amp_attack=1, amp_decay=1500, amp_sustain=0, amp_release=900)
MARIMBA = dict(osc1_wave=2, osc2_wave=2, osc2_semitones=24, osc_mix=14, cutoff=2600, resonance=0, filter_env_amount=0, amp_attack=2, amp_decay=420, amp_sustain=0, amp_release=260)
ORGAN = dict(osc1_wave=2, osc2_wave=3, osc2_semitones=12, osc_mix=38, cutoff=1700, resonance=0, filter_env_amount=0, amp_attack=14, amp_sustain=90, amp_release=90)
ROBOTIC = dict(osc1_wave=1, osc2_wave=1, osc2_semitones=12, osc_mix=20, cutoff=900, resonance=28, filter_env_amount=25, filter_decay=90, filter_sustain=0, amp_attack=1, amp_decay=110, amp_sustain=0, amp_release=40)
TICK = dict(osc1_wave=2, osc2_wave=2, cutoff=6000, filter_env_amount=0, amp_attack=1, amp_decay=22, amp_sustain=0, amp_release=15)
REED = dict(osc1_wave=0, osc2_wave=1, osc2_detune=7, osc_mix=40, cutoff=620, resonance=22, filter_env_amount=22, filter_decay=160, filter_sustain=20, amp_attack=12, amp_sustain=80, amp_release=70)
OLD = dict(osc1_wave=3, osc2_wave=3, osc2_detune=22, osc_mix=45, cutoff=850, resonance=18, filter_env_amount=0, amp_attack=60, amp_decay=1800, amp_sustain=45, amp_release=500)
CHOP = dict(VOICE, cutoff=2100, resonance=30, amp_attack=3, amp_decay=140, amp_sustain=35, amp_release=30)
HAMMER = dict(FELT, cutoff=2200, amp_decay=1500, amp_release=500)

# situacao -> [(trilha, notas, timbre, pan, volume dB, reverb %, decay s)], alvo em LUFS
STEMS = {
    "base": ([("Pad", chords(CALM, 72), PAD, 0, -6, 35, 5), ("Baixo", bass(CALM), SUB, 0, -8, 5, 1)], -28),
    "home": ([("Caixa de musica", music_box(CALM, 52), BOX, .1, -9, 30, 2.5), ("Feltro", KEYS, FELT, .12, 0, 32, 3), ("Mao esquerda", left_hand(CALM), FELT, -.2, 0, 32, 3), ("Erro", WRONG, OFFKEY, .3, 0, 45, 4)], -27),
    "tv": ([("Baile gasto", WORN, OLD, 0, -4, 25, 2), ("Silabas", CHOPS, CHOP, .4, -12, 4, 1)], -29),
    "mirror": ([("Canone", crab(False, 60), HAMMER, -.5, 0, 28, 2.5), ("Canone ao contrario", crab(True, 60), HAMMER, .5, 0, 28, 2.5)], -27),
    "street": ([("Marimba 1", phase(0, 62), MARIMBA, -.55, -3, 22, 2), ("Marimba 2", phase(1, 62), MARIMBA, .55, -3, 22, 2), ("Voz 1", theme(CALM_THEME, 0, 72), VOICE, 0, -9, 45, 6), ("Voz 2", theme(CALM_THEME, 1, 62), VOICE, -.6, -12, 55, 7)], -28),
    "plaza": ([("Orgao", additive(62), ORGAN, 0, -6, 38, 5), ("Coro", chords(CALM, 66), VOICE, 0, -8, 55, 7)], -27),
    "silent": ([("Automato", MACHINE, ROBOTIC, 0, -4, 0, 1), ("Passo", KICK, BEAT, 0, -2, 0, 1), ("Relogio", CLICK, TICK, .3, -14, 0, 1)], -29),
    "edge": ([("Aria", aria(), HAMMER, 0, 0, 34, 3.5)], -26),
    "run": ([("Sopro circular", CIRCULAR, REED, 0, -4, 18, 1.5)], -27),
    "tension": ([("Pulso", PULSE, BEAT, 0, 0, 8, 1), ("Cluster", CLUSTER, STRING, 0, -14, 50, 6)], -25),
    "ritual": ([("Duas notas", RITUAL, HAMMER, 0, 0, 40, 4)], -23),
    "grief_base": ([("Pad luto", chords(GRIEF, 72), DARK, 0, -6, 45, 7), ("Baixo luto", bass(GRIEF), SUB, 0, -7, 5, 1)], -26),
    "grief_home": ([("Caixa ao contrario", music_box(GRIEF, 50, 12, True), BOX, 0, -4, 45, 5)], -30),
    "grief_street": ([("Voz luto 1", theme(GRIEF_THEME, 0, 70), VOICE, -.15, -4, 55, 7), ("Voz luto 2", theme(GRIEF_THEME, 2, 56), VOICE, .6, -9, 70, 9)], -28),
}


def track(name, notes, synth, pan, vol, rev, decay, offsets, cid):
    """Linhas de comando de uma trilha; offsets = batidas onde o ciclo de 96 comeca."""
    t = [("track.new", dict(kind="instrument", format="stereo", name=name, instrument="subtractive_synth"))]
    t += [("mix.instrument_param", dict(track=name, param=k, value=v)) for k, v in synth.items()]
    t.append(("mix.insert", dict(track=name, slot=0, plugin="chorus", params=dict(rate=.15, depth=35, mix=30))))
    t.append(("mix.insert", dict(track=name, slot=1, plugin="room_reverb", params=dict(mix=rev, decay=decay, size=85, damping=3800, low_cut=160, pre_delay=25))))
    t.append(("mix.volume", dict(tracks=[name], db=vol)))
    t += [("mix.pan", dict(tracks=[name], index=i, pan=max(-1, min(1, side * .6 + pan)))) for i, side in enumerate((-1, 1))]
    t.append(("midi.new_clip", dict(track=name, start=int(offsets[0] * SR), length=(offsets[-1] - offsets[0] + BEATS + 8) * SR)))
    for o in offsets:
        t += [("midi.note_add", dict(clip=cid, pitch=n if isinstance(n, int) else midi(n), start_ticks=round((b + o - offsets[0]) * TICKS), length_ticks=round(l * TICKS), velocity=v)) for b, n, l, v in notes]
    return t


def run(name, parts, extra):
    lines = [("session.new", dict(name=name, sample_rate=SR)), ("event.tempo", dict(bpm=BPM))]
    for i, (p, offsets) in enumerate(parts):
        lines += track(*p, offsets, 2 * i + 2)
    with tempfile.NamedTemporaryFile("w", suffix=".txt", delete=False) as f:
        f.write("\n".join(f"{c} {json.dumps(d)}" for c, d in lines))
    r = subprocess.run(["soundcraft-cli", "script", f.name, *extra], capture_output=True, text=True)
    os.unlink(f.name)
    if r.returncode:
        raise SystemExit(r.stdout[-1500:] + r.stderr[-1500:])


def seamless(src, dst):
    """Usa a 2a volta (ja com a cauda da 1a) e funde os ultimos 80 ms com o que vinha antes dela."""
    with wave.open(src) as w:
        assert (w.getnchannels(), w.getsampwidth(), w.getframerate()) == (2, 2, SR)
        w.setpos(LOOP - 3528)
        a = array.array("h", w.readframes(LOOP + 3528))
    n = 3528 * 2
    pre, body = a[:n], a[n:]
    for i in range(n):
        k = i / n
        body[LOOP * 2 - n + i] = int(body[LOOP * 2 - n + i] * (1 - k) + pre[i] * k)
    with wave.open(dst, "w") as w:
        w.setnchannels(2); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes(body.tobytes())


def loudness(path):
    e = subprocess.run(["ffmpeg", "-hide_banner", "-nostats", "-i", path, "-af", "ebur128=peak=true", "-f", "null", "-"], capture_output=True, text=True).stderr
    s = e[e.rindex("Summary"):]
    return float(re.search(r"I:\s+(\S+) LUFS", s)[1]), float(re.search(r"Peak:\s+(\S+) dBFS", s)[1])


def main():
    os.makedirs(OUT, exist_ok=True)
    os.makedirs(os.path.join(SESSION, "situacoes"), exist_ok=True)
    open(os.path.join(SESSION, ".gdignore"), "w").close()
    # uma sessao por situacao, para abrir e editar no SoundCraft
    for s, (parts, _) in STEMS.items():
        run("reverbero_" + s, [(p, [0]) for p in parts], ["--save", os.path.join(SESSION, "situacoes", s + ".scraft")])
    with tempfile.TemporaryDirectory() as t:
        for s, (parts, target) in STEMS.items():
            raw, pcm, loop = (os.path.join(t, s + x) for x in ("_raw.wav", "_pcm.wav", "_loop.wav"))
            run(s, [(p, [0, BEATS]) for p in parts], ["--bounce", raw, "--start", "0", "--end", str(2 * BEATS + 1)])
            lufs, peak = loudness(raw)
            gain = min(target - lufs, -2 - peak)
            subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", raw, "-af", f"volume={gain}dB", "-c:a", "pcm_s16le", pcm], check=True)
            seamless(pcm, loop)
            ogg = os.path.join(OUT, s + ".ogg")
            subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", loop, "-c:a", "libvorbis", "-q:a", "4", ogg], check=True)
            print("%-13s ganho %+5.1f dB  final %.1f LUFS, pico %.1f dBFS, %d KB" % (s, gain, *loudness(ogg), os.path.getsize(ogg) // 1024))


if __name__ == "__main__":
    main()
