extends Node
## Autoload "Keys". What the player presses. Defines every action, so nothing has to be set up in the editor.
## Play code asks Keys.move(), Keys.look(), Keys.hit("jump"); all of them are silent while a menu or a talk holds the pointer, and until
## a world is there to be seen.

signal device_changed(pad: bool)
signal pointer_changed(free: bool)
signal pad_lost                       ## the gamepad in use has gone

const ACTIONS := {
	left = [KEY_A], right = [KEY_D], forward = [KEY_W], back = [KEY_S],
	look_left = [KEY_LEFT], look_right = [KEY_RIGHT], look_up = [KEY_UP], look_down = [KEY_DOWN],
	jump = [KEY_SPACE], sprint = [KEY_SHIFT], use = [KEY_E], pulse = [KEY_F], ability = [KEY_R],
	guide = [KEY_Q], map = [KEY_M, KEY_TAB], help = [KEY_H], menu = [KEY_ESCAPE], boon = [KEY_B], picture = [KEY_P],
}
const PAD := {
	jump = JOY_BUTTON_A, use = JOY_BUTTON_X, pulse = JOY_BUTTON_RIGHT_SHOULDER, sprint = JOY_BUTTON_LEFT_SHOULDER, ability = JOY_BUTTON_Y,
	guide = JOY_BUTTON_DPAD_UP, map = JOY_BUTTON_BACK, menu = JOY_BUTTON_START, help = JOY_BUTTON_DPAD_DOWN,
	boon = JOY_BUTTON_B, picture = JOY_BUTTON_DPAD_LEFT,
}
const CAPS := {
	jump = ["空格", "Space"], sprint = ["Shift", "Shift"], use = ["E", "E"], pulse = ["F", "F"], ability = ["R", "R"], guide = ["Q", "Q"],
	map = ["M", "M"], help = ["H", "H"], menu = ["Esc", "Esc"], boon = ["B", "B"], picture = ["P", "P"],
	move = ["W A S D", "W A S D"], look = ["鼠标", "Mouse"],
}
const PAD_CAPS := {
	jump = "A", sprint = "LB", use = "X", pulse = "RB", ability = "Y", guide = "↑", map = "⧉", help = "↓", menu = "≡", move = "L", look = "R",
	boon = "B", picture = "←",
}

var pad := false
var joy := 0                          ## the gamepad in use: one that is plugged in again may come back with another number
var sensitivity := 1.0
var invert := false
var bot := false                      ## a test is playing: bot_move and bot_look are used instead of hands
var bot_move := Vector2.ZERO
var bot_look := Vector2.ZERO
var numb := false                     ## the hands count for nothing, though no page is open: blank paper still lies over the world

var _motion := Vector2.ZERO
var _holders: Array[Object] = []
var _order := Vector2i(-1, -1)        ## the picture and the step that would see a key which came with Cmd
var _nudge := 0.0                     ## how far the mouse has gone since the gamepad was last touched


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a: String in ACTIONS:
		if not InputMap.has_action(a):
			InputMap.add_action(a, 0.3)
		for k: Key in ACTIONS[a]:
			var e := InputEventKey.new()
			e.physical_keycode = k
			InputMap.action_add_event(a, e)
		if PAD.has(a):
			var b := InputEventJoypadButton.new()
			b.button_index = PAD[a]
			b.device = -1
			InputMap.action_add_event(a, b)
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	InputMap.action_add_event("pulse", click)
	var cancel := InputEventJoypadButton.new()
	cancel.button_index = JOY_BUTTON_B
	cancel.device = -1
	InputMap.action_add_event("ui_cancel", cancel)     # the engine itself only knows Escape
	Input.joy_connection_changed.connect(_on_joy)


func _input(e: InputEvent) -> void:
	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		# in points of the screen: a small window must not turn faster than a large one
		_motion += e.screen_relative / DisplayServer.screen_get_max_scale()
	if e is InputEventKey and e.pressed and not e.echo and e.meta_pressed:
		_leave_to_system(e)
		return
	var now := pad
	if e is InputEventJoypadButton or (e is InputEventJoypadMotion and absf(e.axis_value) > 0.4):
		now = true
		joy = e.device
		_nudge = 0.0
	elif e is InputEventKey or e is InputEventMouseButton:
		now = false
	elif e is InputEventMouseMotion and pad:
		# a hand on the mouse, not a knock against the table; the jump when the pointer is caught counts for little
		_nudge += minf(e.screen_relative.length() / DisplayServer.screen_get_max_scale(), 10.0)
		now = _nudge < 60.0
	if now != pad:
		pad = now
		device_changed.emit(pad)


