#!/bin/bash
# preview.sh APP.mov HOME.mov   Cuts ../preview.mp4 (886 × 1920, silent) out of two recordings of the simulator. The times are those of Dec 25 2026.
cd "$(dirname "$0")"
c(){ echo "[$1:v]fps=30,trim=$2:$3,setpts=PTS-STARTPTS,scale=886:-2:flags=lanczos,crop=886:1920,setsar=1[$4];"; }
ffmpeg -v error -y -i "$1" -i "$2" -f lavfi -i anullsrc=r=48000:cl=stereo -filter_complex "$(c 0 7.6 16.5 a)$(c 1 8.7 12.6 b)$(c 1 13.7 16 d)$(c 1 17.9 20.8 e)[b][d][e]concat=n=3[h];[a]settb=1/30[a1];[h]settb=1/30[h1];[a1][h1]xfade=transition=fade:duration=0.4:offset=8.5,scale=out_range=tv,format=yuv420p[v]" \
  -map '[v]' -map 2:a -shortest -r 30 -c:v h264_videotoolbox -profile:v high -b:v 3400k -c:a aac -b:a 256k -movflags +faststart ../preview.mp4
