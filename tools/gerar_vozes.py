import re, subprocess, sys, os
import soundfile as sf
from kokoro_onnx import Kokoro
src = open('scripts/falas_padre.gd', encoding='utf-8').read()
listas = {}
for m in re.finditer(r'const (\w+): Array\[String\] = \[(.*?)\n\]', src, re.S):
    listas[m.group(1)] = re.findall(r'"(.*?)"', m.group(2))
def limpa(t):
    t = t.replace('onde será que o %s se escondeu', 'onde será que ele se escondeu')
    t = t.replace(', %s', '').replace('%s, ', '').replace(' %s', '').replace('%s', '')
    return t
k = Kokoro('kokoro-v1.0.onnx', 'voices-v1.0.bin')
res = {}
for nome, fr in listas.items():
    for i, f in enumerate(fr):
        txt = limpa(f)
        res[f'{nome}_{i:02d}'] = txt
        a, sr = k.create(txt, voice='pm_alex', speed=0.82, lang='pt-br')
        raw = f'audio/voz_padre/fala/{nome}_{i:02d}.wav'
        sf.write(raw, a, sr)
        # voz de padre: mais grave, abafada, eco curto e um pouco de distorção
        fil = ('asetrate=%d*0.86,aresample=24000,atempo=1.0,'
               'lowpass=f=3800,highpass=f=70,acompressor=threshold=-20dB:ratio=3,'
               'aecho=0.8:0.6:70|140:0.35|0.2,volume=1.6,alimiter=limit=0.9') % sr
        subprocess.run(['ffmpeg','-y','-loglevel','error','-i',raw,'-af',fil,'-ac','1','-c:a','libvorbis','-q:a','4',f'audio/voz_padre/fala/{nome}_{i:02d}.ogg'],check=True)
        os.remove(raw)
open('audio/voz_padre/fala/mapa.txt','w',encoding='utf-8').write('\n'.join(f'{k}\t{v}' for k,v in res.items()))
print(len(res),'falas')
