# Sons dos chamados da Vigília (rodada 18): síntese própria, sem material de terceiros.
# Uso: python tools/gerar_sons_chamados.py   (numpy, scipy e soundfile)
# Saída: audio/chamados/*.ogg
#   radio_estatica   laço de 16 s: chiado, estalos, apito de sintonia e uma voz que quase se entende
#   radio_desliga    botão + chiado morrendo
#   fusivel_liga     alavanca de faca encaixando + zumbido curto
#   fusivel_estalo   curto-circuito (errou a ordem)
#   pano             pano pesado sendo jogado
import os
import numpy as np
import soundfile as sf
from scipy import signal

SR = 44100
OUT = "audio/chamados"
rng = np.random.default_rng(1818)


def salvar(nome, y, alvo):
    y = np.asarray(y, dtype=np.float64)
    y = y / (np.max(np.abs(y)) + 1e-9) * alvo
    with sf.SoundFile(os.path.join(OUT, nome + ".ogg"), "w", SR, 1, format="OGG", subtype="VORBIS") as arq:
        for i in range(0, len(y), 8192):
            arq.write(y[i:i + 8192].astype(np.float32))


def banda(x, a, b, o=2):
    return signal.sosfilt(signal.butter(o, [a, b], btype="band", fs=SR, output="sos"), x)


def baixa(x, f, o=2):
    return signal.sosfilt(signal.butter(o, f, btype="low", fs=SR, output="sos"), x)


def lento(n, f):
    """ruído lento entre 0 e 1"""
    k = int(n / SR * f) + 4
    return np.interp(np.linspace(0, k - 1, n), np.arange(k), rng.random(k))


def voz(n):
    """murmúrio grave: pulsos de glote por formantes que mudam de sílaba em sílaba"""
    f0 = 92 + 14 * lento(n, 3)
    fase = np.cumsum(f0) / SR
    fonte = signal.sawtooth(2 * np.pi * fase) * 0.6 + rng.standard_normal(n) * 0.35
    y = np.zeros(n)
    vogais = [(700, 1150), (400, 2000), (300, 2300), (450, 850), (320, 750)]
    p = int(0.2 * SR)
    while p < n - int(0.4 * SR):
        m = int(rng.uniform(0.12, 0.3) * SR)
        a, b = vogais[rng.integers(5)]
        t = fonte[p:p + m]
        s = banda(t, a * 0.85, a * 1.15) + 0.6 * banda(t, b * 0.9, b * 1.1)
        y[p:p + m] += s * np.hanning(m)
        p += int(m * 0.8) + (int(rng.uniform(0.3, 1.1) * SR) if rng.random() < 0.22 else 0)
    return y / (np.max(np.abs(y)) + 1e-9)


def estatica():
    x = int(1.5 * SR)                       # sobra para emendar o laço
    n = 16 * SR + x
    t = np.arange(n) / SR
    chiado = banda(rng.standard_normal(n), 500, 4200) * (0.35 + 0.5 * lento(n, 1.3) ** 2)
    estalos = np.zeros(n)
    for p in rng.integers(0, n - 400, 130):
        estalos[p:p + 400] += rng.normal() * np.exp(-np.arange(400) / 45)
    f = 900 + 1100 * lento(n, 0.5)
    apito = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.clip(lento(n, 0.6) - 0.62, 0, 1)
    abre = np.clip(lento(n, 0.45) * 1.9 - 0.55, 0, 1)      # a voz aparece e some no chiado
    y = chiado * (1 - 0.45 * abre) + banda(estalos, 700, 5000) * 0.5 + apito * 0.35 + voz(n) * abre * 0.75
    y += 0.05 * np.sin(2 * np.pi * 120 * t)
    y = np.tanh(banda(y, 280, 3600) * 1.8)                  # alto-falante pequeno
    g = np.linspace(0, 1, x)
    ini = y[:x] * np.sqrt(g) + y[-x:] * np.sqrt(1 - g)
    salvar("radio_estatica", np.concatenate([ini, y[x:-x]]), 0.6)


def desliga():
    n = int(0.7 * SR)
    t = np.arange(n) / SR
    y = banda(rng.standard_normal(n), 500, 3600) * np.exp(-t * 16) * 0.8
    y += np.sin(2 * np.pi * (900 * np.exp(-t * 9)) * t) * np.exp(-t * 11) * 0.3
    m = int(0.03 * SR)
    y[:m] += banda(rng.standard_normal(m), 1200, 6000) * np.exp(-np.arange(m) / 200) * 4
    salvar("radio_desliga", y, 0.7)


def liga():
    n = int(0.9 * SR)
    t = np.arange(n) / SR
    y = np.zeros(n)
    for p, a in [(0.0, 0.5), (0.09, 1.0)]:
        i = int(p * SR)
        tt = t[:n - i]
        y[i:] += a * (baixa(rng.standard_normal(n - i), 900) * np.exp(-tt * 45) * 3
                      + np.sin(2 * np.pi * 610 * tt) * np.exp(-tt * 38) * 0.4 + np.sin(2 * np.pi * 130 * tt) * np.exp(-tt * 26))
    y += signal.sawtooth(2 * np.pi * 120 * t) * np.clip((t - 0.1) * 20, 0, 1) * np.exp(-t * 5) * 0.12
    salvar("fusivel_liga", y, 0.75)


def estalo():
    n = int(1.3 * SR)
    t = np.arange(n) / SR
    y = rng.standard_normal(n) * np.exp(-t * 60) * 2.5
    for p in np.sort(rng.uniform(0.04, 0.55, 16)):
        i = int(p * SR)
        m = int(rng.uniform(0.004, 0.03) * SR)
        y[i:i + m] += rng.standard_normal(m) * rng.uniform(0.3, 1.0)
    y = banda(y, 300, 9000) + np.sin(2 * np.pi * 70 * t) * np.exp(-t * 13) * 1.4
    y += signal.square(2 * np.pi * 120 * t) * np.exp(-t * 4) * (lento(n, 30) > 0.45) * 0.18
    salvar("fusivel_estalo", y, 0.9)


def pano():
    n = int(0.8 * SR)
    t = np.arange(n) / SR
    e = np.exp(-((t - 0.16) / 0.09) ** 2) + 0.55 * np.exp(-((t - 0.42) / 0.12) ** 2)
    y = banda(rng.standard_normal(n), 250, 2600) * e * (0.6 + 0.4 * lento(n, 28))
    y += baixa(rng.standard_normal(n), 220) * np.exp(-((t - 0.4) / 0.05) ** 2) * 1.5
    salvar("pano", y, 0.6)


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    estatica(); desliga(); liga(); estalo(); pano()
    for a in sorted(os.listdir(OUT)):
        if a.endswith(".ogg"):
            y, sr = sf.read(os.path.join(OUT, a))
            print(a, "%.2f s pico %.2f rms %.3f emenda %.3f" % (len(y) / sr, np.abs(y).max(), np.sqrt((y ** 2).mean()), abs(y[0] - y[-1])))
