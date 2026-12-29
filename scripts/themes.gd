class_name Themes
extends RefCounted
## What each kind of place looks like. Models are [file under assets/, scale].
## trees: what grows there; row: chance of one beside each stretch of road; grove: how many more on open land.
## roads: "city" uses the paved KayKit tiles; otherwise ground and road are plain colours.

const CARS := ["car_hatchback", "car_police", "car_sedan", "car_stationwagon", "car_taxi"]

const ALL := {
	"downtown": {
		"trees": [["kits/suburb/tree-large", 7], ["kits/suburb/tree-small", 7], ["kits/nature/tree_oak_dark", 5]], "row": 0.6, "grove": [2, 4],
		"roads": "city", "weather": "ash", "cars": .55, "towers": .22, "empty": .16,
		"sky": [Color(.05, .015, .04), Color(.62, .16, .05)], "fog": [Color(.42, .12, .06), .014], "ambient": Color(.55, .38, .45), "sun": [Color(1, .62, .4), 1.25],
		"lots": [["city/building_A_withoutBase", 6], ["city/building_B_withoutBase", 6], ["city/building_C_withoutBase", 6], ["city/building_D_withoutBase", 6], ["city/building_E_withoutBase", 6], ["city/building_F_withoutBase", 6], ["city/building_G_withoutBase", 6], ["city/building_H_withoutBase", 6]],
		"props": [["city/bush", 6], ["city/bench", 6], ["city/dumpster", 6], ["city/box_A", 6], ["city/watertower", 6]],
		"wall": Color(.5, .36, .33), "window": Color(1, .6, .25),
	},
	"suburb": {
		"trees": [["kits/suburb/tree-large", 8], ["kits/suburb/tree-small", 8], ["kits/nature/tree_default_dark", 5.5], ["kits/nature/tree_oak_dark", 5.5]], "row": 0.9, "grove": [3, 5],
		"roads": "city", "weather": "rain", "cars": .35, "towers": .1, "empty": .2,
		"sky": [Color(.03, .04, .1), Color(.35, .22, .3)], "fog": [Color(.2, .15, .22), .016], "ambient": Color(.42, .42, .6), "sun": [Color(.75, .75, 1), .9],
		"lots": [["kits/suburb/building-type-a", 6.5], ["kits/suburb/building-type-b", 5.8], ["kits/suburb/building-type-c", 6.5], ["kits/suburb/building-type-e", 6.5], ["kits/suburb/building-type-g", 6], ["kits/suburb/building-type-k", 6.5], ["kits/suburb/building-type-o", 6.5], ["kits/suburb/building-type-s", 6.5], ["kits/suburb/building-type-t", 6]],
		"props": [["kits/suburb/tree-large", 7], ["kits/suburb/tree-small", 7], ["kits/suburb/planter", 6], ["kits/suburb/fence-2x3", 6], ["city/bench", 6]],
		"wall": Color(.45, .45, .52), "window": Color(1, .8, .45),
	},
	"industrial": {
		"roads": "city", "weather": "rain", "cars": .2, "towers": .2, "empty": .25,
		"sky": [Color(.05, .05, .03), Color(.45, .38, .12)], "fog": [Color(.3, .27, .1), .02], "ambient": Color(.5, .48, .36), "sun": [Color(1, .9, .55), 1],
		"lots": [["kits/industrial/building-a", 4.8], ["kits/industrial/building-c", 4.6], ["kits/industrial/building-e", 5.5], ["kits/industrial/building-f", 5.5], ["kits/industrial/building-l", 4.6], ["kits/industrial/building-m", 5.5], ["kits/industrial/building-n", 6], ["kits/industrial/building-q", 4.6], ["kits/industrial/chimney-large", 7], ["kits/industrial/detail-tank-large", 5.5]],
		"props": [["kits/industrial/shipping-container-a", 1.8], ["kits/industrial/shipping-container-b", 1.8], ["kits/industrial/shipping-container-c", 1.8], ["kits/industrial/water-tower", 4], ["city/box_A", 8], ["kits/industrial/chimney-medium", 5]],
		"wall": Color(.4, .4, .38), "window": Color(.9, 1, .6),
	},
	"graveyard": {
		"trees": [["kits/graveyard/pine-crooked", 3.4], ["kits/halloween/tree_dead_large", 1.4], ["kits/nature/tree_pineTallA_detailed", 5]], "row": 0.4, "grove": [1, 2],
		"roads": "", "cars": 0, "towers": 0, "empty": .75, "hills": 3.0, "weather": "motes", "ground": Color(.2, .27, .2), "road": Color(.4, .35, .3),
		"sky": [Color(.02, .03, .06), Color(.13, .25, .25)], "fog": [Color(.1, .19, .19), .026], "ambient": Color(.55, .7, .78), "sun": [Color(.65, .85, 1), 1.2],
		"lots": [["kits/halloween/crypt", 1.2], ["kits/graveyard/crypt-large", 4]],
		"props": [["kits/halloween/grave_A", 1], ["kits/halloween/grave_B", 1], ["kits/halloween/grave_A_destroyed", 1], ["kits/halloween/gravestone", 1], ["kits/halloween/gravemarker_A", 1.1], ["kits/graveyard/gravestone-cross-large", 2.3], ["kits/graveyard/gravestone-decorative", 2.3], ["kits/halloween/tree_dead_large", 1.3], ["kits/halloween/tree_dead_medium", 1.3], ["kits/halloween/shrine_candles", 1], ["kits/halloween/pumpkin_orange_jackolantern", .8], ["kits/halloween/coffin", .8], ["kits/graveyard/pine-crooked", 3]],
		"lamp": ["kits/halloween/post_lantern", 1], "wall": Color(.3, .33, .35), "window": Color(.4, 1, .7),
	},
	"forest": {
		"trees": [["kits/nature/tree_pineTallA_detailed", 7], ["kits/nature/tree_pineTallB_detailed", 7], ["kits/nature/tree_pineRoundC", 6], ["kits/nature/tree_oak_dark", 7], ["kits/nature/tree_default_dark", 7], ["kits/nature/tree_detailed_dark", 6]], "row": 0.9, "grove": [6, 9],
		"roads": "", "cars": 0, "towers": 0, "empty": 1.0, "hills": 5.5, "water": [-2.2, Color(.08, .2, .26)], "weather": "motes", "ground": Color(.2, .29, .14), "road": Color(.42, .32, .2),
		"sky": [Color(.02, .04, .05), Color(.3, .2, .1)], "fog": [Color(.16, .13, .08), .028], "ambient": Color(.6, .66, .55), "sun": [Color(1, .8, .55), 1.3],
		"lots": [], "count": [7, 11],
		"props": [["kits/nature/tree_pineTallA_detailed", 6], ["kits/nature/tree_pineTallB_detailed", 6], ["kits/nature/tree_pineRoundC", 6], ["kits/nature/tree_oak_dark", 6], ["kits/nature/tree_default_dark", 6], ["kits/halloween/tree_dead_large", 1.4], ["kits/nature/rock_largeA", 4], ["kits/nature/rock_tallB", 4], ["kits/nature/stump_old", 4], ["kits/nature/log_large", 4], ["kits/nature/mushroom_redGroup", 4], ["kits/nature/tent_detailedOpen", 4]],
		"lamp": ["kits/halloween/post_skull", 1], "wall": Color(.3, .25, .2), "window": Color(1, .6, .3),
	},
	"outpost": {
		"roads": "", "cars": 0, "towers": .25, "empty": .25, "hills": 3.5, "weather": "dust", "ground": Color(.36, .25, .22), "road": Color(.28, .27, .32),
		"sky": [Color(.02, .02, .07), Color(.2, .16, .42)], "fog": [Color(.14, .11, .26), .014], "ambient": Color(.48, .46, .66), "sun": [Color(.85, .85, 1), 1.1],
		"lots": [["kits/base/basemodule_A", 4.4], ["kits/base/basemodule_B", 4.3], ["kits/base/basemodule_C", 4.4], ["kits/base/basemodule_E", 4.2], ["kits/base/basemodule_garage", 4.2], ["kits/base/cargodepot_A", 4.4], ["kits/base/cargodepot_B", 4.4], ["kits/base/structure_tall", 4.6], ["kits/base/drill_structure", 4.6]],
		"props": [["kits/base/cargo_A_stacked", 2.2], ["kits/base/cargo_B_stacked", 2.2], ["kits/base/windturbine_tall", 3.5], ["kits/base/rocks_B", 2.4], ["kits/base/spacetruck_large", 4]],
		"lamp": ["kits/base/lights", 3], "wall": Color(.52, .54, .62), "window": Color(.4, .8, 1),
	},
	"snow": {
		"trees": [["kits/nature/tree_pineTallA_detailed", 7], ["kits/nature/tree_pineTallB_detailed", 7], ["kits/nature/tree_pineRoundC", 6]], "row": 0.5, "grove": [3, 5],
		"roads": "", "cars": 0, "towers": .06, "empty": .92, "hills": 9.0, "weather": "snow", "ground": Color(.8, .85, .95), "road": Color(.5, .5, .56),
		"sky": [Color(.08, .1, .2), Color(.45, .5, .62)], "fog": [Color(.5, .56, .68), .022], "ambient": Color(.55, .6, .75), "sun": [Color(.85, .9, 1), .9],
		"lots": [["kits/base/basemodule_A", 4.4], ["kits/halloween/crypt", 1.2]], "count": [4, 8],
		"props": [["kits/nature/tree_pineTallA_detailed", 6], ["kits/nature/tree_pineTallB_detailed", 6], ["kits/nature/tree_pineRoundC", 6], ["kits/halloween/tree_dead_large", 1.4], ["kits/nature/rock_largeC", 4], ["kits/nature/rock_tallE", 5], ["kits/nature/tent_detailedOpen", 4], ["kits/nature/stump_old", 4]],
		"lamp": ["kits/halloween/post_lantern", 1], "wall": Color(.45, .5, .58), "window": Color(1, .75, .4),
	},
	"desert": {
		"roads": "", "cars": 0, "towers": .1, "empty": .9, "hills": 7.0, "weather": "dust", "ground": Color(.72, .5, .3), "road": Color(.55, .4, .28),
		"sky": [Color(.12, .06, .16), Color(.9, .45, .2)], "fog": [Color(.65, .36, .2), .015], "ambient": Color(.62, .5, .5), "sun": [Color(1, .75, .5), 1.4],
		"lots": [["kits/dungeon/rubble_large", 1.3], ["kits/base/drill_structure", 4.6]], "count": [3, 6],
		"props": [["kits/nature/cactus_short", 5], ["kits/nature/cactus_tall", 5], ["kits/nature/rock_largeB", 5], ["kits/nature/rock_tallA", 6], ["kits/nature/rock_tallC", 6], ["kits/nature/tree_palmDetailedTall", 5], ["kits/halloween/ribcage", 3], ["kits/nature/statue_columnDamaged", 6], ["kits/nature/statue_head", 6]],
		"lamp": ["kits/halloween/post_skull", 1], "wall": Color(.62, .47, .34), "window": Color(1, .7, .35),
	},
	"hell": {
		"roads": "", "cars": 0, "towers": .12, "empty": .8, "hills": 6.0, "water": [-1.6, Color(1, .27, .02)], "lava": true, "weather": "embers", "ground": Color(.16, .07, .07), "road": Color(.3, .15, .13),
		"sky": [Color(.02, 0, .01), Color(.75, .1, .02)], "fog": [Color(.4, .06, .02), .02], "ambient": Color(.6, .3, .28), "sun": [Color(1, .4, .2), 1],
		"lots": [["kits/dungeon/rubble_large", 1.3], ["kits/halloween/crypt", 1.2]], "count": [3, 6],
		"props": [["kits/dungeon/pillar", 1.6], ["kits/dungeon/pillar_decorated", 1.6], ["kits/dungeon/wall_broken", 1.5], ["kits/dungeon/wall_archedwindow_open", 1.6], ["kits/dungeon/rubble_half", 1], ["kits/halloween/ribcage", 3], ["kits/halloween/skull_candle", 2.2], ["kits/nature/statue_obelisk", 6], ["kits/nature/statue_head", 5]],
		"lamp": ["kits/dungeon/torch_lit", 2], "wall": Color(.26, .12, .12), "window": Color(1, .25, .08),
	},
}

