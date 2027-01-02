#!/usr/bin/env bash
# The film of the solo with its sound: tools/band/mv/solo.sh [width]     (2560 if not said)
set -euo pipefail
cd "$(dirname "$0")/../../.."; out=.voice_build/band/mv; w="${1:-2560}"; rm -rf "$out/frames"
# On laptops with two graphics cards: the fast one
if command -v nvidia-smi >/dev/null; then export __NV_PRIME_RENDER_OFFLOAD=1 __GLX_VENDOR_LIBRARY_NAME=nvidia; [ -f /usr/share/glvnd/egl_vendor.d/10_nvidia.json ] && export __EGL_VENDOR_LIBRARY_FILENAMES=/usr/share/glvnd/egl_vendor.d/10_nvidia.json; fi
pids=(); for i in 0 1; do blender -b --factory-startup --python-exit-code 1 -P tools/band/mv/solo.py -- "$out" film "$w" $i 2 > "$out/film$i.log" 2>&1 & pids+=($!); done
for p in "${pids[@]}"; do wait "$p" || { grep -hE 'Error|line [0-9]' "$out"/film?.log; exit 1; }; done
ffmpeg -v error -y -framerate 24 -i "$out/frames/%05d.png" -ss 78 -i .voice_build/band/empty_chair/empty_chair.wav -map 0:v -map 1:a -shortest -vf "scale=out_color_matrix=bt709:out_range=tv,format=yuv420p" \
  -colorspace bt709 -color_primaries bt709 -color_trc bt709 -c:v libx264 -preset slow -crf 16 -c:a aac -b:a 320k -movflags +faststart "$out/yuna_solo.mp4"
echo "$out/yuna_solo.mp4"
