#!/usr/bin/env python3
"""Gera YAML do Maestro a partir de uma spec compacta (uma ação por linha):
  tap <texto/regex>      | tapxy <x%>,<y%> | pausa <seg> | rolar [desce|sobe] | voltar
  digitar <texto>        | esperar <texto> | # comentário (vira comentário no YAML)
Uso: flow.py spec.txt > flow.yaml"""
import sys, json
out = ["appId: br.com.nexago.nexagoApp", "---"]
head = []
for raw in open(sys.argv[1], encoding='utf-8'):
    l = raw.rstrip('\n')
    if not l.strip(): continue
    if l.startswith('#'): head.append(l); continue
    cmd, _, arg = l.strip().partition(' ')
    q = lambda s: json.dumps(s, ensure_ascii=False)
    if cmd == 'tap':
        out += [f"- tapOn: {q('(?s)'+arg)}", "- waitForAnimationToEnd"]
    elif cmd == 'tapopt':
        out += ["- tapOn:", f"    text: {q('(?s)'+arg)}", "    optional: true", "- waitForAnimationToEnd"]
    elif cmd == 'tapxy':
        out += [f"- tapOn: {{point: {q(arg)}}}", "- waitForAnimationToEnd"]
    elif cmd == 'pausa':
        ms = int(float(arg or 1.5)*1000)
        out += ["- extendedWaitUntil:", '    visible: "__pausa__"', f"    timeout: {ms}", "    optional: true"]
    elif cmd == 'rolar':
        if arg == 'sobe': out.append('- swipe: {start: "50%,35%", end: "50%,75%", duration: 1200}')
        elif arg == 'pouco': out.append('- swipe: {start: "50%,70%", end: "50%,50%", duration: 900}')
        else: out.append('- swipe: {start: "50%,75%", end: "50%,35%", duration: 1200}')
    elif cmd == 'voltar':
        out += ['- tapOn: {point: "7%,9%"}', "- waitForAnimationToEnd"]
    elif cmd == 'digitar':
        out += [f"- inputText: {q(arg)}"]
    elif cmd == 'teclado':
        out += [f"- tapOn: {q('(?s)'+arg)}" if arg else '- pressKey: Enter', "- waitForAnimationToEnd"]
    elif cmd == 'ate':
        out += [f"- scrollUntilVisible: {{element: {q('(?s)'+arg)}, direction: DOWN, timeout: 15000, speed: 30}}"]
    elif cmd == 'apagar':
        out += [f"- eraseText: {int(arg or 10)}"]
    elif cmd == 'esperar':
        out += ["- extendedWaitUntil:", f"    visible: {q('(?s)'+arg)}", "    timeout: 10000"]
    else:
        sys.exit(f"ação desconhecida: {l}")
print("\n".join(head + out))
