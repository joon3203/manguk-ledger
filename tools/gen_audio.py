#!/usr/bin/env python3
"""Generates every music, ambience and effect file from code, so all audio is original.
Run: python3 tools/gen_audio.py  (stdlib only; takes a few minutes)"""
import array, math, os, random, wave
SR = 22050
ROOT = os.path.join(os.path.dirname(__file__), "..", "audio")
random.seed(1388)

def write(path, left, right=None):
    full = os.path.join(ROOT, path)
    os.makedirs(os.path.dirname(full), exist_ok=True)
    peak = max(max(abs(v) for v in left), max(abs(v) for v in right) if right else 0, 1e-6)
    gain = min(1.0, 0.92 / peak)
    out = array.array("h")
    if right:
        for a, b in zip(left, right):
            out.append(int(a * gain * 32767)); out.append(int(b * gain * 32767))
    else:
        for a in left:
            out.append(int(a * gain * 32767))
    with wave.open(full, "wb") as w:
        w.setnchannels(2 if right else 1); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes(out.tobytes())
    print(path, round(len(left) / SR, 1), "s")

def noise(n):
    return [random.uniform(-1, 1) for _ in range(n)]

def lowpass(x, cut):
    a = 1 - math.exp(-2 * math.pi * cut / SR); y = 0.0; out = []
    for v in x:
        y += a * (v - y); out.append(y)
    return out

def highpass(x, cut):
    lo = lowpass(x, cut)
    return [a - b for a, b in zip(x, lo)]

def env(x, attack, release):
    n = len(x); a = max(1, int(attack * SR)); r = max(1, int(release * SR))
    return [v * min(1, i / a) * min(1, (n - i) / r) for i, v in enumerate(x)]

def looped(x, fade):
    """Overlap the tail onto the head so the file loops without a click."""
    f = int(fade * SR); body = x[:-f]
    for i in range(f):
        k = i / f
        body[i] = body[i] * math.sqrt(k) + x[len(x) - f + i] * math.sqrt(1 - k)
    return body

def mix(buf, part, at, gain=1.0):
    at = int(at)
    for i, v in enumerate(part):
        j = at + i
        if j >= len(buf):
            j -= len(buf)  # wrap so notes ring across the loop point
        buf[j] += v * gain

# --- instruments -----------------------------------------------------------
def pluck(freq, dur, bright=0.5, damp=0.996):
    """Karplus-Strong plucked silk string with a slow pitch bend (농현)."""
    n = int(dur * SR); period = max(2, int(SR / freq))
    ring = lowpass(noise(period), 1200 + 6000 * bright)
    out = []; idx = 0
    for i in range(n):
        j = (idx + 1) % period
        v = ring[idx]; ring[idx] = damp * 0.5 * (v + ring[j]); idx = j
        out.append(v)
    return env(out, 0.002, 0.08)

def gayageum(freq, dur, vib=True):
    base = pluck(freq, dur, 0.45, 0.9965)
    if not vib:
        return base
    out = []
    for i, v in enumerate(base):
        t = i / SR
        wob = 1 + 0.25 * max(0, t - 0.25) * math.sin(2 * math.pi * 5.2 * t) * 0.3
        out.append(v * wob)
    return out

def flute(freq, dur, breath=0.14):
    """대금-like tone: sine with slow vibrato, a little octave and breath noise."""
    n = int(dur * SR); ph = 0.0; out = []; air = lowpass(noise(n), 2600)
    for i in range(n):
        t = i / SR
        vib = 1 + 0.006 * min(1, t / 0.7) * math.sin(2 * math.pi * 4.6 * t)
        ph += 2 * math.pi * freq * vib / SR
        out.append(math.sin(ph) + 0.22 * math.sin(2 * ph) + 0.06 * math.sin(3 * ph) + air[i] * breath)
    return env(out, min(0.3, dur / 3), min(0.6, dur / 2))

def drum(freq=70, dur=0.5, slap=0.25):
    n = int(dur * SR); ph = 0.0; out = []; nz = lowpass(noise(n), 1800)
    for i in range(n):
        t = i / SR
        f = freq * (1 + 0.8 * math.exp(-t * 28))
        ph += 2 * math.pi * f / SR
        out.append(math.sin(ph) * math.exp(-t * 7) + nz[i] * slap * math.exp(-t * 38))
    return out

def drone(freq, n):
    out = []
    for i in range(n):
        t = i / SR
        out.append(math.sin(2*math.pi*freq*t) + 0.5*math.sin(2*math.pi*freq*2.003*t) + 0.2*math.sin(2*math.pi*freq*3.01*t))
    return lowpass(out, 500)

