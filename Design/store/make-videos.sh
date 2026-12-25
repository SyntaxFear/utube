#!/bin/bash
# The first set (Dec 24 2026). Since Dec 25 2026 the pictures and the header come from shots/ (node render.cjs, node wide.cjs).
cd /private/tmp/claude-501/s/539863485754/scratchpad/shots
read -r X1 Y1 PW PH < <(sed -n 1p pos.txt); read -r X2 Y2 _ < <(sed -n 2p pos.txt); PW=$((PW/2*2)); PH=$((PH/2*2)); RR=$((PW*122/1000))
[ -f mask.swift ] || cat > mask.swift <<'S'
import AppKit
let a = CommandLine.arguments, w = Int(a[1])!, h = Int(a[2])!, r = Double(a[3])!
let b = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: w, pixelsHigh: h, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: b); let q = NSRect(x: 0, y: 0, width: w, height: h); NSColor.black.setFill(); q.fill(); NSColor.white.setFill(); NSBezierPath(roundedRect: q, xRadius: r, yRadius: r).fill()
try! b.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: "mask.png"))
S
swift mask.swift $PW $PH $RR
A=../check/demo.mov; B=../check/demo2.mov
ffmpeg -v error -y -loop 1 -framerate 30 -i header-back.png -ss 1.5 -t 18 -i $A -ss 5.5 -t 18 -i $B -loop 1 -framerate 30 -i mask.png -f lavfi -i anullsrc=r=48000:cl=stereo -filter_complex "[3:v]format=gray,split[m1][m2];[1:v]fps=30,scale=${PW}:${PH},setpts=(PTS-STARTPTS)/1.2,format=yuv420p[a0];[a0][m1]alphamerge[a];[2:v]fps=30,scale=${PW}:${PH},setpts=(PTS-STARTPTS)/1.2,format=yuv420p[b0];[b0][m2]alphamerge[b];[0:v][a]overlay=${X1}:${Y1}:eof_action=repeat[t];[t][b]overlay=${X2}:${Y2}:eof_action=repeat,format=yuv420p[v]" -map "[v]" -map 4:a -t 15 -c:v libx264 -preset veryfast -profile:v high -crf 20 -r 30 -c:a aac -b:a 256k -movflags +faststart header.mp4 &
ffmpeg -v error -y -ss 1.5 -t 17 -i $A -ss 5.5 -i $B -f lavfi -i anullsrc=r=48000:cl=stereo -filter_complex "[0:v]fps=30,scale=886:-2,crop=886:1920,setpts=(PTS-STARTPTS)/1.38[a];[1:v]fps=30,scale=886:-2,crop=886:1920,setpts=(PTS-STARTPTS)/1.38[b];[a][b]concat=n=2:v=1,fps=30,format=yuv420p[v]" -map "[v]" -map 2:a -t 25.5 -c:v libx264 -profile:v high -level 4.0 -b:v 5M -maxrate 7M -bufsize 10M -r 30 -c:a aac -b:a 256k -movflags +faststart preview.mp4 &
wait
for f in header preview; do ffprobe -v error -show_entries stream=codec_name,width,height,r_frame_rate -show_entries format=duration,size -of csv=p=0 $f.mp4; done
sips -Z 1300 search.jpg --out s1.png >/dev/null; ffmpeg -v error -y -ss 10 -i header.mp4 -vf scale=1300:-1 -frames:v 1 s2.png; ffmpeg -v error -y -i preview.mp4 -vf "fps=1/3,scale=140:-1,tile=9x1" -frames:v 1 s3.png
ffmpeg -v error -y -i s1.png -i s2.png -filter_complex "[0:v]scale=1300:-2[a];[1:v]scale=1300:-2[b];[a][b]vstack" -frames:v 1 s4.png
