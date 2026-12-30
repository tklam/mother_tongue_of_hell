extends SceneTree
## No text may leave the screen: every story page, lesson, menu and message, on narrow, wide and
## notched screens. Run: godot --headless --path . --fixed-fps 60 -s tests/fit_check.gd
const SIZES := [[720, 1600], [720, 1280], [1600, 720], [1280, 720], [960, 720]]
var g: Node
var bad := 0
var seen := 0
var shape := ""
var who := ""

func _initialize() -> void:
	Learner.save_path = "user://fit.json"
	load("res://scripts/main.gd").settings_path = "user://fit.cfg"
	DirAccess.remove_absolute(Learner.save_path)
	run()

func complain(what: String) -> void:
	bad += 1
	if bad < 25:
		print("FAIL  %s, %s: %s" % [shape, who, what])

## Every visible label and button: its box on the screen, and its text in its box.
func look(under: Node) -> void:
	var s: Vector2 = g.get_viewport().get_visible_rect().size
	var i: Vector4 = g.inset()
	var ok := Rect2(i.x, i.y, s.x - i.x - i.z, s.y - i.y - i.w).grow(1)
	for n in under.find_children("*", "Control", true, false):
		if not (n is Label or n is Button) or not n.is_visible_in_tree() or n.text == "":
			continue
		seen += 1
		var r: Rect2 = n.get_global_rect()
		var rolls: bool = g.menu_roll != null and is_instance_valid(g.menu_roll) and g.menu_roll.is_ancestor_of(n)
		if r.position.x < ok.position.x or r.end.x > ok.end.x or (not rolls and (r.position.y < ok.position.y or r.end.y > ok.end.y)):
			complain("'%s' at %s" % [n.text.left(30).c_escape(), r])
		if n is Label:
			var f: Font = n.get_theme_font("font")
			var px: int = n.get_theme_font_size("font_size")
			if n.autowrap_mode == TextServer.AUTOWRAP_OFF and f.get_string_size(n.text.get_slice("\n", 0), HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > r.size.x + 2:
				complain("'%s' is wider than its label" % n.text.left(30))

func settle() -> void:
	for f in 3:
		await process_frame

func menus() -> void:
	for f in 3:
		await process_frame
	look(g.ui)
	var i: Vector4 = g.inset()
	var s: Vector2 = g.get_viewport().get_visible_rect().size
	var r: Rect2 = g.menu.get_global_rect()
	if r.position.x < i.x or r.end.x > s.x - i.z or r.position.y < i.y or r.end.y > s.y - i.w:
		complain("menu box %s" % r)

func run() -> void:
	g = load("res://main.tscn").instantiate()
	root.add_child(g)
	await process_frame
	g.play_chapter("ja", 3)
	g.explore()
	g.horde.clear()
	g.horde.crowd = -99
	var pages := []
	for c in g.tale.chapters:
		for p in c.before + c.after:
			pages.append(p)
	for h in g.teachings.heroes:
		pages.append([h.name, h.past])
		for line in h.hello:
			pages.append([h.name, line])
	pages.sort_custom(func(a, b): return a[1].length() > b[1].length())
	var says := []
	for c in g.tale.chapters:
		says.append_array(c.radio + [c.clue, c.get("arrive", "")])
		if c.has("needs"):
			says.append(c.needs.why)
	says.sort_custom(func(a, b): return a.length() > b.length())
	for size in SIZES:
		for notch in [false, true]:
			root.size = Vector2i(size[0], size[1])
			root.content_scale_size = Vector2i(720, 720)
			var tall: bool = size[1] > size[0]
			load("res://scripts/main.gd").fake_inset = (Vector4(0, 70, 0, 40) if tall else Vector4(70, 0, 40, 20)) if notch else Vector4.ZERO
			shape = "%dx%d%s" % [size[0], size[1], " notch" if notch else ""]
			await settle()
			who = "story"
			for p in pages.slice(0, 8):
				g.tell([p], g.explore)
				await menus()
			who = "titles"
			pages.sort_custom(func(a, b): return a[0].length() > b[0].length())
			g.tell([pages[0]], g.explore)
			await menus()
			pages.sort_custom(func(a, b): return a[1].length() > b[1].length())
			for code in ["ja", "ko", "zht", "yue"]:
				who = "lessons " + code
				for l in g.teachings.lessons[code]:
					g.open_menu("TOMAS", l[0] + "\n\n" + l[1], [["Continue", g.explore]])
					await menus()
				who = "fight " + code
				g.learner = Learner.new(code)
				g.font = load("res://assets/fonts/noto_%s.otf" % code)
				var words: Array = g.learner.words.duplicate()
				words.sort_custom(func(a, b): return a.word.length() * 3 + a.reading.length() + a.gloss.length() > b.word.length() * 3 + b.reading.length() + b.gloss.length())
				g.explore()
				var foes := []
				for x in 3:
					var d: Demon = g.horde.spawn("bones", g.city.settle(g.player.position + Vector3((x - 1) * 2, 0, -9)))
					d.rising = 0
					foes.append(d)
				g.begin_fight(foes)
				for x in 3:
					var d: Demon = g.foes[x]
					d.entry = words[x]
					d.words_left = 8
					g.prompts[d].show_entry(words[x], 0, false, 8, 8, [words[x + 3].word, words[x + 6].word])
				g.say("   ·   ".join(words.slice(0, 3).map(func(w): return "%s  %s  %s" % [w.word, w.reading, w.gloss])))
				await menus()
				var cards: Array = g.prompts.values().filter(func(c): return c.visible)
				for x in cards.size():
					for y in x:
						if cards[x].get_global_rect().grow(-2).intersects(cards[y].get_global_rect().grow(-2)):
							complain("cards overlap")
				# The same demons with the board down: cards must stay off the map and the edges.
				g.toggle_board()
				await menus()
				g.clear_foes()
				g.horde.clear()
				g.explore()
			who = "messages"
			for t in says.slice(0, 6):
				g.say(t, 9)
				await menus()
			who = "menus"
			for w in g.learner.words.slice(0, 12):
				g.learner.introduce(w.word)
			g.pause()
			for m in [func(): g.pause_menu(1), func(): g.journal(1), func(): g.word_list(1), func(): g.word_list(1, "sound"), func(): g.recap(), func(): g.phrase_page(1, 0), func(): g.word_page(1, "fading", "", 0), func(): g.word_page(1, "weak", "", 1), func(): g.word_page(1, "topic", g.learner.words[0].topic, 0), func(): g.chapter_notes(1), func(): g.gear_menu(1), func(): g.choose_mode("yue"), func(): g.choose_chapter("ja"), func(): g.show_menu(), func(): g.revise(g.explore)]:
				m.call()
				await menus()
			who = "models"
			g.view_models(g.explore)
			g.model_room.pick("demon", "necromancer")
			await settle()
			g.menu_roll = g.model_room.list.get_parent()      # the list scrolls
			look(g.model_room)
			g.model_room.leave()
			g.explore()
	print("ok    all of %d texts fit" % seen if bad == 0 else "FAIL  %d of %d texts do not fit" % [bad, seen])
	DirAccess.remove_absolute(Learner.save_path)
	quit(1 if bad else 0)
