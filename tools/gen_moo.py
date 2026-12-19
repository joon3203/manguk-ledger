#!/usr/bin/env python3
"""A long cow's low from a gliding buzz through a throat-like filter. Writes audio/sfx/moo.wav."""
import array, math, os, random, wave
SR = 22050
random.seed(9)
n = int(1.9 * SR); out = []; ph = 0.0; y1 = y2 = 0.0
for i in range(n):
    t = i / n
    f = 118 + 42 * math.sin(min(t * 2.2, 1.0) * math.pi * 0.5) - 34 * t ** 2 + math.sin(i / SR * 30) * 1.6
    ph += f / SR
    saw = 2 * (ph % 1.0) - 1 + random.uniform(-0.05, 0.05)
    y1 += 0.09 * (saw - y1); y2 += 0.09 * (y1 - y2)
    out.append(y2 * min(1, i / (0.18 * SR)) * min(1, (n - i) / (0.5 * SR)))
peak = max(abs(v) for v in out)
data = array.array("h", (int(v / peak * 0.9 * 32767) for v in out))
path = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "audio", "sfx", "moo.wav")
with wave.open(path, "wb") as w:
    w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes(data.tobytes())
