#!/bin/bash
# rec.sh start <saida.mov> [dev] | rec.sh stop [dev] | rec.sh run <flow.yaml> [dev]
DEV=${3:-${DEV:-9C2E946A-77D2-4337-97C3-92E4926B5495}}
PIDF=~/nexago-reels/work/rec_$DEV.pid
case $1 in
  start) xcrun simctl io $DEV recordVideo --codec=h264 --force "$2" >/dev/null 2>&1 & echo $! > $PIDF; sleep 1.5; echo started;;
  stop) kill -INT $(cat $PIDF); sleep 2; echo stopped;;
  run) maestro --device $DEV test "$2" 2>&1 | grep -E "FAILED|COMPLETED" | grep -v "Wait for animation\|__pausa__" | tail -30;;
esac
