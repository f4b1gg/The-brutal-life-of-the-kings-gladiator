"""Erzeugt alle Geräusche und die Musik des Spiels als WAV-Dateien in assets/sounds/.

Nichts davon ist aufgenommen oder heruntergeladen: Alles wird hier aus Rauschen, Schwingungen und
Stimm-Formanten berechnet. Neu erzeugen (braucht Python mit numpy):
    python tools/make_sounds.py            alles
    python tools/make_sounds.py kill horn  nur Namen, die so anfangen
"""
import os
import sys
import wave
from concurrent.futures import ProcessPoolExecutor

import numpy as np

RATE = 44100
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "sounds")
rng = np.random.default_rng(1)


# --- Bausteine ---------------------------------------------------------------------------------

def t(sec):
    return np.arange(int(RATE * sec)) / RATE


def noise(sec):
    return rng.standard_normal(int(RATE * sec))


def band(x, low, high, soft=0.35):
    """Lässt nur Frequenzen zwischen low und high durch (weiche Flanken)."""
    n = len(x)
    spec = np.fft.rfft(x)
    f = np.maximum(np.fft.rfftfreq(n, 1 / RATE), 1e-3)
    lo = 1 / (1 + (low / f) ** (2 / soft)) if low > 0 else 1.0
    hi = 1 / (1 + (f / high) ** (2 / soft))
    return np.fft.irfft(spec * lo * hi, n)


def env(sec, attack, decay, power=1.0):
    x = t(sec)
    e = np.minimum(1.0, x / max(attack, 1e-4)) * np.exp(-np.maximum(0, x - attack) / decay)
    return e ** power


def bell(sec, center, width):
    return np.exp(-(((t(sec) - center) / width) ** 2))


def sweep_noise(sec, freqs, width):
    """Rauschband, dessen Mitte durch die Frequenzen in freqs wandert (Wuuusch)."""
    n = int(RATE * sec)
    f = np.interp(np.linspace(0, 1, n), np.linspace(0, 1, len(freqs)), freqs)
    base = band(rng.standard_normal(n), 0, width) + 1j * band(rng.standard_normal(n), 0, width)
    out = np.real(base * np.exp(2j * np.pi * np.cumsum(f) / RATE))
    return out / (np.max(np.abs(out)) + 1e-9)


def thump(sec, f0, f1, drop, decay):
    """Dumpfer Schlag: Ton, der schnell von f0 auf f1 fällt."""
    x = t(sec)
    f = f1 + (f0 - f1) * np.exp(-x / drop)
    return np.sin(2 * np.pi * np.cumsum(f) / RATE) * np.exp(-x / decay)


def metal(sec, base, partials, decay, bright=1.0):
    """Metallklang: viele schiefe Obertöne, hohe klingen schneller aus."""
    x = t(sec)
    out = np.zeros_like(x)
    for k in range(partials):
        f = base * (1 + k * rng.uniform(0.55, 0.95) + rng.uniform(0, 0.3))
        if f > 15000:
            break
        out += np.sin(2 * np.pi * f * x + rng.uniform(0, 6.28)) * np.exp(-x / (decay / (1 + k * 0.22))) * bright ** k * rng.uniform(0.5, 1)
    return out


VOWELS = {
    "a": [(750, 90, 1.0), (1200, 110, 0.55), (2600, 160, 0.22), (3400, 220, 0.1)],
    "o": [(480, 80, 1.0), (880, 100, 0.4), (2500, 160, 0.1), (3300, 220, 0.05)],
    "u": [(330, 70, 1.0), (700, 100, 0.25), (2300, 160, 0.05), (3200, 220, 0.03)],
    "e": [(520, 80, 1.0), (1800, 120, 0.45), (2500, 160, 0.25), (3500, 220, 0.1)],
}


def voice(sec, pitch, vowel, rough=0.0, breath=0.05, size=1.0):
    """Stimme: Stimmband-Pulse durch die Resonanzen eines Vokals. size > 1 = größerer Mensch."""
    n = int(RATE * sec)
    f = np.interp(np.linspace(0, 1, n), np.linspace(0, 1, len(pitch)), pitch)
    wobble = band(rng.standard_normal(n), 0, 14)
    wobble /= np.max(np.abs(wobble)) + 1e-9
    f = f * (1 + 0.03 * wobble)
    if rough > 0:
        jitter = band(rng.standard_normal(n), 20, 90)
        f = f * (1 + rough * 0.28 * jitter / (np.max(np.abs(jitter)) + 1e-9))
    phase = np.cumsum(f) / RATE
    saw = 2 * (phase % 1.0) - 1
    pulse = saw - 0.6 * np.sin(2 * np.pi * phase)
    source = pulse + breath * rng.standard_normal(n)
    if rough > 0:
        source = np.tanh(source * (1 + 2.5 * rough)) * (1 + rough * 0.7 * np.sign(np.sin(np.pi * phase)))
    spec = np.fft.rfft(source)
    fr = np.fft.rfftfreq(n, 1 / RATE)
    gain = np.zeros_like(fr)
    for center, width, amp in VOWELS[vowel]:
        gain += amp / (1 + ((fr - center / size) / (width * 1.2)) ** 2)
    return np.fft.irfft(spec * gain, n)


def room(x, sec=0.5, amount=0.18, low=300, high=4500):
    """Hall der Arena: das Geräusch mit ausklingendem Rauschen gefaltet."""
    tail = band(noise(sec), low, high) * np.exp(-t(sec) / (sec * 0.28))
    n = len(x) + len(tail)
    wet = np.fft.irfft(np.fft.rfft(x, n) * np.fft.rfft(tail, n), n)
    dry = np.concatenate([x, np.zeros(len(tail))])
    return dry + wet / (np.max(np.abs(wet)) + 1e-9) * np.max(np.abs(x)) * amount


def mix(*parts):
    """Mischt (Signal, Lautstärke, Startzeit) zusammen."""
    n = max(len(p[0]) + int(RATE * p[2]) for p in parts)
    out = np.zeros(n)
    for x, gain, start in parts:
        s = int(RATE * start)
        out[s:s + len(x)] += x * gain
    return out


def unit(x):
    return x / (np.max(np.abs(x)) + 1e-9)


