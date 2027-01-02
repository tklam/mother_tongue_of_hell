# The band
Songs for the band of the students, or of the demons. No part of the game: it needs neither Godot nor the game to run; the films borrow the demons from assets/demons/

    tools/band/setup.sh                 # once on each machine: samples, soundfont, sfizz (2.5 GB, in .voice_build/band/)
    python3 tools/band/daily.py         # the song of the day, its video, tabs and the text for YouTube
    python3 tools/band/compose.py --style lofi --seed 7
    python3 tools/band/check.py 300     # all different, all playable
    python3 tools/band/empty_chair.py   # the pilot song: its notes are written out, not generated
    tools/band/mv/solo.sh               # a film of its solo, 2560x1440 (Blender 5.2; the students, whole as Mazat made them, are in mv/students/)

| File | What it does |
|---|---|
| `engine.py` | score to MIDI, sound, mix and tabs; the amplifiers; the 16 Hz pulse |
| `compose.py` | a style and a number make a song, always the same one. Changing the rules changes the songs of every number |
| `tune_guitars.py` | tunes each guitar sample; `setup.sh` runs it |
| `jsong.py` | how the rock styles and `jpop` are written: the chords, tunes, form and band of Japanese songs |
| `daily.py` | styles in turn, unused numbers only; the text for YouTube |
| `mv/film.sh` | with a graphics card under an hour. Without one the processor draws (Blender 5.2 or later and Mesa), with the same size and shadows: it measures itself first and takes the smoothest pictures it can finish in `BAND_HOURS` (9). Stopped? The same command goes on |
| `mv/film.py` | the music video: place, dancers, light and camera from the song's number; `film.sh` runs it and adds the sound |
| `mv/band.py` | the five students play the song's notes; `demons.py` dance; `stage.py` places, light, camera |
| `mv/solo.py` | Yuna plays what the tab says; `fit`, `thumbs` and `pick` search for how the hands sit |

Samples: Karoryfer's Black And Green Guitars and Big Rusty Drums (CC0), MuseScore_General (MIT). Player: sfizz (BSD 2-Clause).
