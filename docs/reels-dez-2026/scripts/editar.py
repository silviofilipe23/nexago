#!/usr/bin/env python3
"""Monta um Reel 1080x1920 a partir da gravação de tela + roteiro.

uso: editar.py <data> <perfil> [--sem-audio]
  lê  work/roteiros.json, raw/<data>_<perfil>.mov, audio/<data>_<perfil>.{wav,json} (narração)
      ou trilha/trilha.m4a (itens "Trilha livre")
  grava final/<data>_<perfil>.mp4 e capas/<data>_<perfil>.png

Estrutura: 0–2 s gancho · tela do app num iPhone com os textos_tela no terço superior
(+ legenda da narração) · últimos 2,5 s tela final com logo, "Baixe o nexaGO" e nexago.com.br.
"""
import json, os, re, subprocess, sys, tempfile
from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = os.path.expanduser('~/nexago-reels')
REPO = os.environ.get('NEXAGO_REPO', os.path.expanduser('~/Documents/projects/volley/nexago'))
FONT = f'{REPO}/nexago_app/assets/fonts/Sora/Sora-Variable.ttf'
LOGO = f'{REPO}/nexago_app/assets/images/nexago_logo.png'
W, H, FPS = 1080, 1920, 30
BG = (5, 5, 5)
ORANGE = (255, 106, 26)
WHITE = (245, 245, 245)
GREY = (170, 170, 170)

HOOK = 2.0            # gancho
OUTRO = 2.5           # tela final
LEAD = 0.25           # narração começa logo no gancho
TAIL = 0.6            # respiro depois da fala
MIN_DUR, MAX_DUR = 20.0, 30.0
MAX_SPEED = 3.0       # acelera a gravação até 3x para caber
# moldura do iPhone
PH_H = 1040
PH_W = round(PH_H * 1206 / 2622)
BEZEL = 16
PH_X = (W - PH_W) // 2
PH_Y = 500
SUB_Y = PH_Y + PH_H + BEZEL + 28   # legenda abaixo do celular
TXT_Y = 250                        # textos_tela (terço superior)
PERFIS = {'atleta': 'Atleta', 'ct': 'CT', 'arena': 'Arena', 'organizador': 'Organizador'}


def font(size, weight=700):
    f = ImageFont.truetype(FONT, size)
    try:
        f.set_variation_by_axes([weight])
    except Exception:
        pass
    return f


def wrap(draw, text, fnt, maxw):
    words, lines, cur = text.split(), [], ''
    for w in words:
        t = (cur + ' ' + w).strip()
        if draw.textlength(t, font=fnt) <= maxw or not cur:
            cur = t
        else:
            lines.append(cur)
            cur = w
    if cur:
        lines.append(cur)
    if len(lines) == 2:  # duas linhas: equilibra, sem palavra sozinha embaixo
        best = None
        for i in range(1, len(words)):
            a, b = ' '.join(words[:i]), ' '.join(words[i:])
            la, lb = draw.textlength(a, font=fnt), draw.textlength(b, font=fnt)
            if max(la, lb) <= maxw and (best is None or max(la, lb) < best[0]):
                best = (max(la, lb), [a, b])
        if best:
            lines = best[1]
    return lines


def fit_lines(text, maxw, size, min_size, max_lines, weight=800):
    d = ImageDraw.Draw(Image.new('RGB', (10, 10)))
    while True:
        f = font(size, weight)
        lines = wrap(d, text, f, maxw)
        widest = max(d.textlength(l, font=f) for l in lines)
        if (len(lines) <= max_lines and widest <= maxw) or size <= min_size:
            return f, lines
        size -= 4


def glow_bg():
    im = Image.new('RGB', (W, H), BG)
    glow = Image.new('RGB', (W, H), BG)
    g = ImageDraw.Draw(glow)
    g.ellipse((W * 0.05, -H * 0.12, W * 0.95, H * 0.30), fill=(48, 18, 3))
    g.ellipse((W * 0.2, H * 0.78, W * 0.8, H * 1.1), fill=(26, 9, 1))
    glow = glow.filter(ImageFilter.GaussianBlur(160))
    return Image.blend(im, glow, 1.0)


