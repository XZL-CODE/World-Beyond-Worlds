class_name Slips
extends Control
## A level's gift: three paper slips, one boon each, and one to take.

signal picked(id: String)

const BOX := Vector2(316, 600)
const GAP := 46.0

var open := false

var _offer: Array[String] = []
var _slips: Array[Control] = []
var _at := 1
var _ready_in := 0.0
var _veil: ColorRect
var _title: Words
var _why: Words                       ## what this is about, the first time


func _init() -> void:
	name = "Slips"
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false


func _ready() -> void:
	_veil = ColorRect.new()
	_veil.color = Color(Ink.INK, 0.5)
	_veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_veil)
	_title = Words.make("ui.boon.choose", 54, "brush", "paper")
	add_child(_title)
	_why = Words.make("ui.boon.why", 27, "text", "paper")
	_why.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_why)
	resized.connect(_lay)
	Keys.device_changed.connect(_on_device)


func offer(ids: Array[String]) -> String:
	open = true
	_offer = ids
	for s in _slips:
		s.queue_free()
	_slips.clear()
	for i in ids.size():
		var s := _slip(ids[i], str(i + 1))
		s.gui_input.connect(_on_input.bind(i))
		s.mouse_entered.connect(_point.bind(i))
		add_child(s)
		_slips.append(s)
	_at = mini(1, ids.size() - 1)
	_why.visible = Game.boons.is_empty()
	_ready_in = 0.55
	_lay()
	Ink.fade(self, true, 0.3)
	Sound.play("level")
	for i in _slips.size():
		var s := _slips[i]
		s.modulate.a = 0.0
		var t := s.create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		t.tween_property(s, "modulate:a", 1.0, 0.35).set_delay(0.08 * i)
		if not Ink.calm:
			var home := s.position.y
			s.position.y += 60.0
			t.tween_property(s, "position:y", home, 0.5).set_delay(0.08 * i)
	var id: String = await picked
	open = false
	Ink.fade(self, false, 0.4)
	return id


## The numbers are keys: a gamepad has none.
func _on_device(pad: bool) -> void:
	for s in _slips:
		s.get_node("cap").visible = not pad


func _lay() -> void:
	var wide := BOX.x * _slips.size() + GAP * (_slips.size() - 1)
	for i in _slips.size():
		_slips[i].position = Vector2((size.x - wide) * 0.5 + i * (BOX.x + GAP), (size.y - BOX.y) * 0.5 + 44)
	_title.reset_size()
	_title.position = Vector2((size.x - _title.get_combined_minimum_size().x) * 0.5, (size.y - BOX.y) * 0.5 - 68)
	_why.fit(size.x * 0.9).size.x = size.x
	_why.position = Vector2(0.0, (size.y + BOX.y) * 0.5 + 72)


func _slip(id: String, number: String) -> Control:
	var c := Control.new()
	c.size = BOX
	c.pivot_offset = BOX * 0.5
	c.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var sheet := Sheet.make(Vector4(0.25, 1, 0.25, 1), Ink.PAPER.darkened(0.015 * int(number)))
	sheet.cover(Rect2(Vector2.ZERO, BOX))
	c.add_child(sheet)
	var big := Words.make("ui.boon.%s.sign" % id, 190, "brush")
	var latin := Words.make("ui.boon.%s" % id, 30, "soft")
	var line := Words.make(World.winged("ui.boon.%s.line" % id), 24, "text", "ink", BOX.x - 60)
	for w: Words in [big, latin, line]:
		w.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		w.size.x = BOX.x - 60
		w.custom_minimum_size.x = BOX.x - 60
		w.position.x = 30
		c.add_child(w)
	big.label_settings.font_size = 190
	big.position.y = 20
	latin.position.y = 256
	line.position.y = 330
	var rule := Rule.make(70, 1.4, Ink.INK, true)
	rule.position = Vector2(BOX.x * 0.5 - 35, 310)
	c.add_child(rule)
	c.add_child(_numbers(id))
	var cap := KeyCap.make(number, 36, "keys")
	cap.name = "cap"
	cap.position = Vector2((BOX.x - cap.size.x) * 0.5, BOX.y - 64)
	cap.visible = not Keys.pad
	c.add_child(cap)
	var press := KeyCap.make("use", 36, "pad")
	press.name = "press"
	press.position = Vector2((BOX.x - press.size.x) * 0.5, BOX.y - 64)
	press.visible = false
	c.add_child(press)
	var mark := Control.new()
	mark.name = "mark"
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mark.modulate.a = 0.0
	mark.draw.connect(func() -> void:
		var f := Rect2(Vector2(13, 13), BOX - Vector2(26, 26))
		for k in 4:
			var q := [f.position, Vector2(f.end.x, f.position.y), f.end, Vector2(f.position.x, f.end.y)]
			Ink.line(mark, q[k], q[(k + 1) % 4], 2.0, Ink.SEAL, 0.3))
	c.add_child(mark)
	return c


