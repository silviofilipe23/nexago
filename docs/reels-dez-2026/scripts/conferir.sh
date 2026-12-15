#!/bin/bash
# conferir.sh <nome> [t1 t2 ...]: tira quadros do final e monta uma tira para revisão
N=$1; shift; F=~/nexago-reels/final/$N.mp4; D=~/nexago-reels/frames/$N; mkdir -p $D; rm -f $D/*.png
TS=${@:-"1 6 11 16 21"}
i=0; IN=""; for t in $TS; do ffmpeg -v error -y -ss $t -i $F -frames:v 1 -vf scale=360:-1 $D/f$i.png; IN="$IN -i $D/f$i.png"; i=$((i+1)); done
ffmpeg -v error -y $IN -filter_complex "hstack=$i" $D/tira.png && echo $D/tira.png
