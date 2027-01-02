#!/usr/bin/env bash
# The music video, or a part of it: tools/band/mv/film.sh <song.wav> <style> <seed> [place or any] [first bar] [bars or all] [width] [film.mp4]
# Without a name the film goes to .voice_build/band/mv/film_<style>_<seed>.mp4. Stopped half way? The same command goes on from the last finished picture.
# Without a graphics card the processor draws. It is slow, so it first measures itself and takes the best pictures it can finish in BAND_HOURS (9).
# BAND_CPU=1: the processor even if there is a card.   BLENDER=/path/to/blender: another Blender.
set -euo pipefail
wav="$(realpath "$1")"; style="$2"; seed="$3"; place="${4:-any}"; first="${5:-0}"; bars="${6:-all}"; w="${7:-2560}"; to="${8:-}"; [ -z "$to" ] || to="$(realpath "$to")"
cd "$(dirname "$0")/../../.."; here="$PWD"; out="$here/.voice_build/band/mv"; to="${to:-$out/film_${style}_$seed.mp4}"; B="${BLENDER:-blender}"; mkdir -p "$out/frames"; hours="${BAND_HOURS:-9}"
command -v "$B" >/dev/null || { echo "Blender 5.2 or later is missing."; exit 1; }
lead=0; [ "$first" != 0 ] || lead=1.5          # a film from the beginning opens with a second and a half of silence, and everybody still
export BAND_SAMPLES=16 BAND_EVERY=1 BAND_LEAD=$lead; flags=(-b --factory-startup --python-exit-code 1); workers=2; soft=0
draws() { rm -f "$out/tiny.png"; "$B" "${flags[@]}" -P tools/band/mv/tiny.py -- "$out/tiny.png" > "$out/tiny.log" 2>&1 || true; [ -s "$out/tiny.png" ] && rm "$out/tiny.png"; }
card() { if command -v nvidia-smi >/dev/null; then export __NV_PRIME_RENDER_OFFLOAD=1 __GLX_VENDOR_LIBRARY_NAME=nvidia; [ -f /usr/share/glvnd/egl_vendor.d/10_nvidia.json ] && export __EGL_VENDOR_LIBRARY_FILENAMES=/usr/share/glvnd/egl_vendor.d/10_nvidia.json; fi; [ -e /dev/dri/renderD128 ] || [ -e /dev/nvidia0 ]; }
if [ "${BAND_CPU:-0}" = 1 ] || ! card || ! draws; then
  soft=1; unset __NV_PRIME_RENDER_OFFLOAD __GLX_VENDOR_LIBRARY_NAME __EGL_VENDOR_LIBRARY_FILENAMES; export LIBGL_ALWAYS_SOFTWARE=1 GALLIUM_DRIVER=llvmpipe
  [ -f /usr/share/glvnd/egl_vendor.d/50_mesa.json ] && export __EGL_VENDOR_LIBRARY_FILENAMES=/usr/share/glvnd/egl_vendor.d/50_mesa.json
  flags+=(--gpu-backend opengl)
  draws || { echo "Blender cannot draw here, with or without a graphics card. Is Mesa installed? (Arch, Manjaro: mesa; Debian, Ubuntu: libegl-mesa0 libgl1-mesa-dri)"; tail -n 5 "$out/tiny.log"; exit 1; }
  cores=$(nproc); free=$(awk '/MemAvailable/ {print int($2 / 1048576)}' /proc/meminfo); workers=$((cores / 4)); [ $workers -le $((free / 6)) ] || workers=$((free / 6)); [ $workers -le 4 ] || workers=4; [ $workers -ge 1 ] || workers=1
  export LP_NUM_THREADS=$(((cores + workers - 1) / workers))
fi
long=$(ffprobe -v error -show_entries format=duration -of csv=p=0 "$wav")
read -r from len < <(python3 -c "
import sys; sys.path.insert(0, 'tools/band'); import compose
s = compose.compose('$style', $seed)[0]; a = s.seconds($first * 8); print(a, $long - a if '$bars' == 'all' else s.seconds(int('$bars'.replace('all', '0')) * 8))")
code=$(cat tools/band/mv/*.py tools/band/{engine,compose,jsong}.py | sha256sum | cut -c1-10); pics="$out/frames/${style}_${seed}_${place}_${first}_${bars}_$([ $soft = 1 ] && echo soft || echo "$w")_$code"; mkdir -p "$pics"
pids=(); trap 'kill "${pids[@]}" 2>/dev/null || true' EXIT
all() {  # every worker does this; the last words of each go to a log
  pids=(); rm -f "$out"/film?.log; for ((i = 0; i < workers; i++)); do "$B" "${flags[@]}" -P tools/band/mv/film.py -- "$pics" "$1" "$style" "$seed" "$place" "${@:2}" $([ "$1" = probe ] && echo $i || echo $i $workers) > "$out/film$i.log" 2>&1 & pids+=($!); done
  for p in "${pids[@]}"; do wait "$p" || { echo "Blender stopped:"; grep -hE 'Error|line [0-9]' "$out"/film?.log || tail -n 6 "$out"/film?.log; exit 1; }; done
}
if [ $soft = 1 ]; then
  if [ ! -s "$pics/choice" ]; then
    echo "No graphics card: the processor draws, $workers at a time. Measuring how fast it is."; all probe
    grep -h ^PROBE "$out"/film?.log | python3 tools/band/mv/choose.py "$(python3 -c "print($len + $lead)")" "$workers" "$hours" > "$pics/choice.new"; mv "$pics/choice.new" "$pics/choice"
  fi
  read -r BAND_SAMPLES BAND_EVERY about < "$pics/choice"; w=2560; export BAND_BIG=3840; echo "$BAND_SAMPLES smoothing passes, $((24 / BAND_EVERY)) pictures a second: about $about hours in all."
fi
if [ $soft = 1 ]; then (while sleep 900; do echo "$(date +%H:%M)  $(find "$pics" -name '[0-9]*.png' | wc -l) of $(python3 -c "print(round(($len + $lead) * 24 / $BAND_EVERY))") pictures"; done) & clock=$!; trap 'kill $clock "${pids[@]}" 2>/dev/null || true' EXIT; fi
all film "$first" "$len" "$w"
[ $soft = 0 ] || kill $clock; trap - EXIT
look=""; [ "$bars" = all ] && look="fade=t=out:st=$(python3 -c "print(max(0, $len + $lead - 2))"):d=2,"
ffmpeg -v error -y -framerate $((24 / BAND_EVERY)) -pattern_type glob -i "$pics/[0-9]*.png" -ss "$from" -i "$wav" -map 0:v -map 1:a -shortest -r 24 -af "adelay=$(python3 -c "print(round($lead * 1000))"):all=1" -vf "${look}scale=out_color_matrix=bt709:out_range=tv,format=yuv420p" -colorspace bt709 -color_primaries bt709 -color_trc bt709 -c:v libx264 -preset slow -crf 17 -c:a aac -b:a 320k -movflags +faststart "$to.part.mp4"
mv "$to.part.mp4" "$to"; rm -r "$pics"; grep -h FILMED "$out"/film?.log; echo "$to"
