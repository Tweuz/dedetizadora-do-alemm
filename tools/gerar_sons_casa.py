# Sons da casa de velório (Vigília, rodada 16): síntese própria, sem material de terceiros.
# Uso: python tools/gerar_sons_casa.py   (precisa de numpy, scipy e soundfile)
# Saída: audio/casa/*.ogg
#   vento_casa      laço de vento nas frestas (uivo baixo + rajadas), 24 s
#   rangido_N       madeira rangendo (3 variações), soltos de vez em quando
#   goteira_N       gota caindo na poça (3 variações)
#   relogio         tique-taque de relógio de pêndulo, laço de 4 s
#   badalada_N      sino das horas: 6 badaladas diferentes (afinação, batida e eco variam)
#   porta_abre / porta_fecha
import os
import numpy as np
import soundfile as sf
from scipy import signal

SR = 44100
OUT = "audio/casa"
rng = np.random.default_rng(1616)


def salvar(nome, y, alvo=0.8):
    y = np.asarray(y, dtype=np.float64)
    y = y / (np.max(np.abs(y)) + 1e-9) * alvo
    # em blocos: o libsndfile às vezes cai gravando OGG grande de uma vez
    with sf.SoundFile(os.path.join(OUT, nome + ".ogg"), "w", SR, 1, format="OGG", subtype="VORBIS") as arq:
        for i in range(0, len(y), 8192):
            arq.write(y[i:i + 8192].astype(np.float32))


def env(n, a, r):
    e = np.ones(n)
    na, nr = int(a * SR), int(r * SR)
    if na > 0:
        e[:na] = np.linspace(0, 1, na)
    if nr > 0:
        e[-nr:] *= np.linspace(1, 0, nr) ** 2
    return e


def passa_banda(x, f0, f1, ordem=2):
    sos = signal.butter(ordem, [f0, f1], btype="band", fs=SR, output="sos")
    return signal.sosfilt(sos, x)


def passa_baixa(x, f, ordem=2):
    sos = signal.butter(ordem, f, btype="low", fs=SR, output="sos")
    return signal.sosfilt(sos, x)


def reverb(x, dur=1.8, mistura=0.35, cor=3000):
    n = int(dur * SR)
    t = np.arange(n) / SR
    ir = rng.standard_normal(n) * np.exp(-t * 6.9 / dur)
    ir = passa_baixa(ir, cor)
    ir[0] = 0
    w = np.zeros(len(x) + n)
    c = signal.fftconvolve(x, ir)
    w[: min(len(c), len(w))] = c[: len(w)]
    w = w / (np.max(np.abs(w)) + 1e-9) * np.max(np.abs(x))
    seco = np.concatenate([x, np.zeros(n)])
    y = seco * (1 - mistura) + w * mistura
    m = int(len(y) * 0.15)
    y[-m:] *= np.linspace(1, 0, m) ** 2   # sem corte seco no fim
    return y


def laco(y, cruz=1.0):
    # emenda o fim no começo (laço sem estalo)
    n = int(cruz * SR)
    a = y[:n] * np.linspace(0, 1, n)
    b = y[-n:] * np.linspace(1, 0, n)
    out = y[n:].copy()
    out[-n:] = a + b
    return out


def vento():
    d = 25.0
    n = int(d * SR)
    t = np.arange(n) / SR
    ruido = rng.standard_normal(n)
    # rajadas lentas
    lfo = 0.5 + 0.5 * np.sin(2 * np.pi * 0.07 * t) * np.sin(2 * np.pi * 0.023 * t + 1.0)
    lfo = 0.25 + 0.75 * lfo ** 1.5
    corpo = passa_banda(ruido, 120, 700) * lfo
    # uivo na fresta: banda estreita que desliza
    uivo = np.zeros(n)
    for f0, fase in [(380, 0.0), (520, 2.0)]:
        f = f0 * (1 + 0.12 * np.sin(2 * np.pi * 0.05 * t + fase))
        bloco = int(0.05 * SR)
        for i in range(0, n, bloco):
            seg = ruido[i:i + bloco]
            fi = float(f[min(i, n - 1)])
            sos = signal.butter(2, [fi * 0.97, fi * 1.03], btype="band", fs=SR, output="sos")
            uivo[i:i + bloco] += signal.sosfilt(sos, seg)
    uivo *= lfo ** 2 * 1.4
    y = passa_baixa(corpo + uivo * 0.6, 1400, 4)
    salvar("vento_casa", laco(y), 0.6)


def rangido(i):
    d = rng.uniform(0.7, 1.5)
    n = int(d * SR)
    t = np.arange(n) / SR
    f0 = rng.uniform(140, 260)
    # atrito em pulsos (stick-slip): trem de impulsos com frequência que varia
    freq = f0 * (1 + 0.35 * np.sin(2 * np.pi * rng.uniform(0.6, 1.4) * t + rng.uniform(0, 6)))
    fase = np.cumsum(freq) / SR
    pulsos = (np.diff(np.floor(fase), prepend=0) > 0).astype(float)
    pulsos *= 0.6 + 0.4 * rng.random(n)
    # corpo da madeira (ressonâncias)
    y = np.zeros(n)
    for fr, q in [(rng.uniform(300, 500), 8), (rng.uniform(900, 1300), 10), (rng.uniform(2000, 2600), 12)]:
        b, a = signal.iirpeak(fr, q, fs=SR)
        y += signal.lfilter(b, a, pulsos)
    y *= env(n, 0.08, 0.25) * (0.5 + 0.5 * np.sin(np.pi * t / d))
    salvar("rangido_%d" % i, reverb(y, 1.2, 0.3), 0.7)