# E minor-flavoured 계면조 pentatonic
SCALE = [164.81, 196.0, 220.0, 246.94, 293.66, 329.63, 392.0, 440.0, 493.88, 587.33]

def pan_pair(mono_parts, seconds, tail_fade=2.5):
    n = int(seconds * SR); l = [0.0] * n; r = [0.0] * n
    for part, at, gain, pan in mono_parts:
        gl = gain * math.cos((pan + 1) * math.pi / 4); gr = gain * math.sin((pan + 1) * math.pi / 4)
        mix(l, part, at * SR, gl); mix(r, part, at * SR, gr)
    return looped(l, tail_fade), looped(r, tail_fade)

def phrase(events, beat, start, instr=gayageum, gain=0.6, pan=-0.2, ring=3.0):
    parts = []; t = start
    for deg, length in events:
        if deg is not None:
            parts.append((instr(SCALE[deg], ring), t, gain, pan + random.uniform(-0.1, 0.1)))
        t += length * beat
    return parts, t

def track_title():
    beat = 0.9; parts = []; t = 0.0
    theme = [(5,2),(4,1),(3,1),(2,3),(None,1),(3,1),(4,1),(5,2),(6,3),(None,1),(5,1),(4,1),(3,1),(2,1),(1,2),(2,3),(None,1)]
    for rep in range(2):
        p, t = phrase(theme, beat, t, gain=0.7, ring=3.2); parts += p
        for k, deg in enumerate([0, 2, 1, 2]):
            parts.append((gayageum(SCALE[deg] / 2, 4.0), (rep * 16 + k * 4) * beat * 1.25, 0.32, 0.3))
    length = t + 3
    for s, deg, d in [(8.0, 6, 5), (24.0, 5, 6), (40.0, 7, 5)]:
        if s < length - 4:
            parts.append((flute(SCALE[deg], d), s, 0.2, 0.25))
    n = int(length * SR)
    parts.append((env(drone(82.4, n), 2, 2), 0, 0.12, 0))
    return pan_pair(parts, length)

def track_sorrow():
    beat = 1.1; parts = []; t = 0.0
    seq = [(3,2),(2,2),(1,4),(None,1),(2,1),(3,2),(4,4),(None,2),(3,2),(1,2),(0,4),(None,2)]
    for rep in range(2):
        p, t = phrase(seq, beat, t, gain=0.55, ring=4.0); parts += p
    length = t + 2
    for s, deg, d in [(3.0, 5, 7), (17.0, 4, 8), (33.0, 6, 7), (48.0, 5, 8)]:
        if s + d < length:
            parts.append((flute(SCALE[deg], d, 0.2), s, 0.24, 0.3))
    parts.append((env(drone(82.4, int(length * SR)), 3, 3), 0, 0.1, 0))
    return pan_pair(parts, length)

def track_ledger():
    beat = 0.72; parts = []; t = 0.0
    seq = [(2,1),(None,1),(4,1),(3,1),(None,2),(2,1),(1,1),(None,2),(3,1),(None,1),(2,2),(None,2),(5,1),(4,1),(None,2),(3,2),(None,2),(1,1),(2,1),(None,4)]
    for rep in range(2):
        p, t = phrase(seq, beat, t, gain=0.42, ring=2.5); parts += p
    parts.append((env(drone(110.0, int(t * SR)), 2, 2), 0, 0.05, 0))
    return pan_pair(parts, t + 1)

