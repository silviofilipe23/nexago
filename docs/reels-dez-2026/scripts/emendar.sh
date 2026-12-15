#!/bin/bash
# emendar.sh <nome> : junta raw/<nome>.mov + raw/<nome>_p2.mov (corta o parado do início da parte 2)
R=~/nexago-reels/raw; N=$1
# Reexecutar não pode perder a parte 1: só move se _p1 ainda não existe.
[ -f $R/${N}_p1.mov ] || mv $R/$N.mov $R/${N}_p1.mov
ffmpeg -v error -y -i $R/${N}_p1.mov -i $R/${N}_p2.mov -filter_complex "[0:v]fps=30,setpts=PTS-STARTPTS[a];[1:v]fps=30,trim=start=${2:-1.5},setpts=PTS-STARTPTS[b];[a][b]concat=n=2:v=1[v]" -map "[v]" -c:v libx264 -crf 14 -preset veryfast $R/$N.mov && echo ok
