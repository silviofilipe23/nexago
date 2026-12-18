# Impeccable (skill de design) na Nexa

Fonte: https://github.com/pbakaus/impeccable — versão `4.13.16` (commit `e27f603`), licença Apache 2.0.

## O que está instalado
- **Skill** em `.claude/skills/impeccable/` (cópia do build de Claude Code do repo, sem alterações).
  Invocação: `/impeccable <comando> <alvo>`, ex.: `/impeccable critique a tela de inscrição`.
  Comandos: `critique`, `audit`, `polish`, `harden`, `bolder`, `quieter`, `layout`, `typeset`,
  `colorize`, `animate`, `adapt`, `clarify`, `onboard`, `shape`, `init`, `document`, `extract`, etc.
- **Subagentes** em `.claude/agents/impeccable-*.md` (usados pela skill em critique/polish/document).
- **`.gitignore`**: bloco `impeccable-ignore-start/end` com o estado efêmero de `.impeccable/`.

## O que ficou de fora (de propósito)
- **Hook de design** (`SessionStart` / `PostToolUse` em Edit|Write / `Stop`). Ele roda o detector em
  toda edição e uma varredura de até 30 s no fim de cada sessão, para todo mundo no repo. O detector é
  só web (HTML/CSS); o app Flutter não ganha nada com ele. Para ligar nos portais Angular:
  `npx impeccable install --providers=claude --scope=project` (escreve o hook em `.claude/settings.json`).

## Primeiro uso
- A skill baixa um motor (binário) uma vez em `~/.impeccable/bin/`, a partir dos releases do GitHub,
  com checksum conferido. Sem rede: `IMPECCABLE_OFFLINE=1`.
- Rode `/impeccable init` uma vez: escreve `PRODUCT.md` (público, plataforma, restrições).
  Para o app, `## Platform` = `adaptive` (Flutter): os comandos seguem HIG/Material 3 e o `audit`
  lê o código Flutter. `/impeccable document` escreve `DESIGN.md` a partir do sistema visual atual.
- Telemetria: pergunta uma vez. Desligar no projeto: `"telemetry": false` em `.impeccable/config.json`.

## Convivência
`nexago-design-system`, `nexago-ui-ux` e as regras do produto vencem: a própria skill manda honrar
o brief e o `DESIGN.md` existente. Use o impeccable para critique/audit/polish em telas que já existem.

## Atualizar
```bash
git clone --depth 1 https://github.com/pbakaus/impeccable.git /tmp/impeccable
rm -rf .claude/skills/impeccable && cp -R /tmp/impeccable/.claude/skills/impeccable .claude/skills/
cp /tmp/impeccable/.claude/agents/impeccable-*.md .claude/agents/
```
Atualize a versão acima. Não instalar também pelo plugin (`/plugin marketplace add pbakaus/impeccable`):
duplica a skill.
