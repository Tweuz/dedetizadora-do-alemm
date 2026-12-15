# Respiração ofegante (cansaço): 2 respirações de ~1,6 s em loop (3,2 s). Ruído filtrado, inspira mais curto e
# mais fraco, expira mais longo e forte, com a "cor" da boca mudando. Saída: audio/efeitos/ofegante.ogg
import numpy as np, subprocess, wave, sys
sr = 22050
rng = np.random.default_rng(7)
def banda(x, f0, f1):
    X = np.fft.rfft(x); f = np.fft.rfftfreq(len(x), 1 / sr)
    m = np.exp(-((np.log(np.maximum(f, 1)) - np.log(np.sqrt(f0 * f1))) ** 2) / (2 * (np.log(f1 / f0) / 2.2) ** 2))
    return np.fft.irfft(X * m, len(x))
def sopro(dur, f0, f1, ataque, forca):
    n = int(sr * dur); t = np.arange(n) / sr
    ruido = rng.standard_normal(n)
    a = banda(ruido, f0, f1) + 0.6 * banda(rng.standard_normal(n), f0 * 1.9, f1 * 1.9)
    env = np.sin(np.pi * np.clip(t / dur, 0, 1)) ** 1.6
    env *= 1 + 0.25 * np.sin(2 * np.pi * 7 * t + rng.uniform(0, 6))      # leve tremor da garganta
    x = a * env
    return x / np.abs(x).max() * forca
ciclo = []
for k in range(2):
    ins = sopro(0.55, 700 + 80 * k, 1500, 0.3, 0.55)
    pausa1 = np.zeros(int(sr * 0.06))
    exp = sopro(0.8, 500, 1100 + 60 * k, 0.2, 0.95)
    pausa2 = np.zeros(int(sr * (1.6 - 0.55 - 0.06 - 0.8)))
    ciclo += [ins, pausa1, exp, pausa2]
y = np.concatenate(ciclo)
y = y / np.abs(y).max() * 0.85
n = int(0.04 * sr); y[:n] *= np.linspace(0, 1, n); y[-n:] *= np.linspace(1, 0, n)
w = wave.open('/tmp/ofegante.wav', 'wb'); w.setnchannels(1); w.setsampwidth(2); w.setframerate(sr)
w.writeframes((y * 32767).astype(np.int16).tobytes()); w.close()
subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-i', '/tmp/ofegante.wav', '-c:a', 'libvorbis', '-q:a', '4', 'audio/efeitos/ofegante.ogg'], check=True)
print('ok', len(y) / sr, 's')
