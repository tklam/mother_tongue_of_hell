# Development notes

Godot 4.8, GDScript, no plugins. The interface is built in code; `main.tscn` only starts `scripts/main.gd`.

## Rules in detail
* A new word is shown in full, then half hidden, then as English only (`scripts/learner.gd`).
* Demons say their word aloud, except when you are meant to recall it. Tap a card to hear it again.
* Misses, hints, slow answers and wrong deliveries mark a word as weak. Weak words come up more, lie on word stones, and
  bring more look-alike tiles; new words wait while there are six or more. "Train weak words" uses nothing else.
* Every swap costs 1 MP, so it pays to plan. Spelling a word in close to the fewest swaps gives MP back. A word spelled in one stroke also refunds that stroke's MP (up to 20) and scores 1.5 times. Below 10 MP, one comes back every 8 s. At 0 MP a word only
  cracks a demon, and a second one is needed. A demon shows its word from about 19 m away while you can still walk;
  the swords button raises the board, and lowering it keeps the tiles. Get 34 m away and it gives up, unless it guards something.
* The journal's revision rounds (listen, recall, match; `scripts/revision.gd`) restore HP and MP, less for words just revised.
* At most six new words arrive per chapter (`PER_CHAPTER` in `scripts/learner.gd`).
* Strong demons take several words: blocks on the card count them down, the next two are shown, and each word knocks them back.
* Quiet practice (`scripts/quiet_room.gd`, on each language's menu) asks questions until the player stops, with a summary every 20
  (`scripts/quiet.gd`, on top of `revision.gd`): at most 5 new words in 20, a missed word returns after 3 questions, and some words are spelled
  on a small board. It gives no HP or MP and seals no chapter words, but counts for the memory page. Above, `party.gd` and `dancer.gd` move the
  player, two friends and four demons to the beats listed in `data/dances.json`. Pieces are shuffled and each plays at least 80 seconds.
* The journal sorts words by topic (`data/topics.txt`), by first sound or weakest first, eight to a page; each group can be revised on its own.
* Reviews are spaced over real days (`scripts/learner.gd`): 1, 3, 7, 16, 35, 90. A word due today is "fading" and comes up first; after a slip
  it returns tomorrow. Known by heart = remembered on three later days. Daily revision is on each language's menu.
* A word never met before slows the world for 3 s while it is spoken. Some known words are only spoken, not written.
* Each chapter ends with a recap of its new and tricky words.
* One-character words are spelled with a blank tile after them (`BLANK`, `tiles()` in `scripts/learner.gd`). The blank is only on the board and
  the card, never in the saved word.
* `data/renamed.json` carries progress over when a word is written differently from before: old spelling to new.
* Word choice: Taiwan words for Mandarin, Hong Kong words for Cantonese. No simplified characters and no words coined in mainland China
  (品質 / 質素, not 質量).
* Phrases (`data/phrases.txt`, built by `tools/make_phrases.py`) unlock in the journal once both of their words have been met.
* Every swap makes the player's hands form another seal (`scripts/hands.gd`); a spelled word is thrown.
* Fire and glows are small additive sprites (`shaders/`), not full-screen effects. Frames are capped at 60 a second, 30 in menus. The pause
  menu has a battery saver, and a phone that can't keep up draws the world a little coarser by itself.
* At most four wandering demons join one fight (two on easy, five on hard).
* Guards of an anchor or gate must all be beaten: lowering the board and beating something else does not count (`guards()` in `scripts/main.gd`).
* Tile hints (pause menu, on by default): the tiles of each word are tinted in the colour of its card. Letters the card hides are never lit.
* Heroes teach a small rule each (`data/heroes.json`).

## Changing things
| What | Where | Then run |
|---|---|---|
| Words | `data/vocabulary.txt`, `data/vocabulary_yue.txt` (same order!) | `tools/make_words.py`, `tools/make_fonts.py`, the voices tools |
| Chapters: place, goal, demons, items needed, clocks, texts | `data/story.json` | `tools/make_fonts.py` if you use new characters |
| Places | `scripts/themes.gd` | |
| Demons | `scripts/demon.gd` (KINDS; `size` makes a giant), `tools/make_demons.py` | |
| Necromancer | `scripts/rites.gd` | who comes back, how long it takes |
| The undead | `tools/make_people.py` (CAST) | needs a folder with `blender/` (a Blender profile holding the MPFB extension), `data/` (unpacked MakeHuman asset packs, CC0 ones only) and `ual/` (Universal Animation Library) |
| The five students, the townspeople | `tools/students/*.json`, `tools/townspeople/*.json` (face, hair, clothes), `tools/make_mazat_people.py` | in a checkout of [Mazat](https://github.com/maravillalabs/mazat) (Node 22, `npm ci`): `node tools/create.mjs <name>.json <name>` for each; then `make_mazat_people.py` turns the `.vrm` files into the game's models. Motions, badges and journals come from the older models: `git show c2e7992:assets/heroes/<name>.glb` (`assets/town/` for the townspeople). Odile's 長衫 is not Mazat's: `tools/uniforms.py` sews it. `KEEP=1` also writes `mods/blend/`. `make_people.py` still knows the old students and townspeople: name whom you want, or it overwrites the new ones |
| How people take the light: half drawn, half real | DRAWN in `scripts/complexion.gd` (0 real, 1 drawn), `shaders/person.gdshader` | |
| Uniforms, `.blend` originals | `tools/uniforms.py`, `tools/keep_blend.py` | run by `make_people.py`, `make_mazat_people.py` and `make_demons.py`; the badges come from `tools/badges/draw.py` and the clouds from `tools/make_clouds.py`, the journal cover from `tools/badges/cover.py`; the originals go to `mods/blend/` (needs `zstd`) |
| The player's hands | `scripts/hands.gd` (SEALS), `tools/make_hands.py`, `tests/seal_shots.gd` | |
| Surfaces, puddles | `scripts/surface.gd`, `shaders/surface.gdshader`, `tools/make_surfaces.py` | |
| Gear | `scripts/gear.gd` and where `wears("…")` is asked in `scripts/main.gd` | |
| Jump scares: how many, how often | MOST, FIRST, GAP in `scripts/scare.gd` | `tests/scare_check.gd` |
| Difficulty levels | LEVELS in `scripts/main.gd` | `tests/level_check.gd` |
| The model viewer | `scripts/model_room.gd` | `tests/model_room_check.gd` |
| Tile friction | STICK, PULL, REACH in `scripts/board_view.gd` | `tests/drag_check.gd` |
| Phrases | `data/phrases.txt` | `tools/make_phrases.py`, `tools/make_fonts.py` |
| Journal topics | `data/topics.txt` | `tools/make_words.py` |
| The portraits in the README | `tools/render_students.gd` (students, demons), `tools/render_roster.py` (the undead) | |
| The films in the README | `tools/record_gif.gd`, `tools/record_opening.gd` | `tools/make_gif.sh <folder> [opening]` |
| 100 pieces for quiet practice | recordings listed in `tools/study_music.tsv` | `tools/make_study_music.py <folder>`; PULSE and DEPTH: how fast and how deep the loudness pulses, for concentration |
| Films between chapters | `scripts/film.gd` (SCENES: which before which chapter) | `tests/film_check.gd` |
| The gallery of films | `films_page` in `scripts/main.gd`; pictures in `assets/films/` | `tools/film_stills.gd` makes the pictures |
| The opening: Legion eats every word | `scripts/feast.gd` (words, the networks and the names of their layers), `shaders/net.gdshader`, `tools/make_world_fonts.py` for a word in a new script | `tests/intro_check.gd` |
| Expressions, eyes, blinking | `scripts/face.gd`, `scripts/gaze.gd`, `scripts/blink.gd`; SHAPES in `tools/make_mazat_people.py` | `tests/people_check.gd` |
| Hair and skirts that swing | `scripts/sway.gd`; Mazat's springs are in `data/springs.json`, written by `tools/make_mazat_people.py`, which hangs the skirts on them too | `tests/people_check.gd` |
| A hand round a book, arms clear of the clothes | `tools/grip.py`; `fore` and `out` in `tools/make_mazat_people.py` (ARMS=1 measures) | |
| Walking, jumping for joy | `tools/walks.json` (recorded walks), LOOSE in `tools/gait.py` (how much the trunk moves), `scripts/joy.gd` | `tools/make_walks.py`, `tools/make_mazat_people.py` |
| The demons' skin: hair, scales, leather … | HIDES, COVERED in `scripts/surface.gd`, `shaders/hide.gdshader`, `tools/make_hides.py` | |
| Fire, blasts, portals | MANNERS in `scripts/effects.gd`, `tools/make_effects.py` | |
| Sounds, music, gothic models | `tools/make_sounds.py`, `make_music.py`, `make_gothic.py` | |

Chapter goals: `hunt`, `words`, `survive`, `reach`, `rift`, `deliver`, `race`.

Phones draw with OpenGL (`renderer/rendering_method.mobile` in `project.godot`): with Vulkan, some Adreno drivers show other models flashing past
the camera (godotengine/godot#125576, #115217, #123370). Colours in OpenGL shaders are sRGB; use `shaders/colours.gdshaderinc`.

## Tests
```
godot --headless --path . -s tests/test_core.gd                                  # board and learning logic
godot --headless --path . --fixed-fps 60 -s tests/drag_check.gd                  # tile friction
godot --headless --path . --fixed-fps 60 -s tests/mp_check.gd                    # MP, revision, map controls
godot --headless --path . --fixed-fps 60 -s tests/standoff_check.gd              # walking while demons show their words
godot --headless --path . --fixed-fps 60 -s tests/level_check.gd                 # easy, normal, hard
godot --headless --path . --fixed-fps 60 -s tests/model_room_check.gd            # everyone on the turntable
godot --headless --path . --fixed-fps 60 -s tests/gate_check.gd                  # giants in plain view at the gates; guards can't be skipped
godot --headless --path . --fixed-fps 60 -s tests/giant_check.gd                 # how tall the giants are, and that their blows land
godot --headless --path . --fixed-fps 60 -s tests/intro_check.gd                 # the opening, word by word
godot --headless --path . --fixed-fps 60 -s tests/film_check.gd -- 1 4           # the films before chapters 1 to 4
godot --headless --path . --fixed-fps 60 -s tests/people_check.gd                # expressions, eyes, hair and skirts
godot --headless --path . --fixed-fps 60 -s tests/learn_check.gd                 # reviews over days, first meetings, recap
godot --headless --path . --fixed-fps 60 -s tests/blank_check.gd                 # one-character words
godot --headless --path . --fixed-fps 60 -s tests/compass_check.gd               # what the compass points to, chapter by chapter
godot --headless --path . --fixed-fps 60 -s tests/blink_check.gd                 # eyes close now and then, not while paused
godot --headless --path . --fixed-fps 60 -s tests/mend_check.gd                  # broken things, stone townspeople and their thanks
godot --headless --path . --fixed-fps 60 -s tests/footfall_check.gd              # who is heard walking
godot --headless --path . --fixed-fps 60 -s tests/listen_check.gd                # questions by ear
godot --headless --path . --fixed-fps 60 -s tests/seal_check.gd                  # the words of a chapter, staying or going on, medals
godot --headless --path . --fixed-fps 60 -s tests/trapped_check.gd -- 6         # nobody stuck in walls or objects in chapter 6; several chapters can run side by side
godot --headless --path . --fixed-fps 60 -s tests/memory_check.gd                # words asked from memory on a later day
godot --headless --path . --fixed-fps 60 -s tests/guide_check.gd                 # the guided path and its controls
godot --headless --path . --fixed-fps 60 -s tests/obstacle_check.gd -- 1 6 11    # it goes around cars and other things in its way
godot --headless --path . --fixed-fps 60 -s tests/films_check.gd                 # the film gallery, and the hint about words still to learn
godot --headless --path . --fixed-fps 60 -s tests/music_check.gd                 # the right piece of music in every place and fight
GUIDED=1 godot --headless --path . --fixed-fps 60 -s tests/campaign.gd -- ja 1 1  # a chapter on the guided path
godot --headless --path . --fixed-fps 60 -s tests/quiet_check.gd -- ja           # quiet practice; ja, ko, zht or yue
godot --headless --path . --fixed-fps 60 -s tests/practice_check.gd              # echoes, chests, friends, chapter ends
godot --headless --path . --fixed-fps 60 -s tests/heroes_check.gd                # survivors: never two of one, lessons, lift signs
godot --headless --path . --fixed-fps 60 -s tests/errand_check.gd                # deliveries: nobody shares a name
godot --headless --path . --fixed-fps 60 -s tests/hands_check.gd                 # hand seals
godot --path . --resolution 540x1200 -s tests/gfx_check.gd -- <folder> <tag>    # lights: pictures and cost
godot --headless --path . --fixed-fps 60 -s tests/book_check.gd                  # the journal opening like a book
godot --headless --path . --fixed-fps 60 -s tests/words_check.gd                 # journal groups and pages
godot --headless --path . --fixed-fps 60 -s tests/hint_check.gd                  # coloured tile hints
godot --headless --path . --fixed-fps 60 -s tests/fit_check.gd                   # no text leaves the screen
godot --headless --path . --fixed-fps 60 -s tests/ai_check.gd                    # demons, stairs, lifts
godot --headless --path . --fixed-fps 60 -s tests/campaign.gd -- ja 1 4          # a bot finishes chapters 1 to 4
godot --headless --path . --fixed-fps 60 -s tests/pause_check.gd                 # nothing moves while paused
godot --path . --resolution 1280x720 -s tests/play_smoke.gd -- ko                # real keys, touches and drags
godot --path . -s tests/gallery.gd -- <folder>   and   tests/ui_shots.gd         # screenshots
```

## Android
`tools/build_apk.sh` writes `build/mother_tongue_of_hell.apk`. Keep `.android_build/` safe: it holds the signing key.
