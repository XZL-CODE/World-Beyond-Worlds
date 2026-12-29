class_name Speech
extends Control
## Conversations on a torn strip of paper at the foot of the picture, and the answers one can give.

signal finished
signal answered(index: int)
signal _go_on

const WIDE := 1120.0

var open := false                    ## a line waits for the traveller
var asking := false

var _strip: Control
var _sheet: Sheet
var _name: Words
var _line: Words
var _more: Control
var _slip: Control
var _slip_sheet: Sheet
var _answers: Choices
var _typed := 0.0
var _letters := 0
var _held := 0.0
var _voice := 0.0
var _turn := 0                        ## counts what was broken off, see drop()


func _init() -> void:
	name = "Speech"
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	_strip = Control.new()
	_strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_strip.visible = false
	add_child(_strip)
	_sheet = Sheet.make()
	_strip.add_child(_sheet)
	_name = Words.make("", 26, "strong")
	_strip.add_child(_name)
	_line = Words.make("", 31, "text", "ink", WIDE - 150)
	_line.visible_characters_behavior = TextServer.VC_CHARS_AFTER_SHAPING
	_strip.add_child(_line)
	_more = Control.new()
	_more.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_more.draw.connect(_draw_more)
	_strip.add_child(_more)
	_slip = Control.new()
	_slip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_slip.visible = false
	add_child(_slip)
	_slip_sheet = Sheet.make()
	_slip.add_child(_slip_sheet)
	_answers = Choices.new(10)
	_answers.position = Vector2(26, 24)
	_answers.picked.connect(_on_answer)
	_answers.minimum_size_changed.connect(func() -> void: if _slip.visible: _lay_answers())     # other words, another size
	_slip.add_child(_answers)
	add_to_group("inked")
	resized.connect(refresh)


func busy() -> bool:
	return open or asking


func refresh() -> void:
	if _strip.visible:
		_read_anew.call_deferred()


## The line may have other words now, and more or fewer of them.
func _read_anew() -> void:
	var read := _typed >= _letters
	_letters = _line.get_total_character_count()
	if read:
		_typed = _letters
	_lay()


func talk(who: Node3D, keys: Array[String]) -> void:
	var mine := _turn
	while open:
		await finished
	if keys.is_empty() or mine != _turn:
		return
	open = true
	var called := ""
	if who and "id" in who and "world" in who and who.world:
		called = "%s.%s.name" % [who.world.id, who.id]
	_name.key = called if Text.has(called) else ""
	_name.text = Text.t(called) if Text.has(called) else ""
	for k in keys:
		_line.key = k
		_letters = _line.get_total_character_count()
		_typed = 0.0
		_line.visible_characters = 0
		_lay()
		if not _strip.visible or _strip.modulate.a < 0.99:
			Ink.fade(_strip, true, 0.3, Vector2(0, 26))
		await _go_on
		if mine != _turn:
			return
	open = false
	finished.emit()
	_leave_soon()


func choose(keys: Array[String]) -> int:
	if keys.is_empty():
		return 0
	var mine := _turn
	asking = true
	_answers.clear()
	for k in keys:
		_answers.add(k, 28, "ink", 560 if Text.t(k).length() > (18 if Text.lang == "zh" else 42) else 0)
	_line.visible_characters = -1
	await get_tree().process_frame
	await get_tree().process_frame
	if mine != _turn:
		return 0
	_lay_answers()
	Ink.fade(_slip, true, 0.25, Vector2(20, 0))
	var i: int = await answered
	if mine != _turn:
		return i
	asking = false
	Ink.fade(_slip, false, 0.2)
	_leave_soon()
	return i


## Breaks off whatever is being said: the world of those who said it is gone.
func drop() -> void:
	_turn += 1
	open = false
	asking = false
	_strip.hide()
	_slip.hide()
	finished.emit()
	_go_on.emit()
	answered.emit(0)


## The strip stays when more is said at once.
func _leave_soon() -> void:
	await get_tree().create_timer(0.09).timeout
	if not busy() and _strip.visible:
		Ink.fade(_strip, false, 0.25, Vector2(0, 26))


func move(by: Vector2i) -> void:
	if asking and by.y != 0:
		_answers.move(by.y)


func accept() -> void:
	if asking:
		_answers.accept()
	elif open:
		press()


## Shows the whole line, or goes to the next.
func press() -> void:
	if _typed < _letters:
		_typed = _letters
		_line.visible_characters = -1
	elif _strip.modulate.a > 0.5:
		_go_on.emit()


func _on_answer(i: int) -> void:
	if asking and _slip.modulate.a > 0.5:
		answered.emit(i)


func _process(delta: float) -> void:
	_more.queue_redraw()
	if not open or not visible:
		_held = 0.0
		return
	var down := Input.is_action_pressed("use") or Input.is_action_pressed("jump") or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	_held = _held + delta if down else 0.0
	if _held > 0.45:
		_held -= 0.09
		press()
	if _typed < _letters:
		_typed = minf(_letters, _typed + delta * (26.0 if Text.lang == "zh" else 58.0))
		_line.visible_characters = int(_typed) if _typed < _letters else -1
		_voice -= delta
		if _voice <= 0.0:
			_voice = 0.105
			Sound.play("talk", Vector3.INF, -8.0, randf_range(0.95, 1.05))


func _lay() -> void:
	var above := _name.get_combined_minimum_size().y + 8.0 if _name.text != "" else 0.0
	_line.reset_size()
	var tall := above + maxf(_line.get_combined_minimum_size().y, Ink.size(31) * 2.6)
	_name.position = Vector2(72, 28)
	_line.position = Vector2(72, 28 + above)
	var box := Vector2(WIDE, tall + 62)
	_sheet.cover(Rect2(Vector2.ZERO, box))
	_more.position = Vector2(WIDE - 58, box.y - 40)
	Ink.rest(_strip, Vector2((size.x - WIDE) * 0.5, size.y - box.y - 44))
	if _slip.visible:
		_lay_answers()


func _lay_answers() -> void:
	_answers.reset_size()
	var box := _answers.get_combined_minimum_size() + Vector2(64, 52)
	_slip_sheet.cover(Rect2(Vector2.ZERO, box))
	var bottom: float = _strip.get_meta("home", Vector2(0, size.y * 0.75)).y if _strip.visible else size.y * 0.78
	Ink.rest(_slip, Vector2((size.x + WIDE) * 0.5 - box.x + 30, bottom - box.y - 6))


func _draw_more() -> void:
	if not open or _typed < _letters:
		return
	var y := 0.0 if Ink.calm else sin(Time.get_ticks_msec() * 0.004) * 3.0
	Ink.fill(_more, PackedVector2Array([Vector2(-9, y - 5), Vector2(9, y - 5), Vector2(0, y + 7)]), Ink.SEAL)
