#!/bin/bash
# preview.sh APP.mov HOME.mov   Cuts ../preview.mp4 (886 × 1920, silent) out of two recordings of the simulator. The times are those of Dec 25 2026.
# The store page does not mention YouTube (the owner's wish), so the small print of the equalizer is left out: the sheet comes in by a fade, with that text covered.
cd "$(dirname "$0")"
c(){ echo "[$1:v]fps=30,trim=$2:$3,setpts=PTS-STARTPTS,scale=886:-2:flags=lanczos,crop=886:1920,setsar=1${5:+,$5},settb=1/30[$4];"; }
ffmpeg -v error -y -i "$1" -i "$2" -f lavfi -i anullsrc=r=48000:cl=stereo -filter_complex "$(c 0 7.6 13 p)$(c 0 13.9 16.6 q 'drawbox=x=52:y=1618:w=782:h=122:color=white:t=fill')$(c 1 8.7 12.6 b)$(c 1 13.7 16 d)$(c 1 17.9 20.8 e)[b][d][e]concat=n=3[h0];[h0]settb=1/30[h];[p][q]xfade=transition=fade:duration=0.3:offset=5.1[a];[a][h]xfade=transition=fade:duration=0.4:offset=7.4,scale=out_range=tv,format=yuv420p[v]" \
  -map '[v]' -map 2:a -shortest -r 30 -c:v h264_videotoolbox -profile:v high -b:v 3400k -c:a aac -b:a 256k -movflags +faststart ../preview.mp4