## What it is now and what it would be, with a drawn arrow between.
func _numbers(id: String) -> Control:
	var now := _measure(id)
	Game.boons[id] = Game.boon(id) + 1
	var then := _measure(id)
	Game.boons[id] -= 1
	if Game.boons[id] == 0:
		Game.boons.erase(id)
	var form := "%d" if id == "flame" else ("%.2f" if id in ["leap", "wing"] else "%.1f")
	if form % now == form % then:
		form = "%.2f"                    # after many of a kind the steps are small
	var c := Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.position = Vector2(BOX.x * 0.5, 462)
	c.draw.connect(func() -> void:
		var f := Ink.face("strong")
		var s := Ink.size(33)
		var a := form % now
		var b := form % then
		var wa := f.get_string_size(a, HORIZONTAL_ALIGNMENT_LEFT, -1, s).x
		c.draw_string(f, Vector2(-34 - wa, 12), a, HORIZONTAL_ALIGNMENT_LEFT, -1, s, Color(Ink.INK, 0.5))
		c.draw_string(f, Vector2(34, 12), b, HORIZONTAL_ALIGNMENT_LEFT, -1, s, Ink.INK)
		Ink.line(c, Vector2(-19, 1), Vector2(18, 1), 1.8, Ink.INK)
		Ink.stroke(c, PackedVector2Array([Vector2(10, -6), Vector2(19, 1), Vector2(10, 8)]), 1.8, Ink.INK))
	var unit := Words.make(World.winged("ui.boon.%s.unit" % id), 22, "text", "faint", BOX.x - 60)
	unit.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	unit.position = Vector2(-(BOX.x - 60) * 0.5, 24)
	unit.low(BOX.y - 64 - 462 - 24)      # clear of the key below it
	c.add_child(unit)
	return c


func _measure(id: String) -> float:
	match id:
		"stride": return Game.run_speed()
		"wing": return Game.fly_speed() if Game.can("fly") else Game.sink_speed()
		"leap": return Game.jump_height()
		"flame": return Game.most_flame()
		"heart": return Game.pulse_reach()
	return Game.draw_reach()


func _process(delta: float) -> void:
	if not open:
		return
	_ready_in -= delta
	for i in _slips.size():
		var s := _slips[i]
		var on := i == _at
		s.scale = s.scale.lerp(Vector2.ONE * (1.035 if on and not Ink.calm else 1.0), 1.0 - exp(-delta * 12.0))
		s.get_node("press").visible = on and Keys.pad
		var m: Control = s.get_node("mark")
		m.modulate.a = move_toward(m.modulate.a, 1.0 if on else 0.0, delta * 6.0)


func _unhandled_key_input(e: InputEvent) -> void:
	if open and e is InputEventKey and e.pressed and not e.echo:
		var i: int = e.physical_keycode - KEY_1
		if i >= 0 and i < _slips.size():
			_at = i
			accept()


func move(by: Vector2i) -> void:
	if by.x != 0:
		Sound.play("ui_move")
		_at = posmod(_at + by.x, _slips.size())


func accept() -> void:
	if open and _ready_in <= 0.0:
		Sound.play("boon")
		picked.emit(_offer[_at])


func _point(i: int) -> void:
	_at = i


func _on_input(e: InputEvent, i: int) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		_at = i
		accept()
