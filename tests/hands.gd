extends Node
## Real hands: sends what a keyboard, a mouse, a trackpad and a gamepad send, where the engine itself puts it, before the first step
## of a picture. Every other test sets the actions directly and would not notice a key that no longer reaches the game.
##   godot --headless --path . --fixed-fps 60 res://tests/hands.tscn -- controls keys|pad          the table of README.md, line by line
##   godot --headless --path . --fixed-fps 60 res://tests/hands.tscn -- pages keys|pad|mouse       from the title through every page and back
## Exit code 1 when something does not do what it should, or an error is heard. Works at any --fixed-fps.
## What it cannot try: a caught pointer, which does not exist without a screen.

const Ear := preload("res://tests/careless.gd").Ear
const KEYS := {
	forward = KEY_W, back = KEY_S, left = KEY_A, right = KEY_D, jump = KEY_SPACE, sprint = KEY_SHIFT, use = KEY_E, pulse = KEY_F,
	ability = KEY_R, guide = KEY_Q, map = KEY_M, menu = KEY_ESCAPE, picture = KEY_P, help = KEY_H, boon = KEY_B,
}
const PAD := {
	jump = JOY_BUTTON_A, use = JOY_BUTTON_X, pulse = JOY_BUTTON_RIGHT_SHOULDER, sprint = JOY_BUTTON_LEFT_SHOULDER,
	ability = JOY_BUTTON_Y, guide = JOY_BUTTON_DPAD_UP, map = JOY_BUTTON_BACK, menu = JOY_BUTTON_START, picture = JOY_BUTTON_DPAD_LEFT,
	help = JOY_BUTTON_DPAD_DOWN, boon = JOY_BUTTON_B,
}
const STICK := {
	forward = [JOY_AXIS_LEFT_Y, -1.0], back = [JOY_AXIS_LEFT_Y, 1.0], left = [JOY_AXIS_LEFT_X, -1.0], right = [JOY_AXIS_LEFT_X, 1.0],
}
const AT_REST := 0.06                 ## no stick comes back to nothing
const IN_LISTS := {
	keys = {up = KEY_UP, down = KEY_S, left = KEY_A, right = KEY_RIGHT, yes = KEY_ENTER, back = KEY_ESCAPE, menu = KEY_ESCAPE, turn = KEY_Q},
	pad = {up = JOY_BUTTON_DPAD_UP, down = JOY_BUTTON_DPAD_DOWN, left = JOY_BUTTON_DPAD_LEFT, right = JOY_BUTTON_DPAD_RIGHT,
		yes = JOY_BUTTON_A, back = JOY_BUTTON_B, menu = JOY_BUTTON_START, turn = JOY_BUTTON_RIGHT_SHOULDER},
}

var main: Main
var p: Player
var device := "keys"
var bad := 0
var ear := Ear.new()

var _due: Array[InputEvent] = []
var _picture := -1
var _mods := {}
var _pointer := Vector2(800, 500)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().physics_frame.connect(_flush)
	get_tree().process_frame.connect(_flush)
	get_tree().root.size = Vector2i(1600, 1000)
	_run.call_deferred()


func _run() -> void:
	OS.add_logger(ear)
	var a := OS.get_cmdline_user_args()
	device = a[1] if a.size() > 1 else "keys"
	main = Main.new()
	main.name = "Main"
	if a.size() and a[0] == "pages":
		await _pages()
	else:
		await _controls()
	bad += ear.heard.size()
	print("with %s: %s" % [device, "all is well" if bad == 0 else "%d things are WRONG" % bad])
	Main.leave(get_tree(), 0 if bad == 0 else 1)


## ------------------------------------------------------------------ the hands

func _flush() -> void:
	if _picture == Engine.get_process_frames():
		return
	_picture = Engine.get_process_frames()
	var now := _due
	_due = []
	for e in now:
		Input.parse_input_event(e)


