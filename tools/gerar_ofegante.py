# Respiração do cansaço, duas camadas em loop, mesma "voz":
#   audio/efeitos/folego_leve.ogg  calma (stamina baixando)      audio/efeitos/ofegante.ogg  um pouco mais rápida (stamina zerada)
# Uso: python tools/gerar_ofegante.py   (precisa de numpy, scipy e soundfile)
# Pedido do Mateus: suave no começo, aumenta só um pouco ao zerar. Sem voz rouca e sem ataque seco.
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

def lento(n, hz, prof):
    """variação lenta e irregular em volta de 1 (o fluxo de ar nunca é liso)"""
    k = max(3, int(n / SR * hz) + 2)
    return 1 + prof * np.interp(np.linspace(0, k - 1, n), np.arange(k), rng.uniform(-1, 1, k))

def norm(x, p):
    return x / (np.sqrt(np.mean(x ** 2)) + 1e-9) * p

def suave(x, sobe, desce):
    """janela sem ataque: entra e sai devagar (o que soava exagerado era o 'HÁ' seco)"""
    n = len(x); t = np.linspace(0, 1, n)
    return x * np.sin(np.pi / 2 * np.clip(t / sobe, 0, 1)) ** 2 * np.sin(np.pi / 2 * np.clip((1 - t) / desce, 0, 1)) ** 2

def ar(dur, forca, f1, f2, corte, sobe, desce, bw=1.0):
    """um sopro: ruído por 3 ressonâncias largas e pouco agudo"""
    n = int(SR * dur)
    s = 1 + rng.uniform(-0.04, 0.04)
    y = formantes(rng.standard_normal(n), [(f1 * s, 260 * bw, 1.0), (f2 * s, 420 * bw, .55), (2500 * s, 700 * bw, .25)])
    y = sosfilt(butter(2, [160, corte], 'band', fs=SR, output='sos'), y)
    return norm(suave(y * lento(n, 6, .08), sobe, desce), 1.0) * forca

def montar(ciclos, arquivo, pico):
    partes = []
    for pu, fp, p1, so, fs, p2, corte in ciclos:
        partes += [ar(pu, fp, 620, 1500, corte * 1.25, .65, .3), np.zeros(int(SR * p1)),
                   ar(so, fs, 480, 1080, corte, .3, .7), np.zeros(int(SR * p2))]
    y = np.concatenate(partes)
    y = y / np.abs(y).max() * pico
    sf.write(arquivo, y.astype(np.float32), SR, format='OGG', subtype='VORBIS')
    print(arquivo, round(len(y) / SR, 2), 's')

# puxar, força, pausa, soltar, força, pausa, corte (Hz)
# 1) fôlego leve: calmo, quase pelo nariz (a stamina está baixando)
montar([(.80, .45, .10, 1.00, .70, .35, 1700), (.74, .50, .08, .95, .66, .42, 1600), (.84, .42, .10, 1.05, .74, .32, 1750)],
       'audio/efeitos/folego_leve.ogg', 0.6)
# 2) sem fôlego: a mesma voz, um pouco mais rápida e aberta (a stamina zerou)
montar([(.56, .55, .05, .74, .86, .14, 2300), (.52, .60, .04, .70, .80, .18, 2200), (.60, .52, .05, .80, .90, .12, 2400), (.54, .58, .05, .72, .82, .20, 2250)],
       'audio/efeitos/ofegante.ogg', 0.6)
