#!/bin/sh
# Records a scene in the shape of a phone, for the README: docs/gameplay.gif, or docs/opening.gif.
# Needs ffmpeg, ImageMagick and a screen. Usage: tools/make_gif.sh <folder for the pictures> [opening]
set -e
cd "$(dirname "$0")/.."
NAME=gameplay SCENE=tools/record_gif.gd RATE=10 WIDE=300 COLOURS=80
if [ "$2" = opening ]; then NAME=opening SCENE=tools/record_opening.gd RATE=8 WIDE=260 COLOURS=48; fi
OUT="$(mktemp -d "${1:?give a folder for the pictures}/film_XXXX")"
godot --path . --resolution 540x1170 --fixed-fps 30 -s "$SCENE" -- "$OUT"

# The phone: a rounded body with a hole for the screen, a camera and two side buttons.
magick -size 580x1210 xc:none -fill '#3a3a42' -draw 'roundrectangle 574,300 579,390 2,2' -draw 'roundrectangle 574,430 579,580 2,2' \
  -draw 'roundrectangle 3,0 576,1209 66,66' -fill '#0b0b0e' -draw 'roundrectangle 7,4 572,1205 62,62' \
  \( -size 580x1210 xc:none -fill white -draw 'roundrectangle 20,20 559,1189 48,48' \) -compose DstOut -composite \
  -compose Over -fill '#050507' -draw 'circle 290,48 290,61' "$OUT/phone.png"
magick -size 580x1210 xc:black -fill white -draw 'roundrectangle 3,0 576,1209 66,66' \
  -draw 'roundrectangle 574,300 579,390 2,2' -draw 'roundrectangle 574,430 579,580 2,2' "$OUT/shape.png"

# A palette of its own keeps the colours; few frames keep it small.
ffmpeg -v error -y -framerate 30 -i "$OUT/%04d.jpg" -loop 1 -i "$OUT/phone.png" -loop 1 -i "$OUT/shape.png" -filter_complex \
  "[0]pad=580:1210:20:20[f];[f][1]overlay=shortest=1,format=rgba[p];[2]format=gray[m];[p][m]alphamerge=shortest=1,fps=$RATE,scale=$WIDE:-1:flags=lanczos,split[a][b];[a]palettegen=max_colors=$COLOURS:stats_mode=diff[c];[b][c]paletteuse=dither=bayer:bayer_scale=5:diff_mode=rectangle" \
  "docs/$NAME.gif"
ls -la "docs/$NAME.gif"