func pictures(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func seconds(t: float) -> void:
	await get_tree().create_timer(t, true).timeout


## While a world is being made, a run without a screen draws thousands of pictures a second: that time does not count.
func until(done: Callable, most := 60.0) -> bool:
	var t := 0.0
	while not done.call() and t < most:
		await get_tree().process_frame
		t += 0.0 if main.travelling else get_process_delta_time()
	return done.call()


func key(k: Key, down: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = k
	e.keycode = k
	e.key_label = k
	e.pressed = down
	e.unicode = k + 32 if down and k >= KEY_A and k <= KEY_Z else 0
	if k in [KEY_SHIFT, KEY_META, KEY_CTRL]:
		_mods[k] = down
	e.shift_pressed = _mods.get(KEY_SHIFT, false)
	e.meta_pressed = _mods.get(KEY_META, false)
	e.ctrl_pressed = _mods.get(KEY_CTRL, false)
	_due.append(e)


func button(b: JoyButton, down: bool) -> void:
	var e := InputEventJoypadButton.new()
	e.button_index = b
	e.pressed = down
	e.pressure = 1.0 if down else 0.0
	_due.append(e)


func stick(a: JoyAxis, v: float) -> void:
	var e := InputEventJoypadMotion.new()
	e.axis = a
	e.axis_value = v
	_due.append(e)


func point(at: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	var q := get_tree().root.get_final_transform() * at
	e.position = q
	e.global_position = q
	e.relative = q - _pointer
	e.screen_relative = e.relative
	if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		e.button_mask = MOUSE_BUTTON_MASK_LEFT
	_pointer = q
	_due.append(e)


func press(down: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = down
	e.position = _pointer
	e.global_position = _pointer
	_due.append(e)


func click(at: Vector2) -> void:
	point(at)
	await pictures(2)
	press(true)
	await pictures(4)
	press(false)
	await pictures(3)


## Holds what does this action on the device in use, or lets it go.
func hold(action: String, down: bool) -> void:
	if device != "pad":
		key(KEYS[action], down)
	elif STICK.has(action):
		stick(STICK[action][0], STICK[action][1] if down else AT_REST)
	else:
		button(PAD[action], down)


func tap(action: String, n := 5) -> void:
	hold(action, true)
	await pictures(n)
	hold(action, false)
	await pictures(2)


## Up, down, yes and back in a list or on a page.
func go(what: String) -> void:
	for down: bool in [true, false]:
		if device == "pad":
			button(IN_LISTS.pad[what], down)
		else:
			key(IN_LISTS.keys[what], down)
		await pictures(5 if down else 3)


func middle(c: Control) -> Vector2:
	return c.get_global_transform_with_canvas() * (c.size * 0.5)


func check(what: String, is_so: Variant, wanted: Variant = true) -> bool:
	var ok := str(is_so) == str(wanted)
	bad += 0 if ok else 1
	print("%s %s%s" % ["  ok " if ok else "WRONG", what, "" if ok else ": %s, not %s" % [is_so, wanted]])
	return ok


## ------------------------------------------------------------------ the controls

func _controls() -> void:
	OS.set_environment("WBW_STAY", "1")
	Game.as_if("isles")
	Game.steps.all = true
	Game.abilities.glide = true
	Game.book("story")["lantern"] = true
	get_tree().root.add_child(main)
	await main.open("isles")
	p = main.player
	await until(func() -> bool: return Keys.playing() and not p.held)
	p.lantern = 1.0
	await _on_foot()
	await _light()
	await _in_the_air()
	await _on_the_water()
	await _in_a_talk()
	await _in_a_picture()
	await _elsewhere()


func _state() -> String:
	return Player.STATES[p.mode]


func _home(up := 0.0) -> void:
	for a: String in ["forward", "left", "jump", "sprint"]:
		hold(a, false)
	var t := main.world.arrival()
	p.warp(t.origin + Vector3.UP * up, t.basis.get_euler().y)
	await seconds(0.8 if up == 0.0 else 0.1)


func _on_foot() -> void:
	for a: String in STICK:
		await _home()
		var from := p.global_position
		hold(a, true)
		await seconds(0.7)
		hold(a, false)
		var gone := (p.global_position - from).rotated(Vector3.UP, -p.cam.yaw)
		check("walks " + a, [signi(roundi(gone.x / 1.6)), signi(roundi(gone.z / 1.6))], {forward = [0, -1], back = [0, 1], left = [-1, 0], right = [1, 0]}[a])
	await _home()
	hold("forward", true)
	await seconds(0.6)
	var walking := p.velocity.length()
	hold("sprint", true)
	await seconds(0.5)
	check("runs, %.1f instead of %.1f m/s" % [p.velocity.length(), walking], p.velocity.length() > walking * 1.3)
	hold("jump", true)
	await pictures(6)
	check("jumps while running", p.velocity.y > 1.0)
	hold("jump", false)
	hold("sprint", false)
	await seconds(1.5)
	check("walks again, %.1f m/s" % p.velocity.length(), p.velocity.length() < walking * 1.2)
	await _home()
	var was := Vector2(p.cam.yaw, p.cam.pitch)
	if device == "pad":
		stick(JOY_AXIS_RIGHT_X, 1.0)
		await seconds(0.4)
		stick(JOY_AXIS_RIGHT_X, AT_REST)
		stick(JOY_AXIS_RIGHT_Y, -1.0)
		await seconds(0.3)
		stick(JOY_AXIS_RIGHT_Y, AT_REST)
	else:
		for k: Key in [KEY_RIGHT, KEY_UP]:
			key(k, true)
			await seconds(0.4)
			key(k, false)
	await pictures(3)
	check("looks to the right and up", p.cam.yaw < was.x - 0.3 and p.cam.pitch > was.y + 0.15)
	was.x = p.cam.yaw
	await seconds(0.5)
	check("a stick at rest turns nothing", absf(p.cam.yaw - was.x) < 0.03)
	for a: String in ["dash", "gale", "leap2"]:
		Game.abilities[a] = true
	await tap("sprint", 2)
	check("dashes", p._dash_wait > 0.5)
	await seconds(1.6)
	await _home()
	await tap("ability")
	check("calls the wind", p._gale_wait > 5.0)
	await seconds(2.0)
	await _home()
	await tap("guide")
	await seconds(0.3)
	check("a wisp comes", is_instance_valid(Wisp._one))


func _light() -> void:
	var rings: Array[float] = []
	p.pulsed.connect(func(_at: Vector3, reach: float, _strength: float) -> void: rings.append(reach))
	await tap("pulse")
	await seconds(1.0)
	check("one press, one ring of light", rings.size(), 1)
	hold("pulse", true)
	await seconds(1.6)
	hold("pulse", false)
	await seconds(1.0)
	check("held, a wider one", rings[-1] > rings[0])
	if device == "keys":
		var n := rings.size()
		press(true)
		await pictures(4)
		press(false)
		await seconds(1.0)
		check("a click does it too", rings.size(), n + 1)


func _in_the_air() -> void:
	await _home(60.0)
	hold("jump", true)
	await seconds(0.8)
	check("the umbrella opens", _state(), "glide")
	var was := p.rotation.y
	hold("left", true)
	await seconds(1.0)
	hold("left", false)
	check("it can be steered", angle_difference(was, p.rotation.y) > 0.3)
	await tap("menu")
	await seconds(0.4)
	check("the menu opens in flight", Ui._stack, ["menu"])
	await tap("menu")
	var t0 := Engine.get_physics_frames()
	await until(func() -> bool: return Keys.playing(), 4.0)
	check("the hands are back at once", Engine.get_physics_frames() - t0 < 20)
	await seconds(1.0)
	check("and the umbrella is still open", _state(), "glide")
	hold("jump", false)
	await pictures(4)
	check("it closes", _state(), "air")


func _on_the_water() -> void:
	var w := main.world
	if w.boat == null:
		w._moored.queue_free()
		w._float_boat()
		await seconds(0.5)
	await _home()
	p.warp(Vector3(w.boat.global_position.x, 0.5, w.boat.global_position.z + 9.0), 0.0)
	await seconds(1.2)
	if check("floats", _state(), "swim"):
		var from := p.global_position
		hold("right", true)
		await seconds(1.0)
		hold("right", false)
		check("swims", p.global_position.distance_to(from) > 0.8)
		await tap("jump")
		check("leaps out of the water", _state(), "air")
		await seconds(1.0)
	for b: Transform3D in w.boat.berths:
		w.boat.moor(b.origin, b.basis.get_euler().y)
		p.warp(b.origin + Vector3(0, 1.5, 3), 0.0)
		await seconds(0.4)
		if w.boat._dry_place().is_finite():
			break
	await _board()
	await seconds(0.5)
	check("one press, still aboard", w.boat.manned)
	await tap("use")
	await seconds(1.6)
	check("steps ashore", [w.boat.manned, _state()], [false, "walk"])
	w.boat.moor(Vector3(460, 0, 330), -2.5)
	await _board()
	hold("forward", true)
	await seconds(2.0)
	var rowing: float = w.boat.speed
	hold("sprint", true)
	await seconds(2.5)
	check("rows, and faster", rowing > 1.0 and w.boat.speed > rowing * 1.1)
	hold("sprint", false)
	hold("forward", false)
	var course: float = w.boat._yaw
	hold("right", true)
	await seconds(1.0)
	hold("right", false)
	check("turns the boat", absf(w.boat._yaw - course) > 0.15)
	await tap("use")
	await seconds(0.6)
	check("does not step off where there is no shore", w.boat.manned)
	w.boat._left_alone(p)


func _board() -> void:
	var b: Boat = main.world.boat
	for i in 8:
		p.warp(b.global_transform * Vector3(cos(i * 0.8) * 2.2, 0.8, sin(i * 0.8) * 2.2), 0.0)
		p.look_at(Vector3(b.global_position.x, p.global_position.y, b.global_position.z))
		await seconds(0.8)
		if p.spot:
			break
	await tap("use")
	await seconds(1.6)
	check("goes aboard", [_state(), b.manned], ["ride", true])


func _in_a_talk() -> void:
	await _home()
	var who: Node3D = main.world.people.values()[0]
	for i in 8:
		p.warp(who.global_position + Vector3(cos(i * 0.8), 0.3, sin(i * 0.8)) * 1.6, 0.0)
		p.look_at(Vector3(who.global_position.x, p.global_position.y, who.global_position.z))
		await seconds(0.4)
		if p.spot:
			break
	hold("use", true)
	await until(func() -> bool: return Ui.speech.busy(), 3.0)
	await pictures(2)
	check("a talk begins, and the same press does not finish its first line", Ui.speech.busy() and Ui.speech._typed < 6.0)
	hold("use", false)
	await seconds(0.3)
	var at := p.global_position
	hold("forward", true)
	await seconds(0.6)
	hold("forward", false)
	check("nobody walks off in the middle of it", p.global_position.distance_to(at) < 0.5)
	await tap("menu")
	await seconds(0.4)
	check("the menu lies over it", [Ui._stack, Ui.speech.visible], [["menu"], false])
	await tap("menu")
	await seconds(0.4)
	check("then it goes on", Ui.speech.busy() and Ui.speech.visible)
	var n := 0
	while Ui.speech.busy() and n < 60:
		await tap("use" if Ui.speech.asking else ["use", "jump", "pulse"][n % 3])
		await seconds(0.2)
		n += 1
	await until(func() -> bool: return Keys.playing(), 4.0)
	await pictures(4)
	check("it ends, and the last press does nothing else", not Ui.speech.busy() and p.velocity.y < 0.5)


func _in_a_picture() -> void:
	await _home()
	await tap("picture")
	await seconds(0.5)
	if not check("picture mode", Ui._stack, ["picture"]):
		return
	var page := Ui.page
	var from: Vector3 = page._cam.global_position
	hold("forward", true)
	await seconds(0.5)
	hold("forward", false)
	check("the camera flies", from.distance_to(page._cam.global_position) > 1.0)
	for how: String in ["trigger"] if device == "pad" else ["two fingers", "pinch"]:
		var lens: float = page._lens
		if how == "trigger":
			stick(JOY_AXIS_TRIGGER_RIGHT, 1.0)
			await seconds(0.5)
			stick(JOY_AXIS_TRIGGER_RIGHT, 0.0)
		elif how == "pinch":
			var e := InputEventMagnifyGesture.new()
			e.factor = 1.2
			_due.append(e)
		else:
			var e := InputEventPanGesture.new()
			e.delta = Vector2(0, -3)
			_due.append(e)
		await pictures(3)
		check("comes nearer, " + how, page._lens < lens)
	await tap("ability")
	check("oneself hidden", p.visible, false)
	await tap("menu")
	await seconds(0.4)
	check("and out again, visible", [Ui._stack, p.visible], [[], true])


## Another window has the keys: the journey rests, and goes on when one comes back.
func _elsewhere() -> void:
	for what: int in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_WINDOW_FOCUS_OUT]:
		await until(func() -> bool: return Keys.playing(), 4.0)
		hold("forward", true)
		await seconds(0.4)
		_tell(what)
		await pictures(2)
		check("another window, %d: rests under the menu" % what, Ui.page != null and Ui.page.is_inside_tree() and get_tree().paused and not Keys.playing())
		hold("forward", false)
		_tell(NOTIFICATION_APPLICATION_FOCUS_IN)
		_tell(NOTIFICATION_WM_WINDOW_FOCUS_IN)
		await tap("menu")
		check("goes on", await until(func() -> bool: return Keys.playing(), 4.0))
		var at := p.global_position
		await seconds(0.4)
		check("and nothing is still held", p.global_position.distance_to(at) < 0.6)
	if device == "keys":
		key(KEY_META, true)
		await pictures(2)
		for k: Key in [KEY_M, KEY_H, KEY_P]:
			key(k, true)
			await pictures(3)
			key(k, false)
			await pictures(2)
		key(KEY_META, false)
		await seconds(0.3)
		check("Cmd with a letter speaks to the system, not to the game", Ui._stack, [])
		var floor_y := p.global_position.y
		var top := floor_y
		key(KEY_META, true)
		key(KEY_SPACE, true)
		for i in 30:
			await pictures(1)
			top = maxf(top, p.global_position.y)
		key(KEY_SPACE, false)
		key(KEY_META, false)
		await seconds(0.2)
		check("Cmd with the jump key does not jump", top < floor_y + 0.15)
		var here := p.global_position
		key(KEY_CTRL, true)
		hold("forward", true)
		await seconds(0.8)
		hold("forward", false)
		key(KEY_CTRL, false)
		check("who holds Ctrl can walk", p.global_position.distance_to(here) > 1.2)
	Game.book("beacon")["one"] = true
	main.travel("isles")
	await seconds(1.2)
	_tell(NOTIFICATION_APPLICATION_FOCUS_OUT)
	await until(func() -> bool: return not main.travelling and main.player != null)
	await seconds(2.5)
	check("who arrives while away finds the journey resting", [get_tree().paused, Ui._stack], [true, ["menu"]])
	_tell(NOTIFICATION_APPLICATION_FOCUS_IN)
	await tap("menu")
	check("and it goes on", await until(func() -> bool: return Keys.playing(), 4.0))


## As the engine does: one goes through the whole tree, the other to the window's nodes.
func _tell(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_FOCUS_IN]:
		get_tree().notification(what)
	else:
		Ui.notification(what)


## ------------------------------------------------------------------ the pages

func _pages() -> void:
	get_tree().root.add_child(main)
	await seconds(1.0)
	check("the title", _where(), "title")
	if device != "mouse":
		await go("back")
		check("nothing lies behind it", _where(), "title")
	await until(func() -> bool: return not main.travelling)
	await seconds(1.0)
	var title := Ui.page
	var lang := Text.lang
	await _pick("lang", title._doing, title._list)
	check("the other language", Text.lang != lang)
	await _pick("lang", title._doing, title._list)
	await _pick("settings", title._doing, title._list)
	check("settings", _where(), "title/settings")
	await _settings()
	await _back()
	check("the title again", _where(), "title")
	await _pick("new", Ui.page._doing, Ui.page._list)
	check("a new journey, the first: the guide", [_where(), Ui.setting_out], ["guide", true])
	await until(func() -> bool: return main.player != null and not main.travelling, 90.0)
	await seconds(3.0)
	check("it stays until it has been read", [_where(), main.player.pose if main.player else ""], ["guide", "sleep"])
	if device == "mouse":
		await click(Vector2(800, 500))
	else:
		await go("yes")
	await seconds(0.45)
	check("and goes on", [_where(), get_tree().paused, Ui.setting_out], ["", false, false])
	await until(func() -> bool: return main.player != null and not main.travelling and Keys.playing(), 90.0)
	await until(func() -> bool: return not main.player.held and not Ui._quiet, 90.0)
	p = main.player
	await seconds(1.0)
	var here := p.global_position
	for what: String in ["resume", "map", "guide", "help", "settings", "picture"]:
		await _by_way_of_the_menu(what)
	if device != "mouse":
		await _by_their_own_keys()
	await _take_a_boon()
	Ui.ability("glide")
	await seconds(1.4)
	check("a gift is shown", Ui.gift.open)
	if device == "mouse":
		await click(Vector2(800, 500))
	else:
		await go("yes")
	await seconds(0.3)
	check("it closes, and nobody jumps", [Ui.gift.open, p.velocity.y < 0.5], [false, true])
	await until(func() -> bool: return Keys.playing(), 3.0)
	check("the traveller has stood still all the while", p.global_position.distance_to(here) < 0.6)
	await _menu()
	await _pick("leave", Ui.page.DOING, Ui.page._list)
	await until(func() -> bool: return _where() == "title" and not main.travelling)
	check("back to the title", [_where(), get_tree().paused], ["title", false])
	await seconds(1.0)
	title = Ui.page
	await _pick("new", title._doing, title._list)
	check("asks before it covers a journey", title._sure)
	await _pick("unsure", title._doing, title._list)
	check("no harm done", [title._sure, _where()], [false, "title"])
	await _pick("guide", title._doing, title._list)
	check("how to play, from the title", _where(), "title/guide")
	if device != "mouse":
		await tap("guide")
		await seconds(0.45)
		check("the wisp's key, which stands on it, does not close it", _where(), "title/guide")
	await _back()
	title = Ui.page
	check("and back", _where(), "title")
	await _pick("continue", title._doing, title._list)
	check("the journey goes on", await until(func() -> bool: return main.player != null and Keys.playing(), 30.0))
	await seconds(4.0)
	await _menu()
	var said: Array[String] = [""]
	for c in Ui.page.asked.get_connections():
		Ui.page.asked.disconnect(c.callable)
	Ui.page.asked.connect(func(what: String, _about: String) -> void: said[0] = what)
	await _pick("quit", Ui.page.DOING, Ui.page._list)
	check("quit", said[0], "quit")


func _where() -> String:
	return "/".join(Ui._stack)


func _pick(id: String, doing: Array, list: Choices) -> void:
	var i := doing.find(id)
	if device == "mouse":
		await click(middle(list.lines[i]))
	else:
		var n := 0
		while list.at != i and n < 12:
			await go("down")
			n += 1
		if list.at != i or not list.lines[i].chosen:
			check("one can see where one is, at " + id, false)
		await go("yes")
	await seconds(0.45)


func _back() -> void:
	if device == "mouse":
		var row: Control = Ui.page.leaf.get_children().filter(func(c: Node) -> bool: return c is HBoxContainer and c.position.y > 900)[0]
		await click(middle(row))
	else:
		await go("back")
	await seconds(0.45)


## With a mouse alone there is no way into the menu but to look at another window.
func _menu() -> void:
	if device == "mouse":
		_tell(NOTIFICATION_APPLICATION_FOCUS_OUT)
		await pictures(2)
		_tell(NOTIFICATION_APPLICATION_FOCUS_IN)
	else:
		await go("menu")
	await seconds(0.45)
	check("the menu", [_where(), get_tree().paused, Keys.playing()], ["menu", true, false])


func _by_way_of_the_menu(what: String) -> void:
	await _menu()
	await _pick(what, Ui.page.DOING, Ui.page._list)
	if what == "resume":
		check("goes on", _where(), "")
	else:
		check("menu, " + what, _where(), "menu/" + what)
		if what == "map":
			for nest: bool in [true, false]:
				if device == "mouse":
					await click(middle(Ui.page._tabs[1 if nest else 0]))
				else:
					await go("turn")
				await seconds(0.4)
				check("the nest of worlds" if nest else "the land", Ui.page._on_nest, nest)
		if what != "picture":
			await _back()
		else:
			if device != "mouse":
				await go("yes")
				await seconds(4.0)
			key(KEY_ESCAPE, true)
			await pictures(5)
			key(KEY_ESCAPE, false)
			await seconds(0.45)
		check("back to the menu", _where(), "menu")
		if device == "mouse":
			await click(middle(Ui.page._list.lines[0]))
		else:
			await go("back")
		await seconds(0.3)
		check("and out of it", _where(), "")
	await until(func() -> bool: return Keys.playing(), 3.0)
	await pictures(3)
	check("the last press does nothing else", Keys.playing() and p.velocity.y < 0.5 and not Ui.speech.busy())


func _by_their_own_keys() -> void:
	for action: String in ["map", "help", "picture"]:
		if Ui.hud.has_step():
			Ui.hud.skip_steps()
			await seconds(0.5)
		for open: bool in [true, false]:
			await tap(action)
			await seconds(0.45)
			check("%s, by its own key" % action if open else "closed by the same", _where(), action if open else "")
		await until(func() -> bool: return Keys.playing(), 3.0)


func _take_a_boon() -> void:
	Game.waiting = 1
	await seconds(0.3)
	if device == "mouse":
		await until(func() -> bool: return Ui.slips.open)      # they come by themselves to whoever stands still
	else:
		await tap("boon")
	if not check("three slips", Ui.slips.open):
		return
	var had := Game.boons.duplicate()
	await seconds(0.8)
	if device == "mouse":
		await click(middle(Ui.slips._slips[2]))
	else:
		await go("right")
		await go("yes")
	await seconds(0.2)
	check("one is taken", [Ui.slips.open, Game.boons != had, Game.waiting], [false, true, 0])
	check("the hands are back", await until(func() -> bool: return Keys.playing(), 2.0))
	check("and nobody jumps", p.velocity.y < 0.5)


## Every row of the settings changes something, and is put back.
func _settings() -> void:
	var page := Ui.page
	for i: int in page.ROWS.size():
		var id: String = page.ROWS[i][0]
		var steps: Array = page.ROWS[i][1]
		if steps == ["page"]:                              # leads to a page of its own
			if device == "mouse":
				await click(Vector2(page.leaf.position.x + 1190.0, page.leaf.position.y + page.TOP + i * page.STEP + 20.0))
			else:
				await go("right")
			check("settings, " + id, _where(), "title/settings/" + page.PAGES[id])
			await until(func() -> bool: return Updates.now != Updates.Now.ASKING, 40.0)
			Ui.page.back()
			await pictures(3)
			check("settings again", _where(), "title/settings")
			page = Ui.page
			check("on the same row", page._at, i)
			if device != "mouse":
				await go("down")
			continue
		var now := func() -> Variant: return Text.lang if id == "lang" else Save.prefs[id]
		var first: Variant = now.call()
		var seen := {}
		var y: float = page.leaf.position.y + page.TOP + i * page.STEP + 20.0
		for k in maxi(steps.size(), 3):
			if device != "mouse":
				await go("left" if k == 0 else "right")
			elif steps.is_empty():
				point(Vector2(page.leaf.position.x + 850.0, y))
				await pictures(2)
				press(true)
				await pictures(2)
				for x in 5:
					point(Vector2(page.leaf.position.x + 850.0 + x * 24.0 * (k + 1), y))
					await pictures(1)
				press(false)
				await pictures(2)
			else:
				await click(Vector2(page.leaf.position.x + 1190.0, y))
			seen[now.call()] = true
			get_tree().root.size = Vector2i(1600, 1000)      # a window on no screen has no size
		check("settings, %s: %s" % [id, seen.keys()], seen.size() > 1)
		if id == "lang":
			Text.set_lang(first)
		else:
			Save.prefs[id] = first
			Ui._on_pref(id)
		page._show()
		if device != "mouse":
			await go("down")
