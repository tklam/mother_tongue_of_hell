#!/usr/bin/env bash
# The music video, or a part of it: tools/band/mv/film.sh <song.wav> <style> <seed> [place or any] [first bar] [bars or all] [width] [film.mp4]
# Without a name the film goes to .voice_build/band/mv/film_<style>_<seed>.mp4. Stopped half way? The same command goes on from the last finished picture.
set -euo pipefail
wav="$(realpath "$1")"; style="$2"; seed="$3"; place="${4:-any}"; first="${5:-0}"; bars="${6:-all}"; w="${7:-2560}"; to="${8:-}"; [ -z "$to" ] || to="$(realpath "$to")"
cd "$(dirname "$0")/../../.."; out=.voice_build/band/mv; to="${to:-$PWD/$out/film_${style}_$seed.mp4}"
command -v blender >/dev/null || { echo "Blender 5.2 or later is missing."; exit 1; }
if command -v nvidia-smi >/dev/null; then export __NV_PRIME_RENDER_OFFLOAD=1 __GLX_VENDOR_LIBRARY_NAME=nvidia; [ -f /usr/share/glvnd/egl_vendor.d/10_nvidia.json ] && export __EGL_VENDOR_LIBRARY_FILENAMES=/usr/share/glvnd/egl_vendor.d/10_nvidia.json; fi
long=$(ffprobe -v error -show_entries format=duration -of csv=p=0 "$wav")
read -r from len < <(python3 -c "
import sys; sys.path.insert(0, 'tools/band'); import compose
s = compose.compose('$style', $seed)[0]; a = s.seconds($first * 8); print(a, $long - a if '$bars' == 'all' else s.seconds(int('$bars'.replace('all', '0')) * 8))")
code=$(cat tools/band/mv/*.py tools/band/{engine,compose,jsong}.py | sha256sum | cut -c1-10); pics="$out/frames/${style}_${seed}_${place}_${first}_${bars}_${w}_$code"; mkdir -p "$pics"
pids=(); trap 'kill "${pids[@]}" 2>/dev/null || true' EXIT
for i in 0 1; do blender -b --factory-startup --python-exit-code 1 -P tools/band/mv/film.py -- "$pics" film "$style" "$seed" "$place" "$first" "$len" "$w" $i 2 > "$out/film$i.log" 2>&1 & pids+=($!); done
for p in "${pids[@]}"; do wait "$p" || { grep -hE 'Error|line [0-9]' "$out"/film?.log || tail -n 5 "$out"/film?.log; exit 1; }; done
trap - EXIT
fade=""; [ "$bars" = all ] && fade="fade=t=out:st=$(python3 -c "print(max(0, $len - 2))"):d=2,"
ffmpeg -v error -y -framerate 24 -i "$pics/%05d.png" -ss "$from" -i "$wav" -map 0:v -map 1:a -shortest -vf "${fade}scale=out_color_matrix=bt709:out_range=tv,format=yuv420p" -colorspace bt709 -color_primaries bt709 -color_trc bt709 -c:v libx264 -preset slow -crf 17 -c:a aac -b:a 320k -movflags +faststart "$to.part.mp4"
mv "$to.part.mp4" "$to"; rm -r "$pics"; grep -h FILMED "$out"/film?.log; echo "$to"