## Cmd with a letter speaks to the system (hide, minimise, quit), not to the traveller. Ctrl does not: many hold it to crouch, and
## have to be able to walk. The engine shows a key to the picture it came in, but to the step after it.
func _leave_to_system(e: InputEventKey) -> void:
	_order = Vector2i(Engine.get_process_frames(), Engine.get_physics_frames() + 1)
	for a in InputMap.get_actions():
		if e.is_action(a):
			Input.action_release(a)
	get_viewport().set_input_as_handled()


func _on_joy(device: int, there: bool) -> void:
	if there or device != joy or not pad:
		return
	drop()
	pad = false
	device_changed.emit(pad)
	pad_lost.emit()


## Whatever is held counts as let go. A gamepad that goes away takes its pressed buttons with it, another window the keys: nobody
## would ever let go of them here.
func drop() -> void:
	for a in InputMap.get_actions():
		Input.action_release(a)


## While anything holds the pointer the mouse is free and the traveller stands still.
func hold_pointer(who: Object, on: bool) -> void:
	_holders = _holders.filter(func(o: Object) -> bool: return is_instance_valid(o) and o != who)
	if on:
		_holders.append(who)
	var free := not _holders.is_empty()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if free or bot or Ui.elsewhere else Input.MOUSE_MODE_CAPTURED
	_motion = Vector2.ZERO
	pointer_changed.emit(free)


func pointer_held() -> bool:
	return not _holders.is_empty()


func playing() -> bool:
	return _holders.is_empty() and not numb


## Where the hands want to go: x to the right, y forward, never longer than 1. anyway: also while a page is open.
func move(anyway := false) -> Vector2:
	if bot:
		return bot_move
	if not playing() and not anyway:
		return Vector2.ZERO
	var v := Input.get_vector("left", "right", "back", "forward")
	var s := Vector2(Input.get_joy_axis(joy, JOY_AXIS_LEFT_X), -Input.get_joy_axis(joy, JOY_AXIS_LEFT_Y))
	if s.length() > 0.18 and s.length() > v.length():
		v = s * (s.length() - 0.18) / 0.82 / s.length()
	return v.limit_length(1.0)


## How far to turn since the last call, in radians: x to the right, y up. Call once a frame. anyway: also while a page is open.
func look(delta: float, anyway := false) -> Vector2:
	if bot:
		var b := bot_look
		bot_look = Vector2.ZERO
		return b
	var v := Vector2(_motion.x, -_motion.y) * 0.0024
	_motion = Vector2.ZERO
	if not playing() and not anyway:
		return Vector2.ZERO
	v += Input.get_vector("look_left", "look_right", "look_down", "look_up") * 2.2 * delta
	var s := Vector2(Input.get_joy_axis(joy, JOY_AXIS_RIGHT_X), -Input.get_joy_axis(joy, JOY_AXIS_RIGHT_Y))
	if s.length() > 0.15:
		v += s * s.length() * 2.8 * delta
	v *= sensitivity
	if invert:
		v.y = -v.y
	return v


func hit(action: String) -> bool:
	return playing() and struck(action)


## The same whoever has the keys, for pages and talks.
func struck(action: String) -> bool:
	if (Engine.get_physics_frames() == _order.y) if Engine.is_in_physics_frame() else (Engine.get_process_frames() == _order.x):
		return false
	return Input.is_action_just_pressed(action)


func let_go(action: String) -> bool:
	return playing() and Input.is_action_just_released(action)


func down(action: String) -> bool:
	return playing() and Input.is_action_pressed(action)


## What stands on the key or button for an action, on the device in use: for sentences, where an arrow is said in words.
func cap(action: String) -> String:
	if not pad:
		return key_cap(action)
	return Text.t("ui.pad." + action) if Text.has("ui.pad." + action) else PAD_CAPS.get(action, "?")


## The same for the keyboard, whatever is in use. Keys are known by their place; what is printed there differs from country to country,
## and may be a comma. Where it is no Latin sign at all, the Latin letter is printed beside it.
func key_cap(action: String) -> String:
	var c: String = CAPS[action][0 if Text.lang == "zh" else 1] if CAPS.has(action) else action
	if DisplayServer.get_name() == "headless":
		return c
	var out: PackedStringArray = []
	for one in c.split(" "):
		if one.length() == 1 and one >= "A" and one <= "Z":
			var printed := DisplayServer.keyboard_get_label_from_physical(OS.find_keycode_from_string(one))
			one = String.chr(printed) if printed > 32 and printed < 127 else one
		out.append(one)
	return " ".join(out)
