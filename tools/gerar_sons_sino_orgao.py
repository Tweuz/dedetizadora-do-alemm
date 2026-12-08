# Gera os sons do puzzle do sino e do órgão (síntese própria, sem material de terceiros).
#   audio/efeitos/sino.ogg         sino grande da capela (batida)
#   audio/efeitos/sino_nota_N.ogg  sino pequeno afinado na nota N (a sequência que o sino toca)
#   audio/efeitos/nota_N.ogg       tubo de órgão na nota N (os retratos do subsolo)
# As notas são Ré menor com sétima (D3 F3 A3 C4); o sino pequeno toca a mesma nota uma oitava acima.
# Uso: python tools/gerar_sons_sino_orgao.py   (precisa de numpy, scipy e soundfile)
import numpy as np
import soundfile as sf
from scipy.signal import fftconvolve, butter, lfilter

SR = 44100
rng = np.random.default_rng(1212)
NOTAS = [146.83, 174.61, 220.00, 261.63]


def reverb(x, seg=2.4, mistura=0.35, escuro=3500.0):
    n = int(SR * seg)
    t = np.arange(n) / SR
    ir = rng.standard_normal(n) * np.exp(-6.9 * t / seg)
    b, a = butter(2, escuro / (SR / 2))
    ir = lfilter(b, a, ir)
    ir[: int(0.012 * SR)] = 0.0          # pré-atraso
    ir /= np.sqrt(np.sum(ir ** 2))
    molhado = np.zeros(len(x) + n)
    c = fftconvolve(x, ir)[: len(x) + n]
    molhado[: len(c)] = c
    seco = np.concatenate([x, np.zeros(n)])
    return (1 - mistura) * seco + mistura * molhado


def normaliza(x, pico_db=-3.0):
    return x / np.max(np.abs(x)) * 10 ** (pico_db / 20)


def corta_cauda(x, limiar_db=-60.0):
    env = np.abs(x)
    lim = np.max(env) * 10 ** (limiar_db / 20)
    fim = np.nonzero(env > lim)[0][-1] + int(0.05 * SR)
    x = x[:fim]
    fade = int(0.05 * SR)
    x[-fade:] *= np.linspace(1, 0, fade)
    return x


def sino(fund, dur, peso=1.0):
    """Sino de igreja: parciais quase harmônicas (hum, prime, terça menor, quinta, nominal...)."""
    t = np.arange(int(SR * dur)) / SR
    # (razão, amplitude, tempo de queda em s); a terça menor é o que dá a cara de sino
    parc = [(0.5, 0.55, 9.0), (1.0, 0.8, 6.0), (1.19, 0.5, 4.0), (1.5, 0.25, 3.0), (2.0, 0.6, 3.5),
            (2.51, 0.3, 2.2), (2.66, 0.2, 2.0), (3.01, 0.25, 1.6), (4.07, 0.12, 1.0), (5.2, 0.08, 0.6)]
    y = np.zeros_like(t)
    for r, a, q in parc:
        f = fund * r
        if f > SR / 2.2:
            continue
        bat = 1.0 + 0.004 * rng.standard_normal()      # parciais duplos levemente desafinados = batimento
        y += a * np.exp(-t / (q * peso)) * (np.sin(2 * np.pi * f * t + rng.uniform(0, 6.28))
                                            + 0.6 * np.sin(2 * np.pi * f * bat * t))
    # batida do badalo: estalo metálico curto
    n = int(0.03 * SR)
    clique = rng.standard_normal(n) * np.exp(-np.arange(n) / (0.006 * SR))
    b, a = butter(2, [1500 / (SR / 2), 7000 / (SR / 2)], btype="band")
    y[:n] += 0.8 * lfilter(b, a, clique)
    ataque = int(0.002 * SR)
    y[:ataque] *= np.linspace(0, 1, ataque)
    return y


def orgao(fund, dur=1.5):
    """Tubo de órgão (registro principal 8' + oitava 4' fraca), com o sopro no ataque."""
    t = np.arange(int(SR * dur)) / SR
    y = np.zeros_like(t)
    for k in range(1, 12):
        a = 1.0 / k ** 1.3
        if k == 2:
            a *= 1.4                                  # oitava (registro 4')
        y += a * np.sin(2 * np.pi * fund * k * (1 + 0.0007 * np.sin(2 * np.pi * 5.2 * t)) * t + k * 0.7)
    # envelope: entra em 60 ms (com um "sopro" de ruído), segura, solta em 350 ms
    env = np.ones_like(t)
    a_n = int(0.06 * SR)
    env[:a_n] = np.linspace(0, 1, a_n) ** 1.5
    r_n = int(0.35 * SR)
    env[-r_n:] = np.linspace(1, 0, r_n) ** 2
    y *= env
    n = int(0.12 * SR)
    sopro = rng.standard_normal(n) * np.exp(-np.arange(n) / (0.03 * SR))
    b, a = butter(2, [fund * 3 / (SR / 2), min(fund * 12, 9000) / (SR / 2)], btype="band")
    y[:n] += 0.25 * lfilter(b, a, sopro)
    return y


def grava(nome, y):
    sf.write("audio/efeitos/%s.ogg" % nome, y.astype(np.float32), SR, format="OGG", subtype="VORBIS")
    print(nome, "%.2f s" % (len(y) / SR))


# sino grande: Ré (hum em 73 Hz, nominal em 294 Hz), cauda longa
grava("sino", normaliza(corta_cauda(reverb(sino(146.83, 7.0, 1.0), 3.2, 0.35))))
for i, f in enumerate(NOTAS):
    grava("sino_nota_%d" % i, normaliza(corta_cauda(reverb(sino(f * 2.0, 3.5, 0.45), 2.6, 0.3)), -5.0))
    grava("nota_%d" % i, normaliza(corta_cauda(reverb(orgao(f, 1.5), 2.8, 0.4, 3000.0)), -4.0))
