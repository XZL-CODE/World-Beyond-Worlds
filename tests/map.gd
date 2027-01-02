extends Node
## The map as a player uses it: every sign can be picked and leads there, marks are walked to one after another, the small map keeps
## clear of all that is written, and nobody leaves a world while somebody there still waits.
##   godot --headless --path . --fixed-fps 60 res://tests/map.tscn -- [sandfall ...]       worlds; all six without a name

const Ear := preload("res://tests/careless.gd").Ear

var main: Main
var ear := Ear.new()
var wrong := 0
var _first := Vector3.ZERO             ## where one comes into the world


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_run.call_deferred()


func _run() -> void:
	OS.add_logger(ear)
	OS.set_environment("WBW_STAY", "1")
	Keys.bot = true
	main = Main.new()
	main.name = "Main"
	get_tree().root.add_child(main)
	var some := Array(OS.get_cmdline_user_args())
	for id: String in Game.WORLDS:
		if some.is_empty() or some.has(id):
			await _try(id)
	print("%s" % ["the map tells the truth. FINISHED" if wrong == 0 and ear.quiet() else "%d things are WRONG" % wrong])
	Main.leave(get_tree(), 0 if wrong == 0 and ear.quiet() else 1)


func check(what: String, good: bool) -> void:
	print("  %s  %s" % ["ok   " if good else "WRONG", what])
	if not good:
		wrong += 1


func pictures(n: int) -> void:
	for i in n:
		await get_tree().process_frame


## Talks are read on, pages stay as they are.
func seconds(t: float) -> void:
	for i in int(t * 60.0):
		if Ui.speech.busy() and i % 12 == 0:
			Input.action_press("use")
			await get_tree().process_frame
			Input.action_release("use")
		await get_tree().physics_frame


func _click(p: Vector2) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = true
	e.position = Ui.page.leaf.position + p
	Ui.page._gui_input(e)


func _open() -> void:
	for i in 1200:
		Ui.open("map")
		if Ui.page:
			break
		await seconds(0.1)
	await pictures(2)


func _try(id: String) -> void:
	print(id)
	Game.as_if(id)
	Game.steps.all = true
	Game.waiting = 0
	if id == "celadon":
		Game.world = id
		Game.note("story", "celadon.crossed", Vector3.INF, 0)     # closed while the ferrywoman was still speaking on the far shore
	await main.open(id)
	await seconds(4.0)
	var w := main.world
	while not w.way.ready:               # the land is surveyed beside the game, and here time runs fast
		await get_tree().process_frame
	if id == "celadon":
		check("the ferrywoman does not wait for ever", Game.has("folk", "weiniang"))
		Game.book("folk").erase("weiniang")
	_first = main.player.global_position
	Game.note("lamp", w.lamps.keys()[0], Vector3.INF, 0)
	await _signs(w)
	await _marks(w)
	await _corners()
	await _way_out(w)


func _signs(w: World) -> void:
	await _open()
	var page := Ui.page
	var all: Array = page._spots
	var close := 0
	for i in all.size():
		for j in i:
			if (all[i].on_map as Vector2).distance_to(all[j].on_map) < 18.0:
				close += 1
	check("%d signs, none on another" % all.size(), close == 0)
	var people := all.filter(func(s: Dictionary) -> bool: return s.kind == "folk").size()
	check("everybody and every house is on it", people == w.people.size() and all.filter(func(s: Dictionary) -> bool: return s.kind == "home").size() == w.rooms.size())
	var bad: Array[String] = []
	for s: Dictionary in all:
		if s.kind == "lamp" and s.on:
			continue
		_click(s.on_map)
		await pictures(1)
		var g := w.current_goal()
		var far := w.road.way()[-1].distance_to(w.goal_end(g)) if w.road.way().size() else INF
		if not w.road.bound_to(s.kind, s.id) or g.is_empty() or not w.goal_place(g).is_finite() or far > 12.0 or not Text.has(g.text):
			bad.append("%s %s: %s, the way ends %.0f m off" % [s.kind, s.id, g.get("text"), far])
		if page._pick_name.text == "" or not Text.has(page._pick_says.key):
			bad.append("%s %s has no words: %s, %s" % [s.kind, s.id, page._pick_name.key, page._pick_says.key])
		_click(s.on_map)
		await pictures(1)
		if w.road.bound_to(s.kind, s.id):
			bad.append("%s %s cannot be let go" % [s.kind, s.id])
	check("each leads there and can be let go %s" % [bad], bad.is_empty())


