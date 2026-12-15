#!/usr/bin/env python3
"""Gera narração pt-BR (say -v Luciana) frase a frase, com tempos para legenda.
Saída: audio/<data>_<perfil>.wav e audio/<data>_<perfil>.json [{t0,t1,texto}]."""
import json, re, subprocess, sys, os, tempfile
ROOT = os.path.expanduser('~/nexago-reels')
ROT = sys.argv[1]
VOICE = os.environ.get('VOICE', 'Luciana')
RATE = os.environ.get('RATE', '190')
GAP = 0.18
SR = 48000

def falar(txt):
    # pronúncia da marca; o texto da legenda mantém "nexaGO"
    t = re.sub(r'nexaGO', 'Nexa Gô', txt, flags=re.I)
    t = t.replace('Pix', 'Pics').replace('KOTC', 'King of the Court')
    return t

def dur(p):
    return float(subprocess.check_output(['ffprobe','-v','error','-show_entries','format=duration','-of','csv=p=0',p]).decode())

def frases(texto):
    partes = re.split(r'(?<=[.!?])\s+', texto.strip())
    return [p for p in partes if p]

items = json.load(open(ROT))
only = set(sys.argv[2:])
for it in items:
    if it['audio'] != 'Narração':
        continue
    perfil = {'Atleta':'atleta','CT':'ct','Arena':'arena','Organizador':'organizador'}[it['perfil']]
    nome = f"{it['data']}_{perfil}"
    if only and nome not in only:
        continue
    out = f"{ROOT}/audio/{nome}.wav"
    tmp = tempfile.mkdtemp()
    segs, lst, t = [], [], 0.0
    sil = f"{tmp}/sil.wav"
    subprocess.run(['ffmpeg','-y','-v','error','-f','lavfi','-i',f'anullsrc=r={SR}:cl=mono','-t',str(GAP),sil],check=True)
    for i, fr in enumerate(frases(it['narracao'])):
        a = f"{tmp}/{i}.aiff"; w = f"{tmp}/{i}.wav"
        subprocess.run(['say','-v',VOICE,'-r',RATE,'-o',a,falar(fr)],check=True)
        # corta silêncio das pontas
        subprocess.run(['ffmpeg','-y','-v','error','-i',a,'-af',
            'silenceremove=start_periods=1:start_threshold=-45dB,areverse,silenceremove=start_periods=1:start_threshold=-45dB,areverse',
            '-ar',str(SR),'-ac','1',w],check=True)
        d = dur(w)
        segs.append({'t0':round(t,3),'t1':round(t+d,3),'texto':fr})
        lst += [w, sil]; t += d + GAP
    with open(f"{tmp}/l.txt",'w') as f:
        f.writelines(f"file '{p}'\n" for p in lst)
    subprocess.run(['ffmpeg','-y','-v','error','-f','concat','-safe','0','-i',f"{tmp}/l.txt",
        '-af','loudnorm=I=-16:TP=-1.5:LRA=7','-ar',str(SR),'-ac','1',out],check=True)
    json.dump(segs, open(f"{ROOT}/audio/{nome}.json",'w'), ensure_ascii=False, indent=1)
    print(nome, round(t,1),'s')