def logo(size):
    im = Image.open(LOGO).convert('RGBA')
    px = im.load()
    for y in range(im.height):
        for x in range(im.width):
            r, g, b, a = px[x, y]
            if r > 235 and g > 235 and b > 235:
                px[x, y] = (0, 0, 0, 0)
    return im.resize((size, size), Image.LANCZOS)


def draw_centered(img, lines, fnt, y, fill, spacing=1.12, highlight=None):
    d = ImageDraw.Draw(img)
    lh = fnt.size * spacing
    for i, l in enumerate(lines):
        tw = d.textlength(l, font=fnt)
        d.text(((W - tw) / 2, y + i * lh), l, font=fnt, fill=fill)
    return y + len(lines) * lh


def card_hook(gancho, path):
    img = glow_bg()
    f, lines = fit_lines(gancho, W - 160, 112, 64, 4)
    total = len(lines) * f.size * 1.12
    y = (H - total) / 2 - 60
    draw_centered(img, lines, f, y, WHITE)
    d = ImageDraw.Draw(img)
    d.rounded_rectangle((W / 2 - 70, y - 70, W / 2 + 70, y - 58), 6, fill=ORANGE)
    lg = logo(84)
    img.paste(lg, ((W - 84) // 2, H - 360), lg)
    img.save(path)


def card_outro(path):
    img = glow_bg()
    lg = logo(260)
    img.paste(lg, ((W - 260) // 2, 560), lg)
    f = font(92, 800)
    d = ImageDraw.Draw(img)
    t = 'Baixe o nexaGO'
    d.text(((W - d.textlength(t, font=f)) / 2, 900), t, font=f, fill=WHITE)
    f2 = font(54, 600)
    t2 = 'nexago.com.br'
    d.text(((W - d.textlength(t2, font=f2)) / 2, 1030), t2, font=f2, fill=ORANGE)
    f3 = font(38, 500)
    t3 = 'App Store · Google Play'
    d.text(((W - d.textlength(t3, font=f3)) / 2, 1110), t3, font=f3, fill=GREY)
    img.save(path)


def card_capa(texto, perfil, path):
    img = glow_bg()
    d = ImageDraw.Draw(img)
    f, lines = fit_lines(texto, W - 160, 132, 72, 4, 800)
    total = len(lines) * f.size * 1.1
    y = (H - total) / 2 - 40
    # chip do perfil
    chip = PERFIS.get(perfil, perfil).upper()
    fc = font(40, 700)
    cw = d.textlength(chip, font=fc) + 64
    d.rounded_rectangle(((W - cw) / 2, y - 140, (W + cw) / 2, y - 66), 37, fill=ORANGE)
    d.text(((W - cw) / 2 + 32, y - 128), chip, font=fc, fill=(10, 10, 10))
    draw_centered(img, lines, f, y, WHITE, 1.1)
    lg = logo(110)
    img.paste(lg, ((W - 110) // 2, H - 420), lg)
    f2 = font(44, 700)
    t = 'nexaGO'
    d.text(((W - d.textlength(t, font=f2)) / 2, H - 290), t, font=f2, fill=WHITE)
    img.save(path)


def phone_frame(path):
    """Moldura: bezel + cantos arredondados opacos, tela transparente."""
    fw, fh = PH_W + 2 * BEZEL, PH_H + 2 * BEZEL
    pad = 60
    img = Image.new('RGBA', (fw + 2 * pad, fh + 2 * pad), (0, 0, 0, 0))
    # sombra/brilho laranja suave
    sh = Image.new('RGBA', img.size, (0, 0, 0, 0))
    ImageDraw.Draw(sh).rounded_rectangle((pad, pad, pad + fw, pad + fh), 86, fill=(255, 106, 26, 70))
    sh = sh.filter(ImageFilter.GaussianBlur(28))
    img = Image.alpha_composite(img, sh)
    body = Image.new('RGBA', img.size, (0, 0, 0, 0))
    bd = ImageDraw.Draw(body)
    bd.rounded_rectangle((pad, pad, pad + fw, pad + fh), 86, fill=(28, 28, 30, 255))
    bd.rounded_rectangle((pad + 3, pad + 3, pad + fw - 3, pad + fh - 3), 83, fill=(12, 12, 12, 255))
    # recorta a tela (raio interno)
    hole = Image.new('L', img.size, 0)
    ImageDraw.Draw(hole).rounded_rectangle(
        (pad + BEZEL, pad + BEZEL, pad + BEZEL + PH_W, pad + BEZEL + PH_H), 70, fill=255)
    a = body.getchannel('A')
    a = Image.composite(Image.new('L', img.size, 0), a, hole)
    body.putalpha(a)
    img = Image.alpha_composite(img, body)
    img.putalpha(Image.composite(Image.new('L', img.size, 0), img.getchannel('A'), hole))
    img.save(path)
    return PH_X - BEZEL - pad, PH_Y - BEZEL - pad


def text_chip(texto, path):
    """Texto da tela (terço superior): branco grande com o trecho após '→' em laranja."""
    img = Image.new('RGBA', (W, 230), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    f, lines = fit_lines(texto, W - 140, 78, 50, 2, 800)
    lh = f.size * 1.15
    y0 = (230 - len(lines) * lh) / 2
    for i, l in enumerate(lines):
        tw = d.textlength(l, font=f)
        x = (W - tw) / 2
        y = y0 + i * lh
        if '→' in l:
            fa = ImageFont.truetype('/System/Library/Fonts/SFNS.ttf', f.size)
            partes = [p.strip() for p in l.split('→')]
            seta = ' → '
            tw = sum(d.textlength(p, font=f) for p in partes) + d.textlength(seta, font=fa) * (len(partes) - 1)
            x = (W - tw) / 2
            for n, p in enumerate(partes):
                if n:
                    d.text((x, y + f.size * 0.02), seta, font=fa, fill=ORANGE)
                    x += d.textlength(seta, font=fa)
                d.text((x, y), p, font=f, fill=WHITE if n == 0 else ORANGE)
                x += d.textlength(p, font=f)
        else:
            d.text((x, y), l, font=f, fill=WHITE if i == 0 else ORANGE)
    img.save(path)


def sub_png(texto, path):
    img = Image.new('RGBA', (W, 170), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    f, lines = fit_lines(texto, W - 200, 46, 34, 2, 650)
    lh = f.size * 1.2
    bw = max(d.textlength(l, font=f) for l in lines) + 56
    bh = len(lines) * lh + 30
    d.rounded_rectangle(((W - bw) / 2, 0, (W + bw) / 2, bh), 24, fill=(0, 0, 0, 190))
    for i, l in enumerate(lines):
        tw = d.textlength(l, font=f)
        d.text(((W - tw) / 2, 14 + i * lh), l, font=f, fill=WHITE)
    img.save(path)


CONECTIVOS = {'e', 'de', 'do', 'da', 'dos', 'das', 'o', 'a', 'os', 'as', 'em', 'no', 'na', 'nos', 'nas',
              'pra', 'pro', 'que', 'com', 'ou', 'um', 'uma', 'por', 'pelo', 'pela', 'se', 'sem', 'à', 'ao'}
MAX_PALAVRAS = 7


def partir_frase(words):
    """Blocos de até 7 palavras, quebrando de preferência em vírgula e nunca deixando
    conectivo (e, de, no...) pendurado no fim do bloco."""
    parts, cur = [], []
    for i, w in enumerate(words):
        cur.append(w)
        resta = len(words) - i - 1
        pausa = w[-1] in ',:;…' and len(cur) >= 3 and resta >= 2
        cheio = len(cur) >= MAX_PALAVRAS and resta >= 2
        if pausa or cheio:
            leva = []
            while len(cur) > 2 and cur[-1].lower().strip(',:;') in CONECTIVOS:
                leva.insert(0, cur.pop())
            parts.append(cur)
            cur = leva
    if cur:
        parts.append(cur)
    return [' '.join(p) for p in parts]


def chunks_legenda(segs, offset):
    """Quebra cada frase em blocos curtos, tempo proporcional às letras."""
    out = []
    for s in segs:
        parts = partir_frase(s['texto'].split())
        tot = sum(len(p) for p in parts)
        t = s['t0']
        for p in parts:
            dt = (s['t1'] - s['t0']) * len(p) / tot
            out.append((t + offset, t + dt + offset, p))
            t += dt
    return out


OCR = os.path.expanduser('~/nexago-reels/scripts/ocr/ocr')
# termos de pessoas reais que nunca podem aparecer (nomes, chaves Pix), separados por |.
# Ficam fora do repositório: env BLOQUEADOS ou ~/nexago-reels/work/bloqueados.txt.
_BLOQ_ARQ = os.path.expanduser('~/nexago-reels/work/bloqueados.txt')
BLOQUEADOS = os.environ.get('BLOQUEADOS') or (
    open(_BLOQ_ARQ).read().strip() if os.path.exists(_BLOQ_ARQ) else '')


def mascaras(raw, ini, usado, tmp):
    """OCR (Vision) em 4 quadros/s; devolve caixas a borrar [(t0,t1,x,y,w,h)] em px do raw, t relativo a ini."""
    if not BLOQUEADOS:
        sys.exit('BLOQUEADOS vazio: defina a env ou ~/nexago-reels/work/bloqueados.txt')
    fd = f'{tmp}/ocr'
    os.makedirs(fd, exist_ok=True)
    subprocess.run(['ffmpeg', '-v', 'error', '-ss', f'{ini:.3f}', '-t', f'{usado + 0.5:.3f}', '-i', raw,
                    '-vf', 'fps=4,scale=603:-1', f'{fd}/f%05d.png'], check=True)
    res = json.loads(subprocess.check_output([OCR, fd, BLOQUEADOS]).decode() or '{}')
    RW, RH = 1206, 2622
    boxes = []
    for f, bs in res.items():
        t = (int(f[1:6]) - 1) / 4
        for x, y, w, h in bs:
            # alarga a caixa (linha inteira do nome + margem)
            px, py, pw, ph = x * RW - 30, y * RH - 14, w * RW + 60, h * RH + 28
            boxes.append([t - 0.3, t + 0.35, max(0, px), max(0, py), min(RW, pw), ph])
    # junta detecções seguidas da mesma região
    boxes.sort(key=lambda b: (round(b[3] / 40), round(b[2] / 40), b[0]))
    out = []
    for b in boxes:
        o = out[-1] if out else None
        if o and abs(o[3] - b[3]) < 40 and abs(o[2] - b[2]) < 60 and b[0] <= o[1] + 0.3:
            o[1] = max(o[1], b[1]); o[4] = max(o[4], b[4]); o[5] = max(o[5], b[5])
        else:
            out.append(list(b))
    return [[max(0, a), b, int(x), int(y), int(min(w, RW - x)) // 2 * 2, int(min(h, RH - y)) // 2 * 2]
            for a, b, x, y, w, h in out]


def compactar(raw, out, keep=1.4, minfreeze=1.6):
    """Encurta trechos parados (> minfreeze s) para keep s. Mantém o ritmo e tira a espera do Maestro."""
    r = subprocess.run(['ffmpeg', '-hide_banner', '-i', raw, '-vf',
                        f'scale=200:-1,freezedetect=n=0.002:d={minfreeze}', '-an', '-f', 'null', '-'],
                       capture_output=True, text=True)
    st = [float(x) for x in re.findall(r'freeze_start: ([\d.]+)', r.stderr)]
    en = [float(x) for x in re.findall(r'freeze_end: ([\d.]+)', r.stderr)]
    total = dur(raw)
    en += [total] * (len(st) - len(en))
    segs, cur = [], 0.0
    for i, (a, b) in enumerate(zip(st, en)):
        k = 1.0 if i == 0 and a < 0.3 else keep          # início: só 1 s da 1ª tela
        if b - a > k:
            segs.append((cur, a + k))
            cur = b
    segs.append((cur, total))
    segs = [(a, b) for a, b in segs if b - a > 0.05]
    sel = '+'.join(f'between(t,{a:.3f},{b:.3f})' for a, b in segs)
    subprocess.run(['ffmpeg', '-v', 'error', '-y', '-i', raw, '-vf',
                    f"fps=30,select='{sel}',setpts=N/30/TB", '-an', '-c:v', 'libx264', '-crf', '14',
                    '-preset', 'veryfast', out], check=True)
    return dur(out)


def dur(p):
    return float(subprocess.check_output(
        ['ffprobe', '-v', 'error', '-show_entries', 'format=duration', '-of', 'csv=p=0', p]).decode())


def inicio_movimento(raw):
    """Primeiro instante em que a tela muda (corta o tempo parado do início do Maestro)."""
    r = subprocess.run(['ffmpeg', '-hide_banner', '-i', raw, '-t', '60', '-vf',
                        'scale=200:-1,freezedetect=n=0.003:d=0.5', '-an', '-f', 'null', '-'],
                       capture_output=True, text=True)
    m = re.findall(r'freeze_start: ([\d.]+).*?\n.*?freeze_end: ([\d.]+)', r.stderr, re.S)
    if m and float(m[0][0]) < 0.3:
        return max(0.0, float(m[0][1]) - 1.2)   # deixa ~1,2 s da 1ª tela parada
    return 0.0


def main():
    data, perfil = sys.argv[1], sys.argv[2]
    nome = f'{data}_{perfil}'
    item = next(i for i in json.load(open(f'{ROOT}/work/roteiros.json'))
                if i['data'] == data and PERFIS[perfil] == i['perfil'])
    raw = f'{ROOT}/raw/{nome}.mov'
    tmp = tempfile.mkdtemp(prefix=f'reel_{nome}_')
    narrado = item['audio'] == 'Narração'

    if narrado:
        audio = f'{ROOT}/audio/{nome}.wav'
        segs = json.load(open(f'{ROOT}/audio/{nome}.json'))
        total = LEAD + dur(audio) + TAIL + OUTRO
        total = max(total, HOOK + 14 + OUTRO)
    else:
        audio = f'{ROOT}/trilha/trilha.m4a'
        segs = []
        total = None
    comp = f'{tmp}/raw_compacto.mp4'
    raw_len = compactar(raw, comp)
    raw, raw_ini = comp, 0.0
    if total is None:   # trilha: duração segue a gravação (acelerada até 1,6x), dentro de 20–30 s
        total = HOOK + raw_len / 1.6 + OUTRO
    total = min(max(total, MIN_DUR), MAX_DUR)
    main_len = total - HOOK - OUTRO
    speed = min(max(raw_len / main_len, 0.85), MAX_SPEED)
    usado = main_len * speed   # trecho da gravação que entra

    # artes
    card_hook(item['gancho'], f'{tmp}/hook.png')
    card_outro(f'{tmp}/outro.png')
    glow_bg().save(f'{tmp}/bg.png')
    fx, fy = phone_frame(f'{tmp}/frame.png')
    os.makedirs(f'{ROOT}/capas', exist_ok=True)
    card_capa(item['capa'], perfil, f'{ROOT}/capas/{nome}.png')

    textos = [t for t in item['textos_tela'] if 'baixe o nexago' not in t.lower()]
    n = len(textos)
    slot = main_len / max(n, 1)
    overlays = []   # (png, t0, t1)
    for i, t in enumerate(textos):
        p = f'{tmp}/txt{i}.png'
        text_chip(t, p)
        t0 = HOOK + i * slot
        overlays.append((p, t0 + 0.15, t0 + slot, TXT_Y))
    if narrado:
        for j, (a, b, t) in enumerate(chunks_legenda(segs, LEAD)):
            if b <= HOOK + 0.05 or a >= total - OUTRO:
                continue   # gancho e tela final já têm o texto grande
            p = f'{tmp}/sub{j}.png'
            sub_png(t, p)
            overlays.append((p, max(a, HOOK), min(b, total - OUTRO), SUB_Y))

    # ffmpeg
    args = ['ffmpeg', '-y', '-v', 'error',
            '-loop', '1', '-framerate', str(FPS), '-t', f'{total:.3f}', '-i', f'{tmp}/bg.png',
            '-ss', f'{raw_ini:.3f}', '-t', f'{usado + 0.5:.3f}', '-i', raw,
            '-loop', '1', '-framerate', str(FPS), '-t', f'{total:.3f}', '-i', f'{tmp}/frame.png',
            '-loop', '1', '-framerate', str(FPS), '-t', f'{HOOK:.3f}', '-i', f'{tmp}/hook.png',
            '-loop', '1', '-framerate', str(FPS), '-t', f'{OUTRO:.3f}', '-i', f'{tmp}/outro.png']
    base = 5
    for p, a, b, _ in overlays:
        args += ['-loop', '1', '-framerate', str(FPS), '-t', f'{total:.3f}', '-i', p]
    has_audio = os.path.exists(audio) and '--sem-audio' not in sys.argv
    if has_audio:
        args += ['-i', audio]
    aidx = base + len(overlays)

    masks = mascaras(raw, raw_ini, usado, tmp)
    fc = []
    src = '1:v'
    for k, (a, b, x, y, w, h) in enumerate(masks):
        fc.append(f'[{src}]split[m{k}a][m{k}b]')
        fc.append(f'[m{k}b]crop={w}:{h}:{x}:{y},scale=max(2\\,iw/18):max(2\\,ih/6),'
                  f'scale={w}:{h}:flags=neighbor,eq=brightness=-0.15[m{k}c]')
        fc.append(f"[m{k}a][m{k}c]overlay={x}:{y}:enable='between(t,{a:.2f},{b:.2f})'[m{k}]")
        src = f'm{k}'
    fc += [
        f'[{src}]fps={FPS},setpts=(PTS-STARTPTS)/{speed:.4f},scale={PH_W}:{PH_H}:flags=lanczos,'
        f'tpad=stop_mode=clone:stop_duration=30,trim=duration={main_len:.3f},setpts=PTS+{HOOK}/TB[scr]',
        f'[0:v][scr]overlay={PH_X}:{PH_Y}:eof_action=pass[v0]',
        f'[v0][2:v]overlay={fx}:{fy}[v1]',
    ]
    last = 'v1'
    for k, (p, a, b, y) in enumerate(overlays):
        i = base + k
        fc.append(f'[{i}:v]format=rgba,fade=in:st={a:.3f}:d=0.25:alpha=1,'
                  f'fade=out:st={max(a, b - 0.2):.3f}:d=0.2:alpha=1[o{k}]')
        fc.append(f"[{last}][o{k}]overlay=0:{y}:enable='between(t,{a:.3f},{b:.3f})'[w{k}]")
        last = f'w{k}'
    fc.append(f'[3:v]format=rgba,fade=out:st={HOOK - 0.25:.3f}:d=0.25:alpha=1[hk]')
    fc.append(f"[{last}][hk]overlay=0:0:eof_action=pass[x1]")
    fc.append(f'[4:v]format=rgba,fade=in:st=0:d=0.3:alpha=1,setpts=PTS+{total - OUTRO:.3f}/TB[ot]')
    fc.append(f'[x1][ot]overlay=0:0:eof_action=pass,format=yuv420p[vout]')
    if has_audio:
        if narrado:
            fc.append(f'[{aidx}:a]adelay={int(LEAD * 1000)}:all=1,apad,atrim=duration={total:.3f},'
                      f'afade=out:st={total - 0.4:.3f}:d=0.4[aout]')
        else:
            fc.append(f'[{aidx}:a]atrim=duration={total:.3f},afade=in:d=0.3,'
                      f'afade=out:st={total - 1.2:.3f}:d=1.2,loudnorm=I=-16:TP=-1.5[aout]')
    args += ['-filter_complex', ';'.join(fc), '-map', '[vout]']
    if has_audio:
        args += ['-map', '[aout]', '-c:a', 'aac', '-b:a', '160k', '-ar', '48000']
    args += ['-c:v', 'libx264', '-preset', 'medium', '-crf', '20', '-maxrate', '8M', '-bufsize', '12M',
             '-pix_fmt', 'yuv420p', '-r', str(FPS), '-t', f'{total:.3f}', '-movflags', '+faststart',
             f'{ROOT}/final/{nome}.mp4']
    subprocess.run(args, check=True)
    print(json.dumps({'mascaras': len(masks), 'reel': nome, 'dur': round(total, 1), 'speed': round(speed, 2),
                      'raw_ini': round(raw_ini, 1), 'raw_len': round(raw_len, 1), 'audio': has_audio}))


if __name__ == '__main__':
    main()
