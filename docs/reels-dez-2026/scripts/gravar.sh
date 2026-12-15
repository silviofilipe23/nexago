#!/bin/bash
# uso: gravar.sh <flow.yaml> <saida.mov> [device]
# Grava a tela do simulador enquanto o flow do Maestro roda.
FLOW=$1; OUT=$2; DEV=${3:-9C2E946A-77D2-4337-97C3-92E4926B5495}
xcrun simctl io $DEV recordVideo --codec=h264 --force "$OUT" >/dev/null 2>&1 &
REC=$!
sleep 2
maestro --device $DEV test "$FLOW" 2>&1 | grep -E "FAILED|COMPLETED|✅|❌" | tail -40
RC=${PIPESTATUS[0]}
sleep 0.5
kill -INT $REC; wait $REC 2>/dev/null
echo "rc=$RC dur=$(ffprobe -v error -show_entries format=duration -of csv=p=0 "$OUT")"
