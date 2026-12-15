# Respiração ofegante (cansaço): 4 respirações em loop, todas um pouco diferentes (~5 s).
# Uso: python tools/gerar_ofegante.py   (precisa de numpy, scipy e soundfile; grava audio/efeitos/ofegante.ogg)
# O que faz soar como gente e não como vento:
# - o ar passa por uma "boca": filtros nos formantes (puxar = "hih", mais claro; soltar = "hah", aberto e grave);
# - a forma de cada sopro não é simétrica: puxar cresce e CORTA no fim; soltar ataca rápido e vai morrendo;
# - um fio de voz rouca no começo do soltar, e nenhuma respiração igual à outra.
import numpy as np, soundfile as sf
from scipy.signal import butter, sosfilt, lfilter

SR = 44100
rng = np.random.default_rng(21)

def formantes(x, lista):
    """soma de ressonâncias (freq, largura, ganho)"""
    y = np.zeros_like(x)
    for f, bw, g in lista:
        r = np.exp(-np.pi * bw / SR)
        y += g * lfilter([1 - r], [1, -2 * r * np.cos(2 * np.pi * f / SR), r * r], x)
    return y

def passa(x, lo, hi):
    return sosfilt(butter(2, [lo, hi], 'band', fs=SR, output='sos'), x)

def lento(n, hz, prof):
    """variação lenta e irregular em volta de 1 (o fluxo de ar nunca é liso)"""
    k = max(3, int(n / SR * hz) + 2)
    return 1 + prof * np.interp(np.linspace(0, k - 1, n), np.arange(k), rng.uniform(-1, 1, k))

def puxar(dur, forca):
    n = int(SR * dur); t = np.linspace(0, 1, n)
    x = rng.standard_normal(n)
    s = 1 + rng.uniform(-0.05, 0.05)
    a = formantes(x, [(480 * s, 180, .3), (1650 * s, 260, 1.0), (2650 * s, 320, .8), (3900 * s, 500, .4)])
    b = formantes(x, [(600 * s, 180, .3), (1950 * s, 260, 1.0), (2900 * s, 320, .9), (4200 * s, 500, .5)])
    y = a * (1 - t) + b * t                          # a boca fecha um pouco enquanto puxa: o som sobe
    env = np.clip(t / 0.72, 0, 1) ** 1.3 * np.clip((1 - t) / 0.12, 0, 1) ** 0.7
    return norm(passa(y, 250, 6500) * env * lento(n, 14, .18), forca)

def soltar(dur, forca, voz):
    n = int(SR * dur); t = np.linspace(0, 1, n)
    x = rng.standard_normal(n)
    s = 1 + rng.uniform(-0.05, 0.05)
    a = formantes(x, [(760 * s, 150, 1.0), (1250 * s, 190, .9), (2500 * s, 300, .65), (3500 * s, 450, .4)])
    b = formantes(x, [(560 * s, 150, 1.0), (1050 * s, 190, .7), (2350 * s, 300, .4), (3300 * s, 450, .2)])
    y = norm(a * (1 - t) + b * t, 1.0)
    # rouquidão: pulsos da garganta caindo de tom, misturados com o ar
    f0 = 118 * s * (1 - 0.22 * t) * lento(n, 25, .03)
    pulso = np.maximum(np.sin(2 * np.pi * np.cumsum(f0) / SR), 0) ** 3
    pulso = (pulso - pulso.mean()) * (0.5 + 0.5 * np.abs(rng.standard_normal(n)))
    g = formantes(pulso, [(700 * s, 130, 1.0), (1150 * s, 170, .6), (2450 * s, 280, .15)])
    y = y + voz * norm(g, 1.0) * np.exp(-t * 5.0) * np.clip(t / 0.04, 0, 1)
    env = np.clip(t / 0.12, 0, 1) * np.exp(-t * 2.4) * np.clip((1 - t) / 0.35, 0, 1)
    return norm(passa(y, 180, 5500) * env * lento(n, 12, .15), forca)

def norm(x, p):
    return x / (np.sqrt(np.mean(x ** 2)) + 1e-9) * p

partes = []
#        puxar      pausa  soltar      pausa  voz
for pu, fp, p1, so, fs, p2, voz in [(.46, .50, .03, .66, 1.00, .07, .28), (.42, .58, .02, .60, .92, .10, .16),
                                    (.50, .46, .04, .72, 1.08, .06, .34), (.40, .55, .03, .62, .88, .14, .10)]:
    partes += [puxar(pu, fp), np.zeros(int(SR * p1)), soltar(so, fs, voz), np.zeros(int(SR * p2))]
y = np.concatenate(partes)
# um pouco de "dentro da máscara": eco curtinho e menos agudo
d = int(SR * 0.0035)
y[d:] += 0.25 * y[:-d].copy()
y = sosfilt(butter(1, 5200, 'low', fs=SR, output='sos'), y)
y = np.tanh(y / np.abs(y).max() * 1.6)
y = y / np.abs(y).max() * 0.8
sf.write('audio/efeitos/ofegante.ogg', y.astype(np.float32), SR, format='OGG', subtype='VORBIS')
print('ok', round(len(y) / SR, 2), 's')
