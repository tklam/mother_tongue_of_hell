# Your own models

Replace anyone in the game with a model of your own.

## With Blender
1. Open one of the originals in `mods/blend/`, or your own file. They were saved with Blender 5.2; use that or later.
2. Change it. Name the file after whoever it replaces (`Player.blend`).
3. *Scripting* tab, *Open* `mods/to_game.py`, *Run*. Then start the game again.

From a terminal: `blender -b my_file.blend -P mods/to_game.py -- Player`

## With any other program
Export a `.glb`. In the game: *Your own models*, choose whom to replace, *Choose a .glb file*.
On a phone, copy the `.glb` to the phone first. *Use the original* undoes it.

## Names
| File | Who | Motions |
|---|---|---|
| `Player` | Akane (you), in the opening | idle |
| `Mage`, `Rogue`, `Barbarian`, `Knight` | Odile, Yuna, Bram, Tomas | idle, cheer, talk, walk |
| `bones`, `dead_rogue`, `dead_knight`, `witch` | the undead; `witch` is also the necromancer | idle, walk, run, attack, hit, death |
| `imp`, `hound`, `wraith`, `gazer`, `brute`, `titan`, `boss` | demons; `titan` is the ten-metre machine, `boss` is Legion | none needed |

## Good to know
* The model stands on the ground at the middle of the scene and faces -Y in Blender (+Z in the `.glb`).
* Motions are found by likely names, such as `Armature|Walk_Loop`. A missing one becomes *idle*.
* The demons without a skeleton are moved by the game, piece by piece. Keep the names of the pieces
  (`Head`, `Jaw`, `Body`, `ArmL`, `ArmR`, `LegL`, `LegR`, `Tail0`...) and their origins at the joints. Other pieces stay still.
* For your own `Player` to form hand seals, keep the bones of the original.
* A model less than half or more than 1.6 times the size of the original is brought to the original's height.
* Up to 64 MB. For phones, stay below some 20 000 triangles and pictures of 1024 pixels.
* Only you see your models. The hands during the game are not replaced.

The five students and the townspeople were made with Mazat, which lets you use its characters in any project, also commercial ones (`assets/licenses/Mazat.txt`).
The other originals are CC0, as are the parts they are made of (`assets/licenses/people_and_surfaces.txt`): use them for anything.
