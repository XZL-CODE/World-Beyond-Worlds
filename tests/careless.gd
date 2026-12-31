extends Node
## A careless player: walks off while somebody talks, opens the map in mid-air, leaves a world while a door is still opening.
## Does things at random with the real keys, and asks all the time whether everything is still in order. Exit code 1 when it is not.
##   godot --headless --path . --fixed-fps 60 res://tests/careless.tscn -- isles [minutes of play] [seed] ["do:expression" ...]

const PATIENCE := 75.0                ## seconds the hands may be tied without a talk, a page or a ride

## Everything the engine complains about, once each.
class Ear extends Logger:
	var heard := {}

	func _log_error(_function: String, file: String, line: int, code: String, rationale: String, _notify: bool, _kind: int, traces: Array[ScriptBacktrace]) -> void:
		var what := rationale if rationale != "" else code
		if what.contains("after await, but"):
			return                             # somebody was waiting in a world that is gone: that is how it ends
		var from := ""
		for t in traces:
			if t.get_frame_count():
				from = "%s:%d" % [t.get_frame_file(0), t.get_frame_line(0)]
				break
		heard["%s  (%s:%d) %s" % [what, file.get_file(), line, from]] = true

	## Says what was heard. True when it was nothing.
	func quiet() -> bool:
		for k: String in heard:
			print("ERROR HEARD  ", k)
		return heard.is_empty()

var main: Main
var ear := Ear.new()
var wrong: Array[String] = []
var clock := 0.0
var played := 0.0                     ## seconds in a world: opening one takes thousands of empty frames when nothing is drawn
var did := {}
var _tied := 0.0
var _shut_in := 0.0                   ## for how long something has been open without a break
var _loose := 0.0
var _home := ""
var _since := 0
var _seen := 0.0
var _last: Array[String] = []         ## what was done last, for the case that everything stands still


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	OS.add_logger(ear)
	_run.call_deferred()


func _run() -> void:
	var a := Array(OS.get_cmdline_user_args())
	_home = a.pop_front() if a.size() else "isles"
	var minutes := float(a.pop_front()) if a.size() and str(a[0]).is_valid_float() else 4.0
	seed(int(a.pop_front()) if a.size() and str(a[0]).is_valid_int() else 1)
	OS.set_environment("WBW_STAY", "1")
	Keys.bot = true
	Game.as_if(_home)
	main = Main.new()
	main.name = "Main"
	get_tree().root.add_child(main)
	await main.open(_home)
	played = 0.0
	for o: String in a:
		if o.begins_with("do:"):
			var e := Expression.new()
			if e.parse(o.substr(3), ["world", "player", "game"]) == OK:
				e.execute([main.world, main.player, Game], main.world)
	while played < minutes * 60.0 and wrong.is_empty():
		await _something()
	while main.travelling:
		await get_tree().physics_frame
	var acts := 0
	for k: String in did:
		acts += did[k]
	if wrong.is_empty() and acts < minutes * 6.0:
		wrong.append("only %d things were done in %.0f s: this run says nothing" % [acts, played])
	for k: String in ear.heard:
		print("ERROR  ", k)
	for k in wrong:
		print("WRONG  ", k)
	print("%s: %.0f s of carelessness, %s, %d errors" % [_home, played, "in order" if wrong.is_empty() else "NOT IN ORDER", ear.heard.size()], "  ", did)
	get_tree().quit(0 if wrong.is_empty() and ear.heard.is_empty() else 1)


func _physics_process(delta: float) -> void:
	clock += delta
	_watch()
	if main == null or main.travelling or main.world == null or not is_instance_valid(main.world):
		_tied = 0.0
		return
	var p := main.player
	if p == null:
		return
	played += delta
	var busy := Ui.page != null or Ui.speech.busy() or Ui.gift.open or Ui.slips.open
	_shut_in = _shut_in + delta if busy else 0.0
	if _shut_in > 60.0 and wrong.is_empty():
		wrong.append("one page for %.0f s, whatever is pressed: page %s %s, open %s, asking %s, gift %s, slips %s, last %s" % [_shut_in, Ui.page, Ui._stack,
			Ui.speech.open, Ui.speech.asking, Ui.gift.open, Ui.slips.open, _last])
	if get_tree().paused != Ui._stands_still():
		_loose += delta
		if _loose > 2.0:
			wrong.append("the world is %s although %s" % ["still" if get_tree().paused else "moving", "nothing is open" if get_tree().paused else "a page is open"])
	else:
		_loose = 0.0
	_tied = _tied + delta if (p.held or p._out or not Keys.playing()) and not busy and p.mode != Player.Mode.RIDE and not get_tree().paused else 0.0
	if _tied > PATIENCE:
		wrong.append("the hands have been tied for %.0f s: held %s, out %s, playing %s, at %.1v, goal %s" % [_tied, p.held, p._out, Keys.playing(), p.global_position, main.world.current_goal().get("text", "")])
	var at := p.global_position
	if not at.is_finite() or absf(at.x) > 900.0 or absf(at.z) > 900.0 or at.y < main.world.land.low - 60.0:
		wrong.append("the traveller is nowhere: %v" % at)