def track_tension():
    beat = 0.62; parts = []; bars = 12; t = 0.0
    low = drum(58, 0.9, 0.2); tick = drum(190, 0.16, 0.5)
    for b in range(bars):
        start = b * 4 * beat
        parts.append((low, start, 0.7, 0)); parts.append((low, start + 2.5 * beat, 0.42, 0))
        parts.append((tick, start + 1.5 * beat, 0.22, -0.4)); parts.append((tick, start + 3.5 * beat, 0.16, 0.4))
        if b % 2 == 0:
            parts.append((pluck(SCALE[0] / 2, 3.0, 0.3), start, 0.4, -0.2))
        if b % 4 == 3:
            parts.append((gayageum(SCALE[[3, 4, 1, 3][b // 4 % 4]], 2.0), start + 2 * beat, 0.3, 0.3))
    length = bars * 4 * beat
    parts.append((env(drone(55.0, int(length * SR)), 2, 2), 0, 0.14, 0))
    return pan_pair(parts, length + 1.0, 1.0)

def track_action():
    beat = 0.33; parts = []; bars = 24
    low = drum(62, 0.6, 0.3); hi = drum(170, 0.14, 0.6); kk = drum(320, 0.07, 0.9)
    pat = [1,0,0,3,2,0,3,0, 1,0,3,0,2,3,0,3]
    riff = [0, 3, 2, 3, 0, 4, 3, 2]
    for b in range(bars):
        for i, hit in enumerate(pat):
            at = (b * 16 + i) * beat / 2
            if hit == 1: parts.append((low, at, 0.8, 0))
            elif hit == 2: parts.append((hi, at, 0.45, -0.2))
            elif hit == 3: parts.append((kk, at, 0.2, 0.3))
        for i, deg in enumerate(riff):
            parts.append((pluck(SCALE[deg], 0.8, 0.55, 0.99), (b * 8 + i) * beat, 0.3, 0.15))
    length = bars * 8 * beat
    return pan_pair(parts, length + 0.6, 0.5)

def track_ending():
    beat = 1.0; parts = []; t = 0.0
    theme = [(5,2),(4,1),(3,1),(2,3),(None,1),(3,1),(4,1),(5,2),(6,4),(5,1),(4,1),(3,1),(2,1),(1,2),(2,4),(3,2),(4,2),(5,2),(7,2),(6,2),(5,2),(3,4)]
    p, t = phrase(theme, beat, t, gain=0.6, ring=4.0); parts += p
    p2, t2 = phrase(theme, beat, 0, instr=lambda f, d: flute(f, min(d, 1.8), 0.12), gain=0.2, pan=0.3); parts += p2
    length = t + 4
    for k in range(int(length // 4)):
        parts.append((gayageum(SCALE[[0, 2, 1, 2][k % 4]] / 2, 4.5), k * 4, 0.3, -0.3))
    parts.append((env(drone(82.4, int(length * SR)), 3, 4), 0, 0.12, 0))
    return pan_pair(parts, length)

# --- ambience ----------------------------------------------------------------
def amb_rain():
    n = 16 * SR; x = highpass(noise(n), 900); x = lowpass(x, 6500)
    low = lowpass(noise(n), 180)
    x = [a * 0.5 + b * 1.4 for a, b in zip(x, low)]
    for _ in range(420):
        at = random.randrange(n); size = random.randint(40, 200)
        for i in range(size):
            x[(at + i) % n] += random.uniform(-1, 1) * 0.16 * (1 - i / size)
    return looped(x, 2)

def amb_river():
    n = 16 * SR; a = lowpass(noise(n), 420); b = lowpass(noise(n), 1400)
    x = [a[i] * 2.2 * (0.8 + 0.2 * math.sin(i / SR * 0.8)) + b[i] * 0.5 * (0.7 + 0.3 * math.sin(i / SR * 2.3)) for i in range(n)]
    return looped(x, 2)

def amb_wind():
    n = 16 * SR; a = lowpass(noise(n), 300); b = lowpass(noise(n), 900)
    x = [a[i] * 2.0 * (0.6 + 0.4 * math.sin(i / SR * 0.5 + 1)) + b[i] * 0.3 * (0.5 + 0.5 * math.sin(i / SR * 0.21)) for i in range(n)]
    return looped(x, 2)

def amb_night():
    x = amb_wind(); n = len(x); x = [v * 0.5 for v in x]
    for c in range(46):
        at = random.randrange(n); f = random.choice([3400, 3900, 4300])
        for i in range(int(0.34 * SR)):
            t = i / SR; gate = 1 if math.sin(2 * math.pi * 22 * t) > 0 else 0
            x[(at + i) % n] += math.sin(2 * math.pi * f * t) * gate * 0.018 * math.sin(math.pi * t / 0.34)
    return x

def amb_battle():
    x = amb_wind(); n = len(x); x = [v * 0.5 for v in x]
    roar = lowpass(noise(n), 620)
    for i in range(n):
        x[i] += roar[i] * 1.2 * (0.55 + 0.45 * math.sin(i / SR * 0.7))
    low = drum(55, 1.0, 0.1)
    for k in range(9):
        mix(x, low, random.randrange(n), 0.14)
    clang = [math.sin(2 * math.pi * 2100 * i / SR) * math.exp(-i / SR * 30) for i in range(2500)]
    for k in range(22):
        mix(x, clang, random.randrange(n), random.uniform(0.02, 0.07))
    return x

def amb_room():
    n = 12 * SR; a = lowpass(noise(n), 170); x = [v * 1.2 for v in a]
    crackle = [random.uniform(-1, 1) * math.exp(-i / 40) for i in range(200)]
    for k in range(34):
        mix(x, crackle, random.randrange(n), random.uniform(0.03, 0.09))
    return looped(x, 1.5)

# --- effects -----------------------------------------------------------------
def tone(f, dur, decay, gain=1.0):
    return [math.sin(2 * math.pi * f * i / SR) * math.exp(-i / SR * decay) * gain for i in range(int(dur * SR))]

def burst(cut, dur, decay, gain=1.0, hp=0):
    x = lowpass(noise(int(dur * SR)), cut)
    if hp: x = highpass(x, hp)
    return [v * math.exp(-i / SR * decay) * gain for i, v in enumerate(x)]

def add(*parts):
    n = max(len(p) for p in parts); out = [0.0] * n
    for p in parts:
        for i, v in enumerate(p): out[i] += v
    return out

def sfx():
    write("sfx/ui_move.wav", tone(1100, 0.05, 80, 0.5))
    write("sfx/ui_ok.wav", add(tone(620, 0.16, 26), tone(930, 0.16, 30, 0.5)))
    write("sfx/ui_back.wav", tone(420, 0.12, 34))
    write("sfx/page.wav", env(burst(5200, 0.3, 9, 1, 700), 0.05, 0.1))
    write("sfx/write.wav", env([v * (0.5 + 0.5 * math.sin(i / SR * 80)) for i, v in enumerate(burst(7000, 0.6, 3, 1, 2200))], 0.02, 0.1))
    write("sfx/stamp.wav", add(drum(95, 0.3, 0.7), burst(1200, 0.1, 40)))
    write("sfx/step_dirt.wav", burst(620, 0.11, 34))
    write("sfx/step_mud.wav", add(burst(420, 0.15, 24), burst(2000, 0.07, 55, 0.3)))
    write("sfx/step_stone.wav", add(burst(2100, 0.07, 58), tone(240, 0.05, 80, 0.3)))
    write("sfx/step_wood.wav", add(tone(170, 0.1, 40), burst(900, 0.06, 60, 0.5)))
    write("sfx/jump.wav", burst(1000, 0.12, 22, 0.8))
    write("sfx/land.wav", add(drum(85, 0.18, 0.5), burst(800, 0.1, 40)))
    write("sfx/dodge.wav", env(burst(2400, 0.28, 8, 1, 500), 0.05, 0.1))
    write("sfx/hit.wav", add(drum(70, 0.3, 0.8), burst(2400, 0.1, 40, 0.8)))
    write("sfx/arrow.wav", env([v * (0.3 + i / (0.45 * SR)) for i, v in enumerate(burst(5200, 0.45, 2, 1, 1800))], 0.1, 0.08))
    write("sfx/arrow_hit.wav", add(tone(190, 0.13, 40), burst(1800, 0.05, 80)))
    gallop = [0.0] * int(1.2 * SR)
    for at in [0, 0.13, 0.3, 0.42, 0.6, 0.73, 0.9, 1.03]:
        mix(gallop, drum(80, 0.13, 0.7), at * SR, 0.9)
    write("sfx/horse.wav", gallop)
    write("sfx/discover.wav", add(pluck(587.33, 1.2, 0.5), [0.0] * 2000 + pluck(880.0, 1.2, 0.5)))
    write("sfx/name.wav", add(pluck(392.0, 1.6, 0.4), [0.0] * 3000 + pluck(587.33, 1.6, 0.4), [0.0] * 6000 + pluck(784.0, 1.6, 0.4)))
    write("sfx/alert.wav", add(drum(120, 0.3, 0.6), tone(880, 0.25, 12, 0.45)))
    write("sfx/rope.wav", burst(1500, 0.14, 26, 1, 300))
    write("sfx/thud.wav", drum(60, 0.5, 0.6))
    write("sfx/gong.wav", add(tone(146, 2.6, 1.7), tone(223, 2.6, 2.4, 0.5), tone(371, 2.2, 3.4, 0.25)))
    write("sfx/fail.wav", add(tone(196, 0.9, 4), tone(185, 0.9, 4)))

if __name__ == "__main__":
    sfx()
    for name, fn in {"rain": amb_rain, "river": amb_river, "wind": amb_wind, "night": amb_night, "battle": amb_battle, "room": amb_room}.items():
        write(f"ambient/{name}.wav", fn())
    for name, fn in {"title": track_title, "sorrow": track_sorrow, "ledger": track_ledger, "tension": track_tension, "action": track_action, "ending": track_ending}.items():
        l, r = fn(); write(f"music/{name}.wav", l, r)
