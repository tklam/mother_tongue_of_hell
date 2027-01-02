#!/usr/bin/env bash
# Prepares a machine to make songs: tools/band/setup.sh    Safe to run again; it skips what is there. About 2.5 GB, all in .voice_build/band/.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"; band="$(cd "$here/../.." && pwd)/.voice_build/band"
missing=(); for t in python3 ffmpeg fluidsynth cmake ninja g++ git curl sha256sum; do command -v "$t" >/dev/null || missing+=("$t"); done
python3 -c "import numpy" 2>/dev/null || missing+=("numpy for python3")
if ((${#missing[@]})); then
  printf 'Missing: %s\n' "${missing[*]}"
  echo "Arch, Manjaro:   sudo pacman -S --needed python python-numpy ffmpeg fluidsynth cmake ninja gcc git curl"
  echo "Debian, Ubuntu:  sudo apt install python3 python3-numpy ffmpeg fluidsynth cmake ninja-build g++ git curl"
  exit 1
fi
mkdir -p "$band/soundfont" "$band/sfz" "$band/sfizz/dl"

fetch() {  # url, file, sha256: goes on where it stopped
  if ! echo "$3  $2" | sha256sum -c --status 2>/dev/null; then
    echo "Downloading $(basename "$2")"; curl -fL --retry 5 -C - -o "$2" "$1" || { rm -f "$2"; curl -fL --retry 5 -o "$2" "$1"; }
    echo "$3  $2" | sha256sum -c --quiet
  fi
}
samples() {  # repository, commit. The guitars ask Git to treat sound as text, which ruins it: -text forbids that
  local d="$band/sfz/$1"
  if [ "$(git -C "$d" rev-parse -q --verify HEAD 2>/dev/null || true)" != "$2" ] || [ ! -f "$d/.complete" ]; then
    echo "Downloading $1"; mkdir -p "$d"; git -C "$d" init -q; echo '* -text' > "$d/.git/info/attributes"
    git -C "$d" fetch -q --depth 1 "https://github.com/sfzinstruments/$1.git" "$2"; git -C "$d" checkout -q -f "$2"; touch "$d/.complete"
  fi
}
fetch https://ftp.osuosl.org/pub/musescore/soundfont/MuseScore_General/MuseScore_General.sf3 "$band/soundfont/MuseScore_General.sf3" 5b85b6c2c61d10b2b91cddd41efcce7b25cd31c8271d511c73afafbef20b6fa3
fetch https://github.com/sfztools/sfizz/releases/download/1.2.3/sfizz-1.2.3.tar.gz "$band/sfizz/dl/s.tgz" a9339eac7620d7f0f6b44bdfe860680fab73e66efad4b5f15b21198dd9436822
samples karoryfer.black-and-green-guitars b3b3249d37dc977a1a297bd2dc053e6d9b6b805c
samples karoryfer.big-rusty-drums f07ce00df34a46b6b08375be56fe116cf15782bc

# sfizz 1.2.3 can play on before a recording is loaded, which cuts notes short, each time different ones. One more line makes it wait.
if [ ! -x "$band/sfizz/build/library/bin/sfizz_render" ] || [ ! -f "$band/sfizz/build/.waits" ]; then
  echo "Building sfizz"; tar xzf "$band/sfizz/dl/s.tgz" -C "$band/sfizz/dl"
  pool="$band/sfizz/dl/sfizz-1.2.3/src/sfizz/FilePool.cpp"
  sed -i '/^void sfz::FilePool::waitForBackgroundLoading() noexcept$/{n;s/^{$/{\n    while (!filesToLoad->was_empty()) std::this_thread::sleep_for(std::chrono::microseconds(20));/}' "$pool"
  [ "$(grep -c 'while (!filesToLoad->was_empty())' "$pool")" = 1 ] || { echo "sfizz could not be corrected"; exit 1; }
  cmake -S "$band/sfizz/dl/sfizz-1.2.3" -B "$band/sfizz/build" -G Ninja -DCMAKE_BUILD_TYPE=Release -DSFIZZ_RENDER=ON -DSFIZZ_JACK=OFF -DSFIZZ_SHARED=OFF -DSFIZZ_TESTS=OFF \
    -DCMAKE_POLICY_VERSION_MINIMUM=3.5 > "$band/sfizz/build.log" 2>&1 && cmake --build "$band/sfizz/build" -j "${JOBS:-4}" >> "$band/sfizz/build.log" 2>&1 || { tail -20 "$band/sfizz/build.log"; exit 1; }
  touch "$band/sfizz/build/.waits"
fi
[ -f "$band/sfz/karoryfer.black-and-green-guitars/Programs/band_green_stac_b.sfz" ] || { echo "Tuning the guitars"; python3 "$here/tune_guitars.py"; }
command -v blender >/dev/null || echo "For the videos, install Blender 5.2 or later: https://www.blender.org/download/ (with a graphics card a video takes under an hour; without one the processor draws it, in up to about 9 hours)"
echo "Ready. A song: python3 tools/band/daily.py"