## A journey that never ends, or a player who does nothing any more: in real seconds, because opening a world takes thousands of empty
## frames when nothing is drawn.
func _watch() -> void:
	if main == null or (not main.travelling and played > _seen):
		_since = Time.get_ticks_msec()
		_seen = played + 1.0
		return
	if Time.get_ticks_msec() - _since < 100_000:
		return
	print("HANGS  travelling %s: world %s, player %s, page %s, paused %s, still %s, speech %s, gift %s, slips %s, last %s" % [main.travelling,
		main.world, main.player, Ui.page, get_tree().paused, Ui._stands_still(), Ui.speech.busy(), Ui.gift.open, Ui.slips.open, _last])
	for k: String in ear.heard:
		print("ERROR  ", k)
	print("%s: NOT IN ORDER after %.0f s" % [_home, played], "  ", did)
	set_physics_process(false)
	get_tree().quit(1)


func _wait(secs: float) -> void:
	var until := clock + secs
	while clock < until:
		await get_tree().physics_frame


func _press(action: String, secs := 0.06) -> void:
	Input.action_press(action)
	await _wait(secs)
	Input.action_release(action)
	await _wait(0.05)


## One careless act.
func _something() -> void:
	if main.travelling or main.world == null or not is_instance_valid(main.world) or main.player == null:
		await _wait(0.5)
		if not main.travelling and main.player == null and Ui._stack.size() and Ui._stack[0] == "title":
			_note("continue")            # a careless hand on "to the title" in the menu: the only way on is back in
			Ui._on_asked("continue", "")
			await _wait(2.0)
		return
	var p := main.player
	if Ui.page or Ui.speech.busy() or Ui.gift.open or Ui.slips.open:
		_note("page")
		if randf() < 0.15 and Ui.page == null:
			await _press("menu")
		elif randf() < 0.5:
			await _press(["left", "right", "forward", "back"].pick_random())
		elif Ui.page and randf() < 0.6:
			await _press("menu")
		elif not _at_the_door():
			await _press("use")
		return
	match randi() % 16:
		0, 1, 2: await _walk(p, randf_range(1.0, 6.0))
		3:
			_note("leap")
			await _press("jump", 0.1)
			await _press("jump", randf_range(0.1, 3.0))
		4:
			_note("pulse")
			await _press("pulse", [0.05, 1.0].pick_random())
		5: await _press("ability")
		6: await _press("guide")
		7:
			_note("open")
			await _press(["menu", "map", "help"].pick_random())
			await _wait(0.4)
		8, 9, 10: _go_somewhere(p)
		11:
			_note("hurt")
			p.hurt(randi_range(1, 2), p.global_position + Vector3(1, 0, 0))
			await _wait(0.6)
		12:
			if randf() < 0.35 and Game.world != "mote":
				_note("journey")
				var been := Game.WORLDS.slice(0, Game.WORLDS.find(_home) + 1)
				main.travel(been.pick_random())
				await _wait(1.0)
		13:
			if randf() < 0.3:
				_note("title")
				Ui._on_asked("leave", "")
				await _wait(3.0)
				while main.travelling:
					await _wait(0.5)
				Ui._on_asked("continue", "")
				await _wait(2.0)
		_:
			if p.spot:
				_note("use " + p.spot.label.get_slice(".", 2))
				await _press("use")
				await _wait(randf_range(0.0, 3.0))


## On the entry that closes the game: the one thing this player is not allowed to do.
func _at_the_door() -> bool:
	if Ui.page is not Page or Ui.page.get("_list") == null:
		return false
	var doing: Array = Ui.page.get("DOING") if Ui.page.get("DOING") else (Ui.page.get("_doing") if Ui.page.get("_doing") else [])
	var at: int = Ui.page._list.at
	return at >= 0 and at < doing.size() and doing[at] == "quit"


func _walk(p: Player, secs: float) -> void:
	_note("walk")
	Keys.bot_look = Vector2(randf_range(-1.5, 1.5), 0)
	Keys.bot_move = Vector2(randf_range(-0.5, 0.5), 1.0).normalized()
	if randf() < 0.5:
		Input.action_press("sprint")
	var until := clock + secs
	while clock < until and is_instance_valid(p) and p.spot == null:
		await get_tree().physics_frame
	Keys.bot_move = Vector2.ZERO
	Input.action_release("sprint")


## Set down near something, as if one had walked there.
func _go_somewhere(p: Player) -> void:
	if p.held or p.mode == Player.Mode.RIDE:
		return
	_note("elsewhere")
	var w := main.world
	var all: Array[Vector3] = []
	for s in Spot.all:
		if s.enabled and s.is_visible_in_tree():
			all.append(s.global_position)
	for g: Array in [w.lamps.values(), w.beacons.values(), w.people.values(), w.vistas.values(), w.peaks.values()]:
		all.append(g.pick_random().global_position if g.size() else w.arrival().origin)
	var goal := w.goal_place(w.current_goal()) if not w.current_goal().is_empty() else Vector3.INF
	if goal.is_finite():
		all.append(goal)
		all.append(goal)
	var to: Vector3 = all.pick_random()
	var a := randf() * TAU
	to += Vector3(sin(a), 0, cos(a)) * randf_range(0.6, 2.0)
	to.y = maxf(to.y, maxf(w.land.y_at(to.x, to.z), 0.0 if w.has_sea() else -INF)) + 0.3
	p.warp(to, World.toward(to, all.pick_random()))


func _note(what: String) -> void:
	_last.append("%.1f %s" % [played, what])
	if _last.size() > 12:
		_last.pop_front()
	did[what] = did.get(what, 0) + 1