const FURNITURE := [["kits/dungeon/barrel_large", .7], ["kits/dungeon/box_large", .8], ["kits/dungeon/crates_stacked", .62], ["kits/dungeon/shelves", .75], ["kits/dungeon/table_medium_broken", .65], ["kits/dungeon/barrel_small_stack", .7], ["kits/dungeon/chair", .9]]

static var _scenes := {}
static var _sizes := {}

static func path(model: String) -> String:
	for ext in [".gltf", ".glb"]:
		if ResourceLoader.exists("res://assets/" + model + ext):
			return "res://assets/" + model + ext
	push_error("model not found: " + model)
	return ""

static func make(model: String) -> Node3D:
	if not _scenes.has(model):
		_scenes[model] = load(path(model))
		var first: Node3D = _scenes[model].instantiate()
		Surface.dress(model, first)
		return first
	return _scenes[model].instantiate()

## The model's bounding box at scale 1.
static func size_of(model: String) -> AABB:
	if not _sizes.has(model):
		var n := make(model)
		var box := AABB()
		var first := true
		for m in n.find_children("*", "MeshInstance3D", true, false):
			var t := Transform3D.IDENTITY
			var p: Node = m
			while p != n:
				t = p.transform * t
				p = p.get_parent()
			var b: AABB = t * m.get_aabb()
			box = b if first else box.merge(b)
			first = false
		if n is MeshInstance3D:
			box = n.get_aabb()
		n.free()
		_sizes[model] = box
	return _sizes[model]
