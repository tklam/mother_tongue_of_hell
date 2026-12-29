#!/bin/sh
# Films the game with its sound: tools/make_video.sh out.mp4 [width height]
# Also writes out_opening.mp4 and out_gameplay.mp4.   (needs ffmpeg and about 2 GB of disk)
set -e
out="$1"; w="${2:-1080}"; h="${3:-1920}"
mkdir -p "$(dirname "$out")"; tmp="$(mktemp -d "$(cd "$(dirname "$out")" && pwd)/film.XXXXXX")"
trap 'rm -rf "$tmp"' EXIT
godot --path . --resolution 320x320 --fixed-fps 30 --write-movie "$tmp/sound.avi" -s tools/record_video.gd -- "$tmp" "$w" "$h"
# The sound of the scenes that were filmed, without the loading between them.
sound="$(awk '{a=$1/30; b=$2/30; printf "[1:a]atrim=%f:%f,asetpts=PTS-STARTPTS,afade=in:d=0.05,afade=out:st=%f:d=0.15[s%d];", a, b, b-a-.15, NR; all=all "[s" NR "]"} END {printf "%sconcat=n=%d:v=0:a=1,loudnorm=I=-16:TP=-1.5[a]", all, NR}' "$tmp/cuts.txt")"
cat "$tmp/cuts.txt"; ls "$tmp" | grep -c jpg
cut="$(awk 'NR==1 {printf "%f", ($2-$1)/30}' "$tmp/cuts.txt")"
ffmpeg -v error -y -framerate 30 -i "$tmp/%05d.jpg" -i "$tmp/sound.avi" -filter_complex "$sound" -map 0:v -map "[a]" \
  -vf "scale=out_color_matrix=bt709:out_range=tv,format=yuv420p" -colorspace bt709 -color_primaries bt709 -color_trc bt709 \
  -force_key_frames "$cut" -c:v libx264 -preset slow -crf 21 -c:a aac -b:a 160k -ar 48000 -shortest -movflags +faststart "$out"
ffmpeg -v error -y -i "$out" -t "$cut" -c copy -movflags +faststart "${out%.mp4}_opening.mp4"
ffmpeg -v error -y -ss "$cut" -i "$out" -c copy -movflags +faststart "${out%.mp4}_gameplay.mp4"