def finish(x, peak=0.9, drive=1.0, loop=False):
    x = np.tanh(unit(x) * drive) if drive != 1.0 else x
    x = unit(x) * peak
    if not loop:
        fade = min(len(x) // 4, int(RATE * 0.02))
        x[-fade:] *= np.linspace(1, 0, fade)
        head = int(RATE * 0.001)
        x[:head] *= np.linspace(0, 1, head)
    return x


def save(name, x, rate=RATE):
    if rate != RATE:
        n = int(len(x) * rate / RATE)
        x = np.fft.irfft(np.fft.rfft(x)[:n // 2 + 1], n) * n / len(x)
        x = np.clip(x, -1, 1)
    with wave.open(os.path.join(OUT, name + ".wav"), "wb") as f:
        f.setnchannels(1)
        f.setsampwidth(2)
        f.setframerate(rate)
        f.writeframes((np.clip(x, -1, 1) * 32767).astype("<i2").tobytes())


# --- Kampf -------------------------------------------------------------------------------------

def swing(k):
    d = 0.32 + 0.03 * k
    x = sweep_noise(d, [350, 900 + 150 * k, 2300 + 200 * k, 1100, 420], 520) * bell(d, d * 0.42, d * 0.2)
    ring = metal(d, 1900 + 200 * k, 5, 0.09) * bell(d, d * 0.42, d * 0.14)
    return finish(mix((unit(x), 1.0, 0), (unit(ring), 0.05, 0)), 0.75)


def swing_heavy(k):
    x = sweep_noise(0.55, [180, 420, 1300, 700, 220], 420) * bell(0.55, 0.24, 0.11)
    low = sweep_noise(0.55, [80, 160, 260, 120], 120) * bell(0.55, 0.26, 0.12)
    return finish(mix((unit(x), 1.0, 0), (unit(low), 0.7, 0)), 0.85)


def enemy_swing(k):
    d = 0.26
    return finish(sweep_noise(d, [500, 1500 + 250 * k, 700], 600) * bell(d, 0.11, 0.05), 0.6)


def hit(k):
    body = thump(0.22, 210 - 15 * k, 62, 0.018, 0.05)
    slap = band(noise(0.12), 500, 3200) * env(0.12, 0.001, 0.014)
    wet = sweep_noise(0.2, [1400, 600 + 90 * k, 350], 420) * env(0.2, 0.008, 0.035)
    edge = metal(0.16, 2600 + 260 * k, 6, 0.03) * env(0.16, 0.001, 0.03)
    return finish(mix((unit(body), 1.0, 0), (unit(slap), 0.65, 0), (unit(wet), 0.55, 0.012), (unit(edge), 0.12, 0)), 0.9, 1.6)


def kill(k):
    body = thump(0.4, 180 - 12 * k, 44, 0.03, 0.1)
    slap = band(noise(0.16), 350, 3800) * env(0.16, 0.001, 0.022)
    crunch = np.zeros(int(RATE * 0.22))
    for _ in range(16):
        s = int(rng.uniform(0, 0.13) * RATE)
        c = band(noise(0.02), 700, 5200) * env(0.02, 0.0005, 0.004)
        crunch[s:s + len(c)] += c * rng.uniform(0.3, 1)
    wet = sweep_noise(0.34, [1800, 700, 380, 260], 480) * env(0.34, 0.015, 0.07)
    return finish(room(mix((unit(body), 1.0, 0), (unit(slap), 0.7, 0), (unit(crunch), 0.5, 0.015), (unit(wet), 0.6, 0.02)), 0.3, 0.1), 0.95, 1.8)


def block(k):
    wood = thump(0.25, 330 + 30 * k, 150, 0.01, 0.045) + 0.6 * band(noise(0.25), 200, 1500) * env(0.25, 0.001, 0.03)
    ring = metal(0.5, 780 + 120 * k, 12, 0.11, 0.9)
    return finish(room(mix((unit(wood), 1.0, 0), (unit(ring), 0.45, 0)), 0.3, 0.1), 0.85, 1.3)


def parry(k):
    ring = metal(1.3, 1150 + 170 * k, 16, 0.34, 0.94)
    high = metal(0.9, 3100 + 200 * k, 8, 0.2, 0.9)
    click = band(noise(0.05), 2500, 12000) * env(0.05, 0.0005, 0.006)
    body = thump(0.25, 260, 90, 0.02, 0.06)
    return finish(room(mix((unit(ring), 0.8, 0), (unit(high), 0.4, 0), (unit(click), 0.7, 0), (unit(body), 0.6, 0)), 0.7, 0.2, 700, 7000), 0.95, 1.2)


def parry_fail(k):
    return finish(mix((unit(sweep_noise(0.3, [900, 500, 250], 300) * bell(0.3, 0.1, 0.07)), 0.7, 0), (thump(0.25, 140, 80, 0.03, 0.06), 0.4, 0.05)), 0.55)


def throw(k):
    x = np.zeros(int(RATE * 0.5))
    x += sweep_noise(0.5, [500, 1500, 1000, 800], 380) * bell(0.5, 0.14, 0.1)
    flutter = 0.6 + 0.4 * np.sin(2 * np.pi * 21 * t(0.5))
    return finish(x * flutter, 0.75)


def catch(k):
    return finish(mix((unit(thump(0.2, 260, 120, 0.012, 0.04)), 1, 0), (unit(band(noise(0.1), 600, 2600) * env(0.1, 0.001, 0.015)), 0.5, 0), (unit(metal(0.3, 900, 7, 0.06)), 0.25, 0)), 0.7)


def counter(k):
    """Konter: tiefer Schlag, Klinge singt, die goldene Welle rauscht davon."""
    boom = thump(1.0, 170, 34, 0.045, 0.24)
    crack = band(noise(0.2), 900, 7000) * env(0.2, 0.0008, 0.022)
    ring = metal(1.2, 1450, 14, 0.3, 0.92)
    wave_noise = sweep_noise(0.8, [2600, 1500, 700, 300], 700) * env(0.8, 0.05, 0.2)
    return finish(room(mix((unit(boom), 1, 0), (unit(crack), 0.7, 0), (unit(ring), 0.35, 0), (unit(wave_noise), 0.6, 0.03)), 0.7, 0.2, 100, 5000), 0.97, 1.9)


def smash(k):
    """Hammer auf Sand und Stein."""
    boom = thump(0.8, 150 - 12 * k, 36, 0.035, 0.17)
    stone = np.zeros(int(RATE * 0.5))
    for _ in range(14):
        s = int(rng.uniform(0, 0.16) ** 1.2 * RATE)
        c = band(noise(0.045), 500, 4200) * env(0.045, 0.0006, 0.008)
        stone[s:s + len(c)] += c * rng.uniform(0.2, 1)
    dirt = band(noise(0.6), 900, 6000) * env(0.6, 0.03, 0.12)
    return finish(room(mix((unit(boom), 1, 0), (unit(stone), 0.6, 0.005), (unit(dirt), 0.28, 0.03)), 0.5, 0.15, 80, 2800), 0.96, 2.0)


def lift(k):
    """Himmelsfall: alles wird nach oben gerissen."""
    up = sweep_noise(1.0, [120, 300, 800, 1900], 260) * np.interp(t(1.0), [0, 0.15, 0.85, 1.0], [0, 0.6, 1, 0])
    hum = np.sin(2 * np.pi * np.cumsum(np.interp(t(1.0), [0, 1], [55, 165])) / RATE) * np.interp(t(1.0), [0, 0.1, 0.9, 1], [0, 0.7, 1, 0])
    return finish(room(mix((unit(up), 0.8, 0), (hum, 0.7, 0), (thump(0.6, 120, 40, 0.04, 0.15), 0.8, 0)), 0.6, 0.2), 0.9, 1.5)


def thunder(k):
    crack = band(noise(0.25), 1200, 9000) * env(0.25, 0.0008, 0.03)
    roll = band(noise(1.6), 40, 420) * (env(1.6, 0.02, 0.4) + 0.5 * bell(1.6, 0.55, 0.12))
    return finish(room(mix((unit(crack), 0.9, 0), (unit(roll), 1, 0.01), (thump(0.9, 110, 30, 0.04, 0.22), 0.7, 0)), 1.2, 0.25, 60, 2500), 0.95, 1.8)


def bow(k):
    twang = np.sin(2 * np.pi * (165 + 20 * k) * t(0.3) + 2.2 * np.sin(2 * np.pi * 31 * t(0.3)) * np.exp(-t(0.3) / 0.05)) * env(0.3, 0.001, 0.05)
    whistle = sweep_noise(0.45, [2400, 3300, 2600], 500) * bell(0.45, 0.13, 0.09)
    return finish(mix((unit(twang), 0.9, 0), (unit(whistle), 0.55, 0.02), (unit(band(noise(0.05), 900, 5000) * env(0.05, 0.0005, 0.008)), 0.5, 0)), 0.85)


def arrow_hit(k):
    thud = thump(0.2, 240 - 20 * k, 90, 0.012, 0.035)
    wood = band(noise(0.15), 500, 3500) * env(0.15, 0.0008, 0.016)
    shiver = np.sin(2 * np.pi * 95 * t(0.3)) * np.exp(-t(0.3) / 0.07) * (0.5 + 0.5 * np.sin(2 * np.pi * 34 * t(0.3)))
    return finish(mix((unit(thud), 1, 0), (unit(wood), 0.6, 0), (shiver, 0.3, 0.01)), 0.85, 1.4)


def ping(freq, sec=0.12, decay=0.035):
    """Heller, kurzer Glockenton (Alarm)."""
    x = t(sec)
    tone = np.sin(2 * np.pi * freq * x) + 0.45 * np.sin(2 * np.pi * freq * 2.01 * x) + 0.22 * np.sin(2 * np.pi * freq * 3.02 * x)
    return tone * np.minimum(1, x / 0.0015) * np.exp(-x / decay)


def arrow_alarm(k):
    """Ein Bogenschütze zielt: Pieptöne, die immer schneller und höher werden (wie ein Raketen-Alarm)."""
    parts = []
    start, gap = 0.0, 0.17
    for i in range(11):
        parts.append((ping(1050 + 62 * i), 0.55 + 0.045 * i, start))
        start += gap
        gap = max(0.05, gap * 0.8)
    return finish(mix(*parts), 0.85, 1.4)


def spear_alarm(k):
    """Ein Speerkämpfer stürmt los: Kriegsschrei, dazu Schritte, die schneller werden."""
    cry = voice(0.85, [150, 215, 250, 235], "a", 0.75, 0.2, 1.12) * np.interp(t(0.85), [0, 0.06, 0.6, 0.85], [0, 1, 0.9, 0])
    parts = [(unit(cry), 0.85, 0), (unit(brass(0.7, 196.0, 1, 0.05)), 0.3, 0)]
    start, gap = 0.05, 0.15
    for i in range(7):
        parts.append((thump(0.16, 170, 60, 0.015, 0.04), 0.7 + 0.05 * i, start))
        start += gap
        gap *= 0.86
    return finish(mix(*parts), 0.9, 1.6)


def tornado(k):
    """Wirbelsturm: Rauschen, das im Kreis läuft, mit tiefem Grollen."""
    d = 2.9
    x = t(d)
    spin = 0.62 + 0.38 * np.sin(2 * np.pi * np.cumsum(np.interp(x, [0, 0.5, d], [2.0, 5.5, 6.5])) / RATE)
    wind = unit(sweep_noise(d, [260, 700, 950, 900, 500, 200], 420)) * spin
    howl = unit(sweep_noise(d, [500, 1250, 1700, 1500, 700], 130)) * (1.3 - spin)
    low = unit(band(noise(d), 35, 140))
    shape = np.interp(x, [0, 0.25, d - 0.6, d], [0, 1, 0.9, 0])
    return finish(mix((wind * shape, 1.0, 0), (howl * shape, 0.35, 0), (low * shape, 0.6, 0)), 0.85, 1.3)


def stance_break(k):
    """Die Haltung des Riesen bricht: Stein und Eisen bersten, dann fällt er auf die Knie."""
    crack = band(noise(0.3), 700, 8000) * env(0.3, 0.0008, 0.04)
    ring = metal(1.8, 620, 18, 0.5, 0.95)
    boom = thump(1.4, 140, 30, 0.06, 0.35)
    return finish(room(mix((unit(crack), 0.9, 0), (unit(ring), 0.55, 0), (unit(boom), 1, 0.02), (thump(1.0, 100, 34, 0.05, 0.25), 0.9, 0.5)), 1.0, 0.25, 80, 4000), 0.97, 1.9)


def ready(k):
    """Eine Fähigkeit ist wieder bereit."""
    return finish(room(mix((pluck(587.3, 0.5, 0.8), 0.6, 0), (pluck(880, 0.6, 0.8), 0.7, 0.07)), 0.4, 0.2), 0.5)


def cut(k):
    """Ein Schnitt der Geisterklinge: kurzes, hohes Zischen mit etwas Stahl."""
    air = sweep_noise(0.22, [1800 + 300 * k, 5200 + 400 * k, 3000], 900) * bell(0.22, 0.05, 0.03)
    ring = metal(0.35, 2600 + 260 * k, 8, 0.07, 0.9)
    return finish(mix((unit(air), 1, 0), (unit(ring), 0.3, 0.02)), 0.75)


def cuts_open(k):
    """Alle Schnitte öffnen sich: ein Riss, viele Klingen, dann ein tiefer Schlag."""
    parts = [(unit(cut(j % 3)), 0.5, 0.012 * j) for j in range(9)]
    boom = thump(1.1, 150, 32, 0.05, 0.26)
    glass = metal(1.4, 1900, 16, 0.4, 0.95)
    tear = sweep_noise(0.5, [6000, 2500, 700], 1500) * env(0.5, 0.004, 0.09)
    return finish(room(mix(*parts, (unit(boom), 1, 0.05), (unit(glass), 0.35, 0.03), (unit(tear), 0.8, 0.02)), 0.8, 0.22, 100, 6000), 0.97, 1.8)


def hush(k):
    """Stille vor dem Schnitt: ein einzelner, singender Ton, der angesaugt wird."""
    d = 0.42
    suck = sweep_noise(d, [900, 2200, 4800], 700) * np.interp(t(d), [0, d * 0.92, d], [0, 1, 0]) ** 2
    ring = np.sin(2 * np.pi * 1760 * t(d)) * np.interp(t(d), [0, d * 0.9, d], [0.05, 0.6, 0])
    return finish(mix((unit(suck), 1, 0), (ring, 0.35, 0)), 0.6)


def legion(k):
    """Eine Reihe Geisterschilde marschiert los: Schritt, Schildschlag und ein tiefer Chor."""
    step_ = mix(*[(thump(0.3, 110, 45, 0.02, 0.07), 0.9, 0.02 * j) for j in range(3)])
    clang = metal(0.9, 420, 12, 0.2, 0.9)
    choir = voice(1.1, [110, 110, 104], "o", 0.1, 0.15, 1.2) * np.interp(t(1.1), [0, 0.08, 0.5, 1.1], [0, 1, 0.6, 0])
    choir2 = voice(1.1, [165, 165, 156], "o", 0.1, 0.15, 1.1) * np.interp(t(1.1), [0, 0.08, 0.5, 1.1], [0, 1, 0.6, 0])
    return finish(room(mix((unit(step_), 1, 0), (unit(clang), 0.45, 0), (unit(choir), 0.4, 0.02), (unit(choir2), 0.3, 0.02)), 0.8, 0.3, 80, 4000), 0.92, 1.5)


def zap(k):
    """Kleiner Blitz: Knistern und ein kurzer Knall."""
    d = 0.28
    crackle = band(noise(d), 1500, 11000) * (rng.random(int(RATE * d)) > 0.55) * env(d, 0.001, 0.05)
    buzz = np.sign(np.sin(2 * np.pi * (96 + 20 * k) * t(d))) * band(noise(d), 400, 3500) * env(d, 0.001, 0.06)
    return finish(mix((unit(crackle), 1, 0), (unit(buzz), 0.7, 0), (thump(0.2, 220, 70, 0.015, 0.04), 0.6, 0)), 0.8, 1.6)


def blink(k):
    """Blitzschritt: ein Sog und ein peitschender Knall."""
    d = 0.4
    whip = sweep_noise(d, [500, 3800, 1200, 300], 900) * bell(d, 0.09, 0.05)
    crackle = band(noise(d), 2500, 12000) * (rng.random(int(RATE * d)) > 0.6) * env(d, 0.02, 0.07)
    return finish(room(mix((unit(whip), 1, 0), (unit(crackle), 0.5, 0.02), (thump(0.3, 160, 50, 0.03, 0.08), 0.6, 0.05)), 0.4, 0.15), 0.88, 1.4)


def storm(k):
    """Blitzsturm: langes Donnergrollen, das anschwillt."""
    d = 3.6
    x = t(d)
    low = unit(band(noise(d), 28, 170))
    mid = unit(band(noise(d), 170, 900)) * (0.4 + 0.6 * np.abs(unit(band(noise(d), 0, 5))))
    shape = np.interp(x, [0, 0.5, d - 0.9, d], [0, 1, 0.9, 0])
    return finish(mix((low * shape, 1, 0), (mid * shape, 0.45, 0)), 0.85, 1.6)


def dome(k):
    """Kuppel: ein warmer, glasiger Klang geht auf."""
    d = 1.3
    x = t(d)
    tone = sum(np.sin(2 * np.pi * f * x + j) * g for j, (f, g) in enumerate([(220, 1), (330, 0.7), (440, 0.55), (661, 0.3), (883, 0.2)]))
    shape = np.interp(x, [0, 0.07, 0.35, d], [0, 1, 0.55, 0])
    air = sweep_noise(0.6, [400, 1800, 900], 500) * bell(0.6, 0.16, 0.12)
    return finish(room(mix((unit(tone) * shape, 1, 0), (unit(air), 0.5, 0)), 0.8, 0.25), 0.75)


def soul(k):
    """Seele: ein kurzer, heller Hauch."""
    d = 0.7
    sigh = voice(d, [520 + 60 * k, 640 + 60 * k, 430], "u", 0.0, 0.9, 0.8) * bell(d, 0.22, 0.13)
    return finish(room(unit(sigh), 0.8, 0.4, 500, 5000), 0.55)


def surf(k):
    """Schild auf Sand: langes Zischen mit Knirschen."""
    d = 3.0
    hiss = unit(band(noise(d), 900, 7500)) * (0.75 + 0.25 * unit(band(noise(d), 0, 9)))
    grit = unit(band(noise(d), 120, 600))
    shape = np.interp(t(d), [0, 0.1, d - 0.5, d], [0, 1, 0.8, 0])
    return finish(mix((hiss * shape, 0.7, 0), (grit * shape, 0.7, 0), (metal(0.6, 700, 8, 0.12, 0.9), 0.12, 0)), 0.7, 1.2)


def body_fall(k):
    sand = band(noise(0.3), 500, 4000) * env(0.3, 0.004, 0.05)
    return finish(mix((thump(0.3, 130 - 10 * k, 50, 0.02, 0.06), 1, 0), (unit(sand), 0.5, 0.005)), 0.8, 1.3)


def dash(k):
    x = sweep_noise(0.5, [250, 1500, 900, 300], 600) * bell(0.5, 0.13, 0.1)
    sand = band(noise(0.35), 1800, 7000) * env(0.35, 0.02, 0.08)
    return finish(mix((unit(x), 1, 0), (unit(sand), 0.35, 0.02), (thump(0.2, 130, 60, 0.02, 0.05), 0.5, 0)), 0.8)


def slam(k):
    boom = thump(1.1, 130, 32, 0.05, 0.28)
    crack = band(noise(0.3), 200, 4000) * env(0.3, 0.001, 0.035)
    dirt = band(noise(0.9), 700, 5000) * env(0.9, 0.04, 0.2)
    return finish(room(mix((unit(boom), 1, 0), (unit(crack), 0.7, 0), (unit(dirt), 0.3, 0.03)), 0.7, 0.18, 80, 2500), 0.97, 2.0)


def hurt(k):
    v = voice(0.34, [165 - 10 * k, 190 - 8 * k, 120 - 6 * k], "ao"[k % 2], 0.55, 0.2, 1.08) * env(0.34, 0.015, 0.1)
    impact = thump(0.25, 170, 60, 0.02, 0.06)
    return finish(mix((unit(v), 0.8, 0.01), (unit(impact), 0.8, 0)), 0.85, 1.3)


def death_player(k):
    v = voice(1.3, [170, 210, 150, 95, 70], "a", 0.8, 0.25, 1.1) * env(1.3, 0.03, 0.5)
    return finish(room(v, 0.9, 0.3), 0.9, 1.4)


def enemy_die(k):
    base = [190, 150, 230, 130, 170, 205][k]
    d = [0.5, 0.7, 0.42, 0.8, 0.6, 0.55][k]
    v = voice(d, [base * 1.1, base * 1.35, base * 0.9, base * 0.62], "aoeaeo"[k], 0.5 + 0.08 * (k % 3), 0.3, 1.0 + 0.04 * (k % 4)) * env(d, 0.02, d * 0.35)
    return finish(room(v, 0.4, 0.2), 0.7)


def enemy_shout(k):
    base = [170, 140, 200][k]
    v = voice(0.5, [base, base * 1.4, base * 1.3, base * 0.9], "aeo"[k], 0.6, 0.25, 1.05) * env(0.5, 0.03, 0.2)
    return finish(room(v, 0.4, 0.2), 0.7)


def roar(k):
    a = voice(1.5, [105, 150, 165, 140, 85], "a", 0.95, 0.4, 1.22)
    b = voice(1.5, [52, 76, 82, 70, 45], "o", 0.9, 0.3, 1.3)
    e = np.interp(t(1.5), [0, 0.09, 0.7, 1.5], [0, 1, 0.8, 0])
    boom = thump(1.0, 90, 35, 0.06, 0.3)
    return finish(room(mix((unit(a) * e, 0.8, 0), (unit(b) * e, 0.7, 0), (boom, 0.6, 0)), 1.0, 0.3), 0.95, 2.0)


def heartbeat(k):
    return finish(mix((thump(0.3, 75, 42, 0.03, 0.07), 1, 0), (thump(0.3, 65, 38, 0.03, 0.06), 0.7, 0.21)), 0.8)


# --- Arena -------------------------------------------------------------------------------------

def brass(sec, freq, gain=1.0, swell=0.12):
    x = t(sec)
    vib = 1 + 0.004 * np.sin(2 * np.pi * 5.2 * x) * np.minimum(1, x / 0.5)
    phase = 2 * np.pi * np.cumsum(freq * vib) / RATE
    level = np.interp(x, [0, swell, sec * 0.75, sec], [0, 1, 0.85, 0])
    out = np.zeros_like(x)
    for h in range(1, 16):
        if freq * h > 9000:
            break
        out += np.sin(phase * h + 0.3 * h) * level ** (0.6 + h * 0.22) / h ** 0.95
    return out * gain


def horn(k):
    # Welle beginnt: zwei Rufe, der zweite höher
    a = brass(0.55, 146.8) + 0.7 * brass(0.55, 220.0)
    b = brass(1.5, 220.0) + 0.7 * brass(1.5, 293.7)
    return finish(room(mix((unit(a), 0.8, 0), (unit(b), 1, 0.5)), 1.5, 0.35, 150, 3500), 0.85, 1.2)


def horn_boss(k):
    a = brass(1.0, 73.4) + 0.8 * brass(1.0, 110.0)
    b = brass(2.4, 69.3) + 0.8 * brass(2.4, 103.8) + 0.5 * brass(2.4, 138.6)
    return finish(room(mix((unit(a), 0.8, 0), (unit(b), 1, 0.9), (thump(1.5, 80, 30, 0.08, 0.5), 0.7, 0.9)), 2.0, 0.4, 80, 2500), 0.92, 1.6)


def fanfare(k):
    notes = [(293.7, 0, 0.28), (293.7, 0.24, 0.2), (293.7, 0.4, 0.2), (440, 0.56, 0.5), (392, 1.0, 0.25), (440, 1.22, 0.25), (587.3, 1.45, 2.0)]
    parts = []
    for f, start, d in notes:
        parts.append((brass(d + 0.12, f, 1, 0.04), 0.5, start))
        parts.append((brass(d + 0.12, f * 0.5, 1, 0.04), 0.5, start))
    for f in (220.0, 370.0):
        parts.append((brass(2.1, f, 1, 0.08), 0.35, 1.45))
    parts.append((thump(1.0, 110, 45, 0.05, 0.3), 0.8, 1.45))
    return finish(room(mix(*parts), 1.6, 0.35, 200, 5000), 0.85, 1.2)


def gong(k):
    x = metal(4.0, 92, 26, 1.7, 0.95) * np.interp(t(4.0), [0, 0.03, 4], [0.4, 1, 1])
    return finish(room(mix((unit(x), 1, 0), (thump(1.2, 70, 38, 0.08, 0.4), 0.6, 0)), 1.5, 0.25, 60, 3000), 0.9, 1.2)


def gate(k):
    x = np.zeros(int(RATE * 1.5))
    for i in range(20):
        c = metal(0.16, rng.uniform(380, 1100), 9, 0.035) + 0.5 * band(noise(0.16), 300, 2500) * env(0.16, 0.001, 0.02)
        s = int((i * 0.064 + rng.uniform(0, 0.015)) * RATE)
        x[s:s + len(c)] += unit(c) * rng.uniform(0.5, 1)
    grind = band(noise(1.5), 90, 600) * np.interp(t(1.5), [0, 0.1, 1.2, 1.5], [0, 1, 0.8, 0])
    return finish(room(mix((unit(x), 0.7, 0), (unit(grind), 0.5, 0), (thump(0.4, 100, 45, 0.03, 0.1), 0.8, 1.3)), 0.8, 0.25), 0.8)


def crowd_voices(sec, count, low, high, vowels, shape, rough=0.3, loop=False):
    n = int(RATE * sec)
    out = np.zeros(n)
    for _ in range(count):
        d = rng.uniform(*shape)
        f = rng.uniform(low, high)
        curve = [f * rng.uniform(0.9, 1.1), f * rng.uniform(1.05, 1.35), f * rng.uniform(1.0, 1.25), f * rng.uniform(0.75, 1.0)]
        v = voice(d, curve, vowels[rng.integers(len(vowels))], rough * rng.uniform(0.3, 1), 0.35, rng.uniform(0.82, 1.1))
        v = unit(v) * np.sin(np.linspace(0, np.pi, len(v))) ** 0.7 * rng.uniform(0.25, 1.0) ** 2
        s = int(rng.uniform(0, n))
        if loop:
            idx = (s + np.arange(len(v))) % n
            np.add.at(out, idx, v)
        else:
            e = min(n, s + len(v))
            out[s:e] += v[:e - s]
    return out


def claps(sec, count):
    n = int(RATE * sec)
    out = np.zeros(n)
    clap = band(noise(0.04), 900, 4500) * env(0.04, 0.0005, 0.006)
    for _ in range(count):
        s = rng.integers(0, n - len(clap))
        out[s:s + len(clap)] += clap * rng.uniform(0.1, 1)
    return out


def cheer(k):
    d = 2.6
    a = crowd_voices(d, 150, 140, 420, "aaeo", (0.8, 1.7), 0.35)
    air = band(noise(d), 500, 3500)
    level = np.interp(t(d), [0, 0.18, 0.8, d], [0, 1, 0.75, 0])
    return finish(room(mix((unit(a), 1, 0), (unit(air), 0.14, 0), (unit(claps(d, 900)), 0.25, 0)) * level, 1.0, 0.35), 0.85, 1.5)


def cheer_big(k):
    d = 5.0
    a = crowd_voices(d, 340, 130, 480, "aaeo", (1.0, 2.4), 0.4)
    level = np.interp(t(d), [0, 0.25, 2.8, d], [0, 1, 0.9, 0])
    whistles = np.zeros(int(RATE * d))
    for _ in range(7):
        f0 = rng.uniform(1900, 2700)
        w = np.sin(2 * np.pi * np.cumsum(np.interp(t(0.5), [0, 0.2, 0.5], [f0, f0 * 1.35, f0 * 0.95])) / RATE) * bell(0.5, 0.25, 0.12)
        s = rng.integers(0, int(RATE * (d - 0.8)))
        whistles[s:s + len(w)] += w
    return finish(room(mix((unit(a), 1, 0), (unit(whistles), 0.09, 0), (unit(claps(d, 2600)), 0.3, 0)) * level, 1.2, 0.35), 0.9, 1.6)


def boo(k):
    d = 2.4
    a = crowd_voices(d, 130, 90, 190, "uuo", (1.2, 2.2), 0.25)
    level = np.interp(t(d), [0, 0.4, 1.4, d], [0, 1, 0.8, 0])
    return finish(room(unit(a) * level, 1.0, 0.35, 150, 2000), 0.8, 1.4)


def gasp(k):
    d = 1.3
    a = crowd_voices(d, 90, 150, 330, "oou", (0.5, 1.0), 0.1)
    breath = band(noise(d), 900, 4000)
    level = np.interp(t(d), [0, 0.12, 0.5, d], [0, 1, 0.5, 0])
    return finish(room(mix((unit(a), 1, 0), (unit(breath), 0.4, 0)) * level, 0.9, 0.3), 0.75)


def crowd_calm(k):
    """Gemurmel (Schleife, 12 s)."""
    d = 12.0
    a = crowd_voices(d, 620, 95, 260, "aoeu", (0.25, 0.8), 0.15, True)
    n = len(a)
    bed = np.fft.irfft(np.fft.rfft(rng.standard_normal(n)) * np.interp(np.fft.rfftfreq(n, 1 / RATE), [0, 120, 400, 1400, 4000, 22050], [0, 0.5, 1, 0.4, 0.05, 0]), n)
    return finish(mix((unit(a), 0.8, 0), (unit(bed), 0.35, 0)), 0.7, 1.2, True)


def crowd_wild(k):
    """Tobendes Publikum (Schleife, 12 s)."""
    d = 12.0
    a = crowd_voices(d, 760, 130, 430, "aaeo", (0.6, 1.9), 0.4, True)
    n = len(a)
    bed = np.fft.irfft(np.fft.rfft(rng.standard_normal(n)) * np.interp(np.fft.rfftfreq(n, 1 / RATE), [0, 200, 700, 2200, 6000, 22050], [0, 0.4, 1, 0.6, 0.08, 0]), n)
    return finish(mix((unit(a), 1, 0), (unit(bed), 0.25, 0)), 0.75, 1.4, True)


def step(k):
    x = band(noise(0.16), 700 + 100 * k, 5200) * env(0.16, 0.012, 0.03)
    grains = np.zeros(int(RATE * 0.16))
    for _ in range(12):
        s = rng.integers(0, int(RATE * 0.1))
        g = band(noise(0.012), 2000, 9000) * env(0.012, 0.0005, 0.003)
        grains[s:s + len(g)] += g * rng.uniform(0.2, 1)
    return finish(mix((unit(x), 0.8, 0), (unit(grains), 0.4, 0), (thump(0.12, 95, 55, 0.02, 0.03), 0.6, 0)), 0.5)


# --- Riese -------------------------------------------------------------------------------------

def giant_step(k):
    return finish(room(mix((thump(0.7, 85 - 6 * k, 28, 0.05, 0.16), 1, 0), (unit(band(noise(0.4), 150, 1800) * env(0.4, 0.004, 0.06)), 0.4, 0)), 0.5, 0.15, 60, 1500), 0.9, 1.8)


def giant_roar(k):
    d = 2.6 if k == 0 else 1.1
    a = voice(d, [48, 74, 88, 80, 52, 40] if k == 0 else [60, 84, 58], "a", 1.0, 0.5, 1.75)
    b = voice(d, [96, 146, 172, 160, 104, 80] if k == 0 else [118, 170, 116], "o", 0.9, 0.4, 1.6)
    e = np.interp(t(d), [0, 0.14, d * 0.6, d], [0, 1, 0.85, 0])
    return finish(room(mix((unit(a) * e, 1, 0), (unit(b) * e, 0.5, 0), (unit(band(noise(d), 60, 260)) * e, 0.3, 0)), 1.4, 0.35, 80, 2500), 0.97, 2.4)


def giant_inhale(k):
    """Tief Luft holen: Der Atem zieht an, kurz vor dem Schrei Stille."""
    d = 1.4
    x = sweep_noise(d, [140, 260, 520, 980, 1500], 420) * np.interp(t(d), [0, 0.15, 1.15, 1.25, d], [0, 0.25, 1, 0, 0])
    v = voice(d, [44, 52, 66, 80], "o", 1.0, 0.7, 1.75) * np.interp(t(d), [0, 0.3, 1.15, 1.25, d], [0, 0.5, 1, 0, 0])
    return finish(room(mix((unit(x), 0.8, 0), (unit(v), 0.6, 0)), 0.8, 0.25, 80, 4000), 0.85, 1.6)


def giant_bellow(k):
    """Betäubungsschrei: Brüllen mit Druckwelle und Klirren in den Ohren."""
    d = 2.2
    a = voice(d, [70, 104, 112, 96, 60, 44], "a", 1.0, 0.6, 1.7)
    b = voice(d, [140, 208, 224, 192, 120, 88], "a", 1.0, 0.5, 1.5)
    e = np.interp(t(d), [0, 0.03, d * 0.45, d], [0, 1, 0.8, 0])
    boom = thump(1.4, 95, 26, 0.09, 0.5)
    crack = band(noise(0.35), 300, 5000) * env(0.35, 0.002, 0.07)
    return finish(room(mix((unit(a) * e, 1, 0), (unit(b) * e, 0.6, 0), (unit(boom), 1.1, 0), (unit(crack), 0.6, 0)), 1.6, 0.4, 60, 3500), 0.98, 2.8)


def stunned(k):
    """Betäubt: Pfeifen im Ohr, dumpfer Herzschlag darunter."""
    d = 2.0
    x = t(d)
    tone = (np.sin(2 * np.pi * 3150 * x) + 0.5 * np.sin(2 * np.pi * 3172 * x)) * np.interp(x, [0, 0.02, 0.7, d], [0, 1, 0.45, 0])
    beats = mix((unit(thump(0.5, 80, 38, 0.05, 0.14)), 1, 0.0), (unit(thump(0.5, 80, 38, 0.05, 0.14)), 0.8, 0.55), (unit(thump(0.5, 80, 38, 0.05, 0.14)), 0.6, 1.1))
    return finish(mix((tone, 0.22, 0), (beats, 1.0, 0)), 0.8, 1.4)


def giant_grunt(k):
    v = voice(0.6, [70 + 8 * k, 92, 55], "ao"[k % 2], 0.9, 0.4, 1.7) * env(0.6, 0.03, 0.2)
    return finish(room(v, 0.7, 0.3, 80, 2500), 0.85, 1.6)


def giant_swing(k):
    x = sweep_noise(0.9, [90, 260, 720, 380, 110], 260) * bell(0.9, 0.42, 0.2)
    return finish(mix((unit(x), 1, 0), (unit(sweep_noise(0.9, [40, 90, 130, 60], 60) * bell(0.9, 0.42, 0.22)), 0.8, 0)), 0.9, 1.3)


def giant_fall(k):
    parts = [(thump(1.6, 90, 24, 0.09, 0.5), 1, 0.0), (unit(band(noise(1.4), 100, 3000) * env(1.4, 0.01, 0.3)), 0.6, 0), (thump(0.9, 70, 28, 0.05, 0.2), 0.6, 0.28)]
    return finish(room(mix(*parts), 1.6, 0.3, 50, 2000), 0.98, 2.2)


def rock_hit(k):
    x = np.zeros(int(RATE * 0.9))
    for _ in range(24):
        s = int(rng.uniform(0, 0.4) ** 1.4 * RATE)
        c = band(noise(0.05), 400, 4500) * env(0.05, 0.0008, 0.009)
        x[s:s + len(c)] += c * rng.uniform(0.2, 1)
    return finish(room(mix((thump(0.9, 150, 38, 0.03, 0.2), 1, 0), (unit(x), 0.8, 0)), 0.8, 0.2, 60, 2500), 0.95, 1.9)


# --- Magie, Karten, Anzeigen -------------------------------------------------------------------

def spell(k):
    x = t(0.9)
    f = np.interp(x, [0, 0.9], [420, 880]) * (1 + 0.02 * np.sin(2 * np.pi * 7 * x))
    ph = 2 * np.pi * np.cumsum(f) / RATE
    tone = np.sin(ph) + 0.5 * np.sin(ph * 1.5) + 0.3 * np.sin(ph * 2.02)
    return finish(room(mix((tone * bell(0.9, 0.4, 0.24), 0.5, 0), (unit(sweep_noise(0.9, [800, 3500, 5000], 900) * bell(0.9, 0.5, 0.22)), 0.3, 0)), 0.9, 0.35, 400, 6000), 0.55)


def curse(k):
    x = t(1.1)
    f = np.interp(x, [0, 1.1], [330, 110])
    ph = 2 * np.pi * np.cumsum(f) / RATE
    tone = np.sin(ph) + 0.6 * np.sin(ph * 1.06) + 0.4 * np.sin(ph * 1.414)
    v = voice(1.1, [90, 80, 60], "u", 0.5, 0.6, 1.3)
    return finish(room(mix((tone * env(1.1, 0.04, 0.35), 0.6, 0), (unit(v) * env(1.1, 0.05, 0.4), 0.5, 0)), 1.0, 0.35, 150, 3000), 0.65)


def orb(k):
    x = t(0.22)
    f = 880.0
    return finish((np.sin(2 * np.pi * f * x) + 0.35 * np.sin(2 * np.pi * f * 2.76 * x) * np.exp(-x / 0.02)) * env(0.22, 0.002, 0.05), 0.5)


def pluck(freq, sec=1.2, bright=0.5):
    """Gezupfte Saite (Karplus-Strong), für Leier und Karten."""
    n = int(RATE * sec)
    p = int(RATE / freq)
    buf = band(rng.standard_normal(max(p, 64)), 0, 9000 * bright + 1500)[:p]
    out = np.zeros(n)
    # Blockweise: jede Periode ist die leicht geglättete vorige.
    cur = buf - np.mean(buf)
    for s in range(0, n, p):
        e = min(n, s + p)
        out[s:e] = cur[:e - s]
        cur = 0.4985 * (cur + np.roll(cur, 1))
    return unit(out) * np.minimum(1, t(sec) / 0.002)


def level_up(k):
    parts = [(pluck(f, 1.6, 0.8), 0.5, i * 0.075) for i, f in enumerate([293.7, 440, 587.3, 740, 880])]
    parts.append((brass(1.1, 293.7, 1, 0.1), 0.18, 0.28))
    return finish(room(mix(*parts), 1.0, 0.3, 400, 6000), 0.7)


def card_hover(k):
    return finish(pluck(440, 0.25, 0.4) * env(0.25, 0.001, 0.05), 0.35)


def card_pick(k):
    return finish(room(mix((pluck(293.7, 1.0, 0.7), 0.6, 0), (pluck(440, 1.0, 0.7), 0.6, 0.04), (unit(metal(0.5, 1400, 6, 0.12)), 0.15, 0), (thump(0.3, 140, 70, 0.02, 0.06), 0.6, 0)), 0.6, 0.25), 0.7)


def click(k):
    return finish(mix((thump(0.08, 420, 220, 0.008, 0.015), 1, 0), (unit(band(noise(0.03), 1500, 6000) * env(0.03, 0.0005, 0.004)), 0.4, 0)), 0.5)


def gift(k):
    if k == 0:  # landet im Sand
        return finish(mix((thump(0.3, 160, 80, 0.02, 0.05), 1, 0), (unit(band(noise(0.3), 1500, 7000) * env(0.3, 0.004, 0.05)), 0.5, 0)), 0.7)
    parts = [(pluck(f, 1.2, 0.9), 0.5, i * 0.06) for i, f in enumerate([440, 554.4, 659.3, 880])]
    return finish(room(mix(*parts), 0.9, 0.3, 500, 7000), 0.7)


def combo(k):
    """Serie steigt eine Stufe: Trommel + Akkord, jede Stufe höher."""
    f = [220, 261.6, 293.7, 349.2, 440][k]
    return finish(room(mix((drum_low(0.6), 1, 0), (brass(0.5, f, 1, 0.03), 0.35, 0), (brass(0.5, f * 1.5, 1, 0.03), 0.25, 0)), 0.8, 0.25), 0.75, 1.3)


def low_favor(k):
    return finish(room(mix((drum_low(0.5), 1, 0), (drum_low(0.5), 0.8, 0.28)), 0.6, 0.2), 0.7)


# --- Musik (alle Ebenen gleich lang, laufen gleichzeitig und werden ein- und ausgeblendet) ------

BPM = 112.0
BEAT = 60.0 / BPM
BARS = 16
LENGTH = BARS * 4 * BEAT


def drum_low(sec=0.9):
    return unit(mix((thump(sec, 120, 48, 0.04, 0.2), 1, 0), (unit(band(noise(0.08), 200, 1800) * env(0.08, 0.001, 0.012)), 0.25, 0)))


def drum_mid():
    return unit(mix((thump(0.35, 240, 125, 0.02, 0.07), 1, 0), (unit(band(noise(0.1), 500, 3000) * env(0.1, 0.001, 0.018)), 0.4, 0)))


def drum_rim():
    return unit(mix((unit(band(noise(0.06), 1500, 6500) * env(0.06, 0.0005, 0.009)), 1, 0), (thump(0.06, 700, 500, 0.01, 0.012), 0.6, 0)))


def shaker():
    return unit(band(noise(0.09), 5000, 13000) * env(0.09, 0.02, 0.018))


class Track:
    def __init__(self, length=None):
        self.n = int(RATE * (length or LENGTH))
        self.x = np.zeros(self.n)

    def add(self, sound, beat, gain):
        s = int(beat * BEAT * RATE)
        idx = (s + np.arange(len(sound))) % self.n  # Ausklang läuft in den Anfang: nahtlose Schleife
        np.add.at(self.x, idx, sound * gain)

    def wet(self, amount=0.2, sec=1.6):
        tail = band(noise(sec), 200, 3500) * np.exp(-t(sec) / (sec * 0.25))
        full = np.zeros(self.n)
        full[:len(tail)] = tail
        w = np.fft.irfft(np.fft.rfft(self.x) * np.fft.rfft(full), self.n)
        self.x = self.x + unit(w) * np.max(np.abs(self.x)) * amount
        return self


D2, A2, BB2, C3, D3, EB3, FS3, G3, A3, BB3, C4, D4, EB4, FS4, G4, A4 = (73.42, 110.0, 116.54, 130.81, 146.83, 155.56, 185.0, 196.0, 220.0, 233.08, 261.63, 293.66, 311.13, 369.99, 392.0, 440.0)


def drone(beats, freq):
    sec = beats * BEAT + 0.6
    x = t(sec)
    out = np.zeros_like(x)
    for detune in (-0.35, 0.0, 0.3):
        ph = 2 * np.pi * (freq + detune) * x
        for h in range(1, 9):
            out += np.sin(ph * h + detune * h) / h ** 1.35
    out *= np.interp(x, [0, 0.8, sec - 0.9, sec], [0, 1, 1, 0]) * (1 + 0.12 * np.sin(2 * np.pi * 0.23 * x))
    return unit(out)


def music_calm(k):
    """Grundstimmung: Bordun, tiefe Trommel, Leier (phrygisch-dominant, klingt antik)."""
    m = Track()
    for bar in range(0, BARS, 4):
        root = [D2, D2, C3 / 2, BB2 / 2][bar // 4]
        m.add(drone(16, root), bar * 4, 0.34)
        m.add(drone(16, root * 1.5), bar * 4, 0.16)
    for bar in range(BARS):
        m.add(drum_low(), bar * 4, 0.7)
        m.add(drum_low(), bar * 4 + 2.5, 0.4)
        m.add(drum_mid(), bar * 4 + 3.5, 0.18)
    melody = [(0, D4), (1, EB4), (2, FS4), (3.5, EB4), (4, D4), (6, C4), (7, D4), (8, FS4), (9, G4), (10, A4), (11.5, G4), (12, FS4), (14, EB4), (15, D4)]
    for start in (0, 32):
        for beat, f in melody:
            m.add(pluck(f, 1.8, 0.55), start + beat, 0.24)
            m.add(pluck(f / 2, 1.8, 0.4), start + beat, 0.12)
    for beat, f in [(16, A3), (18, BB3), (20, A3), (22, G3), (24, FS3), (26, EB3), (28, D3), (48, D4), (50, C4), (52, BB3), (54, A3), (56, G3), (58, FS3), (60, D3)]:
        m.add(pluck(f, 2.4, 0.5), beat, 0.26)
    return finish(m.wet(0.25).x, 0.75, 1.1, True)


def music_battle(k):
    """Kampf: treibende Trommeln und gezupftes Ostinato."""
    m = Track()
    for bar in range(BARS):
        b = bar * 4
        for beat, g in [(0, 1.0), (0.75, 0.55), (1.5, 0.75), (2, 0.9), (2.75, 0.55), (3.5, 0.7)]:
            m.add(drum_low(0.5), b + beat, g * 0.62)
        for beat, g in [(1, 0.8), (1.25, 0.35), (3, 0.85), (3.25, 0.3), (3.75, 0.5)]:
            m.add(drum_mid(), b + beat, g * 0.5)
        for e in range(8):
            m.add(shaker(), b + e * 0.5, 0.12 if e % 2 else 0.07)
        if bar % 4 == 3:
            for s in range(8):
                m.add(drum_mid(), b + 2 + s * 0.25, 0.2 + 0.05 * s)
        root = [D3, D3, C3, BB2][bar // 4 % 4]
        for s, step_ in enumerate([1, 1, 1.0595, 1, 1.2599, 1, 1.0595, 1]):
            m.add(pluck(root * step_, 0.5, 0.35), b + s * 0.5, 0.2)
    return finish(m.wet(0.14, 1.0).x, 0.8, 1.5, True)


def music_boss(k):
    """Riese: tiefe Hörner und schwere Schläge über dem Kampf."""
    m = Track()
    line = [(0, D2, 3), (3, EB3 / 2, 1), (4, D2, 4), (8, D2, 3), (11, FS3 / 2, 1), (12, EB3 / 2, 4), (16, C3 / 2, 3), (19, D2, 1), (20, EB3 / 2, 4), (24, BB2 / 2, 4), (28, C3 / 2, 4)]
    for start in (0, 32):
        for beat, f, d in line:
            m.add(brass(d * BEAT + 0.15, f, 1, 0.1), start + beat, 0.5)
            m.add(brass(d * BEAT + 0.15, f * 2, 1, 0.12), start + beat, 0.35)
            m.add(brass(d * BEAT + 0.15, f * 3, 1, 0.16), start + beat, 0.16)
    big = unit(mix((drum_low(1.2), 1, 0), (unit(thump(1.2, 70, 30, 0.06, 0.35)), 0.8, 0)))
    for bar in range(BARS):
        m.add(big, bar * 4, 1.0)
        m.add(big, bar * 4 + 1.5, 0.6)
        m.add(big, bar * 4 + 3, 0.7)
    for beat, f in [(32, D4), (36, EB4), (40, FS4), (44, G4), (48, A4), (52, G4), (56, FS4), (60, EB4)]:
        m.add(brass(4 * BEAT + 0.1, f, 1, 0.3), beat, 0.22)
    return finish(m.wet(0.22).x, 0.8, 1.4, True)


ALL = {
    "swing": (swing, 3), "swing_heavy": (swing_heavy, 1), "enemy_swing": (enemy_swing, 3), "hit": (hit, 4), "kill": (kill, 4),
    "block": (block, 3), "parry": (parry, 2), "parry_fail": (parry_fail, 1), "throw": (throw, 1), "catch": (catch, 1), "counter": (counter, 1),
    "smash": (smash, 2), "lift": (lift, 1), "thunder": (thunder, 2), "bow": (bow, 2), "arrow_hit": (arrow_hit, 2), "body_fall": (body_fall, 3),
    "dash": (dash, 1), "slam": (slam, 1), "hurt": (hurt, 3), "death_player": (death_player, 1), "enemy_die": (enemy_die, 6),
    "enemy_shout": (enemy_shout, 3), "roar": (roar, 1), "heartbeat": (heartbeat, 1), "horn": (horn, 1), "horn_boss": (horn_boss, 1),
    "fanfare": (fanfare, 1), "gong": (gong, 1), "gate": (gate, 1), "cheer": (cheer, 3), "cheer_big": (cheer_big, 1), "boo": (boo, 1),
    "gasp": (gasp, 1), "crowd_calm": (crowd_calm, 1), "crowd_wild": (crowd_wild, 1), "step": (step, 4), "giant_step": (giant_step, 2),
    "giant_roar": (giant_roar, 2), "giant_grunt": (giant_grunt, 3), "giant_swing": (giant_swing, 1), "giant_fall": (giant_fall, 1),
    "giant_inhale": (giant_inhale, 1), "giant_bellow": (giant_bellow, 1), "stunned": (stunned, 1),
    "rock_hit": (rock_hit, 1), "spell": (spell, 1), "curse": (curse, 1), "orb": (orb, 1), "level_up": (level_up, 1),
    "card_hover": (card_hover, 1), "card_pick": (card_pick, 1), "click": (click, 1), "gift": (gift, 2), "combo": (combo, 5),
    "arrow_alarm": (arrow_alarm, 1), "spear_alarm": (spear_alarm, 1), "tornado": (tornado, 1), "stance_break": (stance_break, 1), "ready": (ready, 1),
    "cut": (cut, 3), "cuts_open": (cuts_open, 1), "hush": (hush, 1), "legion": (legion, 1), "zap": (zap, 2), "blink": (blink, 1),
    "storm": (storm, 1), "dome": (dome, 1), "soul": (soul, 2), "surf": (surf, 1),
    "low_favor": (low_favor, 1), "music_calm": (music_calm, 1), "music_battle": (music_battle, 1), "music_boss": (music_boss, 1),
}


def build(job):
    global rng
    name, k, count = job
    # Fester Zufall pro Geräusch: Ein neuer Lauf erzeugt genau dieselben Dateien.
    rng = np.random.default_rng(sum(ord(c) * (i + 7) for i, c in enumerate(name)) * 31 + k)
    data = ALL[name][0](k)
    file = name if count == 1 else "%s_%d" % (name, k + 1)
    save(file, data, 32000 if name.startswith(("music", "crowd")) else RATE)
    return "%-16s %5.2f s  Spitze %.2f  Mittel %.3f" % (file, len(data) / RATE, np.max(np.abs(data)), np.sqrt(np.mean(data ** 2)))


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    wanted = sys.argv[1:]
    jobs = [(name, k, spec[1]) for name, spec in ALL.items() for k in range(spec[1]) if not wanted or name.startswith(tuple(wanted))]
    with ProcessPoolExecutor(max_workers=8) as pool:
        for line in pool.map(build, jobs):
            print(line)
