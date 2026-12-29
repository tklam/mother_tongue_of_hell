extends SceneTree
## A bot finishes chapters from start to end, needing a few seconds for every word.
## Run: godot --headless --path . --fixed-fps 60 -s tests/campaign.gd -- <language> <first> <last>
const Bot := preload("res://tests/bot.gd")
var THINK := int(OS.get_environment("THINK")) if OS.has_environment("THINK") else 210   # frames per word
var bad := 0
var breaks := 0                  # practice breaks along the way

func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	Learner.save_path = "user://campaign_%s_%s.json" % [a[0], a[1]]
	load("res://scripts/main.gd").settings_path = "user://campaign_%s.cfg" % a[1]
	DirAccess.remove_absolute(Learner.save_path)
	run(a[0], int(a[1]) - 1, int(a[2]) - 1)

func press(g) -> void:
	if g.menu_inner.get_child_count() > 0 and g.menu_inner.get_child(0) is Revision:
		breaks += 1
		Bot.answer_round(g, g.menu_inner.get_child(0))
		return
	var rows: Array = g.menu_box.find_children("*", "Button", true, false)
	if not g.errand.is_empty() and g.recipient and g.recipient.position.distance_to(g.player.position) < 3.5:
		for b in rows:
			if b.text == g.errand.ask.gloss:
				b.pressed.emit()
				return
	for b in rows:
		if b.text == ("Stay a little" if OS.has_environment("STAY") else "Go on"):
			b.pressed.emit()
			return
	for b in rows:
		if g.staying and b.text.begins_with("Go on"):
			b.pressed.emit()
			return
	for b in rows:
		if b.text == "Continue":
			b.pressed.emit()
			return
	if not rows.is_empty():
		rows[0].pressed.emit()

func run(code: String, first: int, last: int) -> void:
	seed(first + 5)
	var g = load("res://main.tscn").instantiate()
	root.add_child(g)
	await process_frame
	for n in range(first, last + 1):
		g.play_chapter(code, n)
		var bot := Bot.new()
		var frames := 0
		breaks = 0
		var busy := 0
		var hurt := 0
		var fights := 0
		var stayed := 0
		var was := 1
		var rounds := 0
		var weak := 0
		var swaps := 0
		var low := 999
		var mp_was: int = g.mp
		var result := "ran out of time"
		while frames < 60 * 480:
			await physics_frame
			frames += 1
			if frames % 2400 == 0 and OS.has_environment("TRACE"):
				print("   %d s mode %d fights %d me %s target %s held %d done %s still %d next %s hunters %d" % [frames / 60, g.mode, fights, g.player.position.round(), Bot.target(g).round(), g.held, g.done, bot.still, bot.trail.slice(0, 1), g.horde.roamers.filter(func(d): return d.hunting).size()])
			if g.mode == 3:
				# Health is topped up below, so this is a lost race or clock.
				result = g.menu_box.get_child(0).text
				break
			if g.hp < 60:
				hurt += g.max_hp() - g.hp
				g.hp = g.max_hp()
			if g.mode == 5:
				if g.menu_box.get_child(0).text.ends_with("COMPLETE") or g.menu_box.get_child(0).text == "THE END":
					result = "ok"
					break
				press(g)
			elif g.mode == 1:
				stayed += int(g.staying)
				if stayed > 60 * 60 and not g.won:
					stayed = 0
					g.pause()       # long enough: on by the pause menu
					press(g)
					continue
				if OS.has_environment("GUIDED"):
					g.set_guided(true) if not g.guided else null
					was = 1
					continue
				if not g.in_reach().is_empty():
					g.toggle_board()
					continue
				if g.mp < 14 and g.foes.is_empty() and Revision.ready_for(g.learner) and g.race == null:
					rounds += 1
					Bot.revise(g)
					mp_was = g.mp
				if was == 2:
					bot.think = 0
				if OS.has_environment("IDLE"):
					g.player.stick = Vector2.ZERO    # to see a race being lost
				else:
					bot.steer(g)
			elif g.mode == 2:
				if was != 2:
					fights += 1
					busy = 0
				busy += 1
				if busy % THINK == 0 and not Bot.fight(g):
					bad += 1
			low = mini(low, g.mp)
			weak += int(g.overdrawn)
			was = g.mode
		if result != "ok":
			bad += 1
			print("   at %s, target %s, held %d, done %s, still %d, trail %s" % [g.player.position, Bot.target(g), g.held, g.done, bot.still, bot.trail.slice(0, 2)])
		print("%s  %d. %s: %d s, %d fights, %d kills, %d health lost, lowest MP %d, %d revisions, %d breaks, %d words known%s" % ["ok   " if result == "ok" else "FAIL ", n + 1, g.this_chapter().title, frames / 60, fights, g.kills, hurt + g.max_hp() - g.hp, low, rounds, breaks, g.learner.memory.size(), "" if result == "ok" else "  -> " + result])
	DirAccess.remove_absolute(Learner.save_path)
	quit(1 if bad else 0)