def goteira(i):
    d = 1.2
    n = int(d * SR)
    t = np.arange(n) / SR
    f0 = rng.uniform(900, 1500)
    # "plic": seno que sobe rápido (bolha) + estalo
    f = f0 * (1 + 1.2 * (1 - np.exp(-t * 60)))
    bolha = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t * 38)
    estalo = rng.standard_normal(n) * np.exp(-t * 400) * 0.3
    y = bolha + passa_banda(estalo, 1500, 6000)
    salvar("goteira_%d" % i, reverb(y, 1.1, 0.3, 2200), 0.6)


def relogio():
    d = 4.0
    n = int(d * SR)
    y = np.zeros(n)
    for k in range(4):
        pos = int((0.01 + k * 1.0 + rng.uniform(0.0, 0.004)) * SR)
        m = int(0.08 * SR)
        tt = np.arange(m) / SR
        batida = rng.standard_normal(m) * np.exp(-tt * 180)
        tom = 2400 if k % 2 == 0 else 2050   # tique e taque diferentes
        b, a = signal.iirpeak(tom, 6, fs=SR)
        clique = signal.lfilter(b, a, batida) + np.sin(2 * np.pi * (tom * 0.5) * tt) * np.exp(-tt * 90) * 0.3
        y[pos:pos + m] += clique
    y = passa_baixa(y, 5000)
    salvar("relogio", y, 0.5)


def badalada(i):
    # sino de bronze: parciais inarmônicos (hum, prime, tierce, quint, nominal...) com decaimentos diferentes
    d = 7.0
    n = int(d * SR)
    t = np.arange(n) / SR
    base = 196.0 * (2 ** (rng.uniform(-0.6, 0.6) / 12))
    parciais = [(0.5, 1.0, 0.9), (1.0, 0.8, 1.6), (1.19, 0.5, 2.0), (1.5, 0.35, 2.6),
                (2.0, 0.45, 3.0), (2.5, 0.2, 4.5), (2.67, 0.18, 5.0), (3.0, 0.15, 6.0), (4.0, 0.08, 8.0)]
    y = np.zeros(n)
    for r, a, dec in parciais:
        r2 = r * (1 + rng.uniform(-0.006, 0.006))
        bat = 1 + 0.15 * np.sin(2 * np.pi * rng.uniform(0.6, 2.0) * t)   # batimento do bronze
        y += a * np.sin(2 * np.pi * base * r2 * t + rng.uniform(0, 6)) * np.exp(-t * dec / rng.uniform(1.6, 2.4)) * bat
    golpe = passa_banda(rng.standard_normal(n), 800, 5000) * np.exp(-t * 60) * rng.uniform(0.3, 0.7)
    y = (y + golpe) * env(n, 0.002, 0.5)
    # cada badalada com um eco um pouco diferente (a última mais longa e distante)
    y = reverb(y, 2.5 + i * 0.4, 0.3 + i * 0.05, 2600 - i * 200)
    salvar("badalada_%d" % (i + 1), y, 0.75)


def porta(abre):
    d = 1.6 if abre else 1.0
    n = int(d * SR)
    t = np.arange(n) / SR
    y = np.zeros(n)
    if abre:
        # trinco + rangido longo da dobradiça
        y[: int(0.06 * SR)] += passa_banda(rng.standard_normal(int(0.06 * SR)), 1500, 6000) * np.exp(-np.arange(int(0.06 * SR)) / SR * 80)
        f = 380 + 260 * np.sin(np.pi * np.clip((t - 0.1) / 1.3, 0, 1))
        fase = np.cumsum(f) / SR
        pulsos = (np.diff(np.floor(fase), prepend=0) > 0).astype(float) * (0.5 + 0.5 * rng.random(n))
        rang = np.zeros(n)
        for fr, q in [(700, 9), (1500, 11), (2900, 12)]:
            b, a = signal.iirpeak(fr, q, fs=SR)
            rang += signal.lfilter(b, a, pulsos)
        y += rang * np.clip((t - 0.1) / 0.1, 0, 1) * env(n, 0.0, 0.3) * 0.7
    else:
        # batida da folha no batente + trinco
        m = int(0.4 * SR)
        tt = np.arange(m) / SR
        baque = passa_baixa(rng.standard_normal(m), 400) * np.exp(-tt * 18) * 2
        baque += np.sin(2 * np.pi * 85 * tt) * np.exp(-tt * 14)
        p = int(0.05 * SR)
        y[p:p + m] += baque
        q = int(0.18 * SR)
        c = int(0.04 * SR)
        y[q:q + c] += passa_banda(rng.standard_normal(c), 2000, 7000) * np.exp(-np.arange(c) / SR * 120) * 0.6
    salvar("porta_abre" if abre else "porta_fecha", reverb(y, 1.0, 0.3), 0.7)


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    vento()
    for i in range(1, 4):
        rangido(i)
        goteira(i)
    relogio()
    for i in range(6):
        badalada(i)
    porta(True)
    porta(False)
    print("ok", sorted(os.listdir(OUT)))