func _marks(w: World) -> void:
	var page := Ui.page
	var put: Array[Vector2] = []
	for k in 400:
		var p: Vector2 = page.MIDDLE + Vector2.RIGHT.rotated(k * 2.4) * (30.0 + k)
		if put.size() < 3 and page._spots.all(func(s: Dictionary) -> bool: return (s.on_map as Vector2).distance_to(p) > 30.0) and put.all(func(q: Vector2) -> bool: return q.distance_to(p) > 60.0):
			put.append(p)
			_click(p)
	check("three marks", w.road.marks().size() == 3)
	_click(put[1])
	check("one is taken away", w.road.marks().size() == 2)
	_click(put[1])
	check("the goal is the first of them", w.current_goal().text == "ui.goal.marks" and w.current_goal().args.n == 3)
	Game.store()
	Game.marks = {}
	Game.recall()
	check("they are kept", w.road.marks().size() == 3)
	Ui.close()
	await seconds(0.5)
	for left: int in [2, 1, 0]:
		main.player.warp(Road.spot(w.road.marks()[0]) + Vector3.UP * 0.5, 0.0)
		await seconds(1.0)
		check("%d still to go" % left, w.road.marks().size() == left)
	check("and then the story again", not w.current_goal().text.begins_with("ui.goal.mark"))


func _corners() -> void:
	var hud := Ui.hud
	for i in 600:
		if hud.is_visible_in_tree() and hud.chart.visible:
			break
		await seconds(0.1)
	var bad: Array[String] = []
	for corner: String in ["br", "bl", "tr", "tl"]:
		for wide: String in ["s", "m", "l"]:
			Save.prefs.small_map = corner
			Save.prefs.small_map_size = wide
			Ui._on_pref("small_map")
			hud.toast("ui.toast.there", {})
			await pictures(4)
			var box := Rect2(hud.chart.position, hud.chart.size)
			if not hud.get_rect().encloses(box):
				bad.append("%s %s is not on the screen" % [corner, wide])
			for r: Rect2 in hud._written() + hud._aside().filter(func(q: Rect2) -> bool: return q != box):
				if r.intersects(box):
					bad.append("%s %s covers %s" % [corner, wide, r])
	check("the small map is in nobody's way %s" % [bad], hud.chart.visible and bad.is_empty())
	Save.prefs.small_map = "off"
	Ui._on_pref("small_map")
	await pictures(3)
	check("and can be put away", not hud.chart.visible)
	Save.prefs.small_map = "br"
	Save.prefs.small_map_size = "m"
	Ui._on_pref("small_map")


func _way_out(w: World) -> void:
	w.road.let_go()
	main.player.warp(_first, 0.0)        # a mark may lie in deep water
	for k: String in w.beacons:
		Game.note("beacon", k, Vector3.INF, 0)
	await seconds(6.0)
	var waiting := w.road.owed().size()
	check("three fires, but %d people still wait" % waiting, waiting > 0 and not w.may_leave())
	check("the goal is one of them (%s)" % w.current_goal().text, w.current_goal().get("most", 0) > 0)
	check("nothing wakes", not w._stirred)
	Game.store()
	var old := Save.read_journey()
	old.erase("marks")
	Save.write_journey(old)
	Game.recall()
	check("but it does in a journey from before there was this rule", w.may_leave())
	Game.book("story").erase("free")
	var ms: Array[float] = []
	for b: Node3D in w.beacons.values():
		var t := Time.get_ticks_usec()
		w.way.find(_first, b.global_position)
		ms.append((Time.get_ticks_usec() - t) * 0.001)
	print("  a way to each beacon is found in %s ms" % [ms])
	for k: String in w.people:
		Game.note("folk", k, Vector3.INF, 0)
	check("then one may leave", w.may_leave())
	for i in 60:                         # whatever the fires still have to show comes first
		await seconds(1.0)
		if w._stirred and i > 3:
			break
	var p := main.player
	check("it wakes (mode %d, held %s, on the ground %s, talk %s, verses %s, page %s)" % [p.mode, p.held, p.is_on_floor(), Ui.speech.busy(), Ui.verses.busy, Ui.page], w._stirred)
	check("and there is a note", Game.has("note", "chu") or not Text.has(w.id + ".note.1"))
