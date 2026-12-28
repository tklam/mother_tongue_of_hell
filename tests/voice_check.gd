extends SceneTree
## Demons removed while waiting to speak must simply be skipped.
func _initialize() -> void:
	Learner.save_path = "user://voice.json"
	run()
func run() -> void:
	var g = load("res://main.tscn").instantiate()
	root.add_child(g)
	await process_frame
	g.play_chapter("ja", 0)
	g.explore()
	var word: String = g.learner.words[0].word
	for way in ["free", "queue_free"]:
		g.to_say.clear()
		g.speaker.stop()
		var d: Demon = g.horde.spawn("imp", g.player.position + Vector3(0, 0, -20))
		d.entry = g.learner.words[0]
		g.speak(word, d)
		g.horde.roamers.erase(d)
		d.call(way)
		if way == "queue_free":
			await process_frame
		g.run_voices(.1)
		print("ok    " if g.talker == null and not g.speaker.playing else "FAIL  ", "a demon gone by ", way, " says nothing")
	g.to_say.clear()
	g.speaker.stop()
	g.speak(word)
	g.run_voices(.1)
	print("ok    " if g.speaker.playing and g.speaker.bus == &"Master" else "FAIL  ", "a plain word is still spoken")
	DirAccess.remove_absolute(Learner.save_path)
	quit()
