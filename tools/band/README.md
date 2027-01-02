# The band
Songs for the band of the students, or of the demons. No part of the game: it needs neither Godot nor the game to run; the films borrow the demons from assets/demons/

    tools/band/setup.sh                 # once on each machine: samples, soundfont, sfizz (2.5 GB, in .voice_build/band/)
    python3 tools/band/daily.py         # the song of the day, its video, tabs and the text for YouTube
    python3 tools/band/daily.py --clean # takes away what earlier films left behind; songs and finished films stay
    python3 tools/band/compose.py --style lofi --seed 7
    python3 tools/band/check.py 300     # all different, all playable
    python3 tools/band/empty_chair.py   # the pilot song: its notes are written out, not generated
    tools/band/mv/solo.sh               # a film of its solo, 2560x1440 (Blender 5.2; the students, whole as Mazat made them, are in mv/students/)

Without a graphics card one Blender needs 3.5 to 5 GB of free memory; the script takes what fits, and with the least memory the film is 1920x1080 instead of 2560x1440. A computer with 4 GB needs swap space as well (8 GB on the disk; on btrfs use `sudo btrfs filesystem mkswapfile --size 8g /swapfile` instead of the first three):

    sudo fallocate -l 8G /swapfile
    sudo chmod 600 /swapfile
    sudo mkswap /swapfile
    sudo swapon /swapfile               # until the next restart; for always, add to /etc/fstab: /swapfile none swap defaults 0 0

| File | What it does |
|---|---|
| `engine.py` | score to MIDI, sound, mix and tabs; the amplifiers; the 16 Hz pulse |
| `compose.py` | a style and a number make a song, always the same one. Changing the rules changes the songs of every number |
| `tune_guitars.py` | tunes each guitar sample; `setup.sh` runs it |
| `jsong.py` | how the rock styles and `jpop` are written: the chords, tunes, form and band of Japanese songs |
| `daily.py` | styles in turn, unused numbers only; the text for YouTube |
| `mv/film.sh` | with a graphics card under an hour. Without one the processor draws (Blender 5.2 or later and Mesa), with all shadows: it measures itself first and takes the smoothest pictures it can finish in `BAND_HOURS` (9). Stopped? The same command goes on |
| `mv/songs.py` | which song a film is for; `pilot` is The Empty Chair |
| `mv/clothes.py` | the school badges, Odile's 長衫 and the jacket over the skirt, cut by the game's `tools/uniforms.py` |
| `mv/film.py` | the music video: place, dancers, light and camera from the song's number; `film.sh` runs it and adds the sound |
| `mv/band.py` | the five play the song's notes: Yuna (lead guitar), Akane (rhythm guitar; air guitar in songs without one), Tomas (bass), Odile (keyboard), Bram (drums); `demons.py` dance; `stage.py` places, light, camera |
| `mv/solo.py` | Yuna plays what the tab says; `fit`, `thumbs` and `pick` search for how the hands sit |

Samples: Karoryfer's Black And Green Guitars and Big Rusty Drums (CC0), MuseScore_General (MIT). Player: sfizz (BSD 2-Clause).

## The pilot again
"The Empty Chair" is not generated: its notes are written in `empty_chair.py`. From a fresh copy of the project:

    tools/band/setup.sh                    # sounds and sfizz, in fixed versions; also corrects sfizz
    python3 tools/band/empty_chair.py      # MIDI, tabs, wav, mp3 in .voice_build/band/empty_chair/
    tools/band/mv/film.sh .voice_build/band/empty_chair/empty_chair.wav pilot 2 classroom 0 all 2560 "$PWD/.voice_build/band/empty_chair/empty_chair.mp4"

MIDI and tabs come out the same to the byte, the sound the same to the ear. The film has the same stage, dancers and camera; Blender and the graphics card decide the last details.
