# Mother Tongue of Hell

**A vocabulary-building app for Japanese, Korean, Mandarin and Cantonese that plays like an action game.**

Learn over 1000 everyday words per language by reading, hearing and spelling them. Each demon you meet carries a word. Drag
the tiles to spell it, and the demon falls. The app keeps track of what you know and brings each word back when it is due.

| The opening | The game |
|---|---|
| ![A phone: a student spells the words that demons wear, stops a giant's fire, and four friends leap in to help](docs/opening.gif) | ![A phone: the player walks towards two demons, drags tiles to spell their words while hands form seals, then opens the journal](docs/gameplay.gif) |

| Language | Words | Phrases |
|---|---|---|
| Japanese 日本語 | 1153 | 153 |
| Korean 한국어 | 1157 | 150 |
| Mandarin 正體中文 | 1157 | 152 |
| Cantonese 廣東話 | 1156 | 150 |

Every word comes with its reading and its English meaning. For Android and PC.

## How you learn
* **Spell, don't just tap.** You build each word character by character, so you have to know how it is written.
  One-character words such as 她 or 물 are finished with a blank ☆ tile.
* **From reading to recall.** A new word is shown in full and spoken. Later it is half hidden, then you see only the English.
  Some words you know are only spoken, to train your ear.
* **Spaced repetition.** Words return after 1, 3, 7, 16, 35 and 90 days. Remember one on three later days and you know it by heart.
* **Practice that fits you.** Words you miss, answer slowly or need hints for come up more often, and new words wait while you catch up.
* **Small steps.** A chapter brings at most six new words and ends with a recap.
* **Words in use.** Phrases such as あかい りんご (*red apple*) unlock once you know both words.

## Your vocabulary journal
* Browse the words you have met by topic, by first sound or weakest first, and tap one to hear it.
* Revise any group with quick listening, recall and matching questions.
* **Quiet practice, with music:** no fights and no clock. New words a few at a time, questions and spelling for as long as you like, while you, your friends and the demons dance to 100 pieces of music.
* Do a daily revision of the words that are due, without playing a chapter.
* See how many words you have learnt, and how many you know by heart.

## Why a game?
Vocabulary needs a lot of repetition, and a game gives you a reason to come back for it.
* **Learn it well, or move on:** every chapter has 8 words of its own, and each seals after two good answers. At the goal you see which are still open. Stay and practise, or go on: it is your choice. What you leave behind opens the next chapter, and sealing all 8 earns gold and a present.
* **Your way, or one-handed:** explore freely, or choose the guided path. You are led to each goal, the board comes up when there is a word to spell, and one thumb is enough. Switch any time in the pause menu.
* **Do you still know it?** A word from another day sometimes returns *from memory*: only its meaning, no help. The journal shows how many you still remember after days, a week and a month.
* **Practice comes to you:** every third fight, chests, friends and the end of each chapter ask a few quick questions about your weakest words. You can skip them or switch them off.
* **Train your ear:** some demons only say their word and show its meaning, while its tiles light up on the board, fewer as you learn it. Questions ask you to hear a word and pick its meaning or its writing, or to pick the right recording among words that sound alike, always with a hint: the meaning or the syllables. The journal has a round of listening only.
* **Find your way:** inside buildings each wing has its own colour and pattern, named on the wall in the language you learn, and the map shows the same colours.
* **Mend the world:** wrecked cars and fallen trees have lost their names. Spell the name and they stand up again, with no demon rushing you.
* **Save the townspeople:** 20 of them were turned to stone. Say who they were, and they thank you and run home. The doctor heals you, the teacher restores your magic, the driver blocks a hit. Each new face makes you a little stronger for good, and every five bring a present.
* **Studying makes you stronger:** revision restores health and magic, and knowing more words gives you more magic.
* **Go at your own pace:** read a demon's word while you back away, and raise the board when you are ready. Tiles are tinted to match
  their word until you switch that off.
* **Think before you move:** a tile swaps with every neighbour you drag it past, and each swap costs magic and forms a hand seal. Take as many strokes as you like, but a word spelled in one stroke gives its magic back and scores more.
* **Plenty to explore:** 23 chapters and an endless mode, with free exploration, races, deliveries and other survivors who teach you tricks.

The game has cartoon horror and a few jump scares.

## Controls
| | PC | Phone |
|---|---|---|
| Walk / look | WASD, mouse | left thumb / right thumb |
| Spell | drag a tile; it swaps with each neighbour it passes, never diagonally | same |
| Raise or lower the board | Space | the swords button |
| Lift | E up, Q down | arrows on screen |
| Map | M; wheel or + − to zoom, drag to move | tap the small map; pinch, or + − |
| Journal: revise, words, story | J | the book button |
| Binoculars (when worn) | B or right mouse | Look button |
| Pause, journal, gear, weak words | Esc | II |

The compass at the bottom points to your goal: a sign for what it is, the distance, floors up or down, and a pair of red horns for each demon
hunting you.

The game does not explain its rules. The journal in the pause menu holds a riddle for anyone who is stuck.

## Running it
Install [Godot 4.8](https://godotengine.org), then:
```
godot --headless --path . --import     # once
godot --path .
```
For Android, run `tools/build_apk.sh`. See [docs/DEVELOPMENT.md](docs/DEVELOPMENT.md) for the rules in detail, how to change words,
chapters and demons, and the tests.

## Your own models
Replace the characters and demons with your own from Blender or any program that makes `.glb` files. The originals are there to start from: see [mods/README.md](mods/README.md).

## Credits
Buildings and props: KayKit and Kenney. People and the undead: MakeHuman / MPFB bodies and clothes, moved by Quaternius' Universal
Animation Library. Surfaces: ambientCG. All CC0; licences in `assets/licenses/`. Demons, gothic pieces, sounds and music are made by the scripts in `tools/`.
Made with Godot Engine (MIT licence, https://godotengine.org/license). Font: Noto Sans CJK (SIL OFL).
Voices are machine-generated: Supertonic 3 (Japanese, Korean; OpenRAIL-M), Kokoro 82M (Mandarin; Apache 2.0) and
hk-cantonese-cc0-qwen3-tts (Cantonese; Apache 2.0). Readings: pypinyin, ToJyutping.
