#!/usr/bin/env python3
"""Importa uma narração gerada no Higgsfield (ElevenLabs, voz Andre) e cria os tempos da legenda.

uso: narrar_hf.py <nome> <url_ou_arquivo>
  nome = <data>_<perfil> (ex.: 2026-12-15_arena)
Saída: audio/<nome>.wav (48 kHz mono, loudnorm) e audio/<nome>.json [{t0,t1,texto}].

A narração vem inteira (prosódia natural). As frases da legenda são casadas com as
pausas do áudio: para cada fronteira entre frases, a pausa mais próxima da posição
esperada (proporcional ao número de caracteres), favorecendo as pausas longas, sempre em ordem.
"""
import json, os, re, subprocess, sys, tempfile, urllib.request

ROOT = os.path.expanduser('~/nexago-reels')
SR = 48000
PESO_PAUSA = 4.0   # pausa de fim de frase é mais longa que a de vírgula
P = {'Atleta': 'atleta', 'CT': 'ct', 'Arena': 'arena', 'Organizador': 'organizador'}


def frases(texto):
    return [p for p in re.split(r'(?<=[.!?])\s+|(?<=…)\s+(?=[A-ZÀ-Ú])', texto.strip()) if p]


def dur(p):
    return float(subprocess.check_output(
        ['ffprobe', '-v', 'error', '-show_entries', 'format=duration', '-of', 'csv=p=0', p]).decode())


def pausas(wav):
    """Lista de (inicio, fim) dos silêncios internos."""
    err = subprocess.run(['ffmpeg', '-v', 'info', '-i', wav, '-af', 'silencedetect=noise=-38dB:d=0.12',
                          '-f', 'null', '-'], capture_output=True, text=True).stderr
    ini = [float(x) for x in re.findall(r'silence_start: ([\d.]+)', err)]
    fim = [float(x) for x in re.findall(r'silence_end: ([\d.]+)', err)]
    return list(zip(ini, fim))


def escolher_cortes(gaps, chars, total):
    """Escolhe uma pausa por fronteira entre frases, em ordem, minimizando a soma dos custos
    (distância da posição esperada menos o bônus de pausa longa). Programação dinâmica."""
    n = len(chars) - 1
    if n <= 0:
        return []
    soma, acc, alvos = sum(chars), 0, []
    for c in chars[:-1]:
        acc += c
        alvos.append(total * acc / soma)
    if len(gaps) < n:  # pausas insuficientes: divide proporcional
        return [(a, a) for a in alvos]

    def custo(k, j):
        g = gaps[j]
        return abs((g[0] + g[1]) / 2 - alvos[k]) - PESO_PAUSA * (g[1] - g[0])

    inf = float('inf')
    m = len(gaps)
    best = [[inf] * m for _ in range(n)]
    prev = [[-1] * m for _ in range(n)]
    for j in range(m):
        best[0][j] = custo(0, j)
    for k in range(1, n):
        melhor, arg = inf, -1
        for j in range(m):
            if j > 0 and best[k - 1][j - 1] < melhor:
                melhor, arg = best[k - 1][j - 1], j - 1
            if arg >= 0:
                best[k][j] = melhor + custo(k, j)
                prev[k][j] = arg
    j = min(range(m), key=lambda x: best[n - 1][x])
    idx = []
    for k in range(n - 1, -1, -1):
        idx.append(j)
        j = prev[k][j]
    return [gaps[i] for i in reversed(idx)]


def main():
    nome, src = sys.argv[1], sys.argv[2]
    data, perfil = nome.split('_')
    item = next(i for i in json.load(open(f'{ROOT}/work/roteiros.json'))
                if i['data'] == data and P[i['perfil']] == perfil)
    fr = frases(item['narracao'])
    tmp = tempfile.mkdtemp()
    mp3 = src if os.path.exists(src) else f'{tmp}/n.mp3'
    if mp3 != src:
        urllib.request.urlretrieve(src, mp3)
    os.makedirs(f'{ROOT}/audio/hf', exist_ok=True)
    guarda = f'{ROOT}/audio/hf/{nome}.mp3'
    if os.path.abspath(mp3) != guarda:
        subprocess.run(['cp', mp3, guarda], check=True)
    out = f'{ROOT}/audio/{nome}.wav'
    # corta silêncio das pontas e normaliza
    subprocess.run(['ffmpeg', '-y', '-v', 'error', '-i', mp3, '-af',
                    'silenceremove=start_periods=1:start_threshold=-45dB,areverse,'
                    'silenceremove=start_periods=1:start_threshold=-45dB,areverse,'
                    'loudnorm=I=-16:TP=-1.5:LRA=7', '-ar', str(SR), '-ac', '1', out], check=True)
    total = dur(out)
    gaps = [g for g in pausas(out) if 0.2 < g[0] < total - 0.2]
    chars = [len(f) for f in fr]
    soma = sum(chars)
    cortes = escolher_cortes(gaps, chars, total)
    segs, t0 = [], 0.0
    for k, f in enumerate(fr):
        t1 = cortes[k][0] if k < len(cortes) else total
        segs.append({'t0': round(t0, 3), 't1': round(t1, 3), 'texto': f})
        if k < len(cortes):
            t0 = cortes[k][1]
    json.dump(segs, open(f'{ROOT}/audio/{nome}.json', 'w'), ensure_ascii=False, indent=1)
    print(nome, round(total, 1), 's', len(fr), 'frases', len(gaps), 'pausas')


if __name__ == '__main__':
    main()
