class_name Hud
extends Control
## What is on the picture while playing: flame and Light, the goal, the prompt, step cards, toasts, names of places.

const EDGE := 52.0
const CARD := Vector2(430, 0)
const WASH := 0.44                   ## how dark the thin ink is that lies under words straight on the picture
const NAMED := 5.8                    ## seconds after which the name of a world is as good as gone again

signal steps_skipped

var marker: Marker
var chart: SmallMap
var unsaid: Array[Array] = []        ## short lines that came while nothing could be seen: [key, args]

var _flames: Array[float] = []
var _flame_box: Control
var _next_flame := 0.0
var _light: Control
var _level: Words
var _gained: Words
var _shown_light := 0.0
var _gain_sum := 0
var _awake := 0.0                    ## seconds the Light stays fully visible
var _boon: HBoxContainer

var _goal: Control
var _goal_text: Words
var _goal_under: Control
var _goal_far: Words
var _goal_key := ""
var _goal_args := {}
var _goal_next := []                 ## the goal that wants to take its place, and how often in a row it has asked
var _goal_asked := 0
var _metres := -1
var _goal_awake := 0.0
var _have := 0
var _most := 0

var _hint: HBoxContainer
var _hint_text: Words
var _hint_key := ""

var names: Control                   ## where the name of a place is written, see Ui
var _toasts: VBoxContainer
var _place: Control
var _naming: Tween                    ## the name of a world comes and goes

var _step: Control
var _step_id := ""
var _card := Vector2.ZERO              ## how large its paper is
var _next_steps: Array[Array] = []
var _tick := 0.0


func _init() -> void:
	name = "Hud"
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	marker = Marker.new()
	add_child(marker)
	add_child(Grip.new())
	chart = SmallMap.new()
	add_child(chart)
	_make_flame()
	_make_goal()
	_make_hint()
	_toasts = VBoxContainer.new()
	_toasts.add_theme_constant_override("separation", 12)
	_toasts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_toasts)
	Game.light_changed.connect(_on_light)
	Game.levelled.connect(_on_level)
	add_to_group("inked")
	resized.connect(_lay)
	Keys.device_changed.connect(func(_pad: bool) -> void: _lay.call_deferred())
	refresh()


func refresh() -> void:
	_level.say(Text.t("ui.level", {n = Game.level}))
	_light.queue_redraw()
	_metres = -1
	_lay.call_deferred()


func _lay() -> void:
	_goal_text.size.x = 620
	_goal_text.position = Vector2(-620, 0)
	_goal_under.position = Vector2(-620, _goal_text.get_combined_minimum_size().y + 6)
	_goal_under.queue_redraw()
	_goal.queue_redraw()
	Ink.rest(_goal, Vector2(size.x - EDGE, EDGE - 10))
	_place_hint()
	# in an upper corner the small map hangs below what is written there, and the short lines and cards begin below it
	chart.lay(size, EDGE - 12.0, Vector2(_boon.position.y + 54.0, _goal_foot() + 16.0))
	_toasts.position = Vector2(size.x - EDGE - 520, maxf(size.y * 0.3, _under_chart("tr")))
	_toasts.size = Vector2(520, 0)
	_lay_step()


## Where the goal and its lanterns end.
func _goal_foot() -> float:
	return _goal.position.y + _goal_under.position.y + 34.0


func _under_chart(corner: String) -> float:
	return chart.position.y + chart.size.y + 24.0 if SmallMap.wanted() and Save.prefs.small_map == corner else 0.0


func _process(delta: float) -> void:
	_burn(delta)
	_goal_awake = maxf(0.0, _goal_awake - delta)
	_toasts.process_mode = Node.PROCESS_MODE_PAUSABLE if is_visible_in_tree() else Node.PROCESS_MODE_DISABLED
	_goal_text.self_modulate.a = move_toward(_goal_text.self_modulate.a, 1.0 if _goal_awake > 0.0 else _rest(0.92), delta * 0.6)
	var far := int(marker.metres())
	if far != _metres:
		_metres = far
		_goal_far.say(Text.t("ui.metres", {n = far}) if far >= 0 else "")
		if _most > 0:
			_goal_under.queue_redraw()
	marker.words = _written()
	marker.aside = _aside()
	if _step and _tick > 0.0:
		_step.get_node("tick").queue_redraw()


## What stands along the top: flame and Light at the left, the goal at the right.
func _written() -> Array[Rect2]:
	var foot := _boon.position.y + _boon.size.y if _boon.visible else _light.position.y + _level.get_combined_minimum_size().y + 10.0
	var out: Array[Rect2] = [Rect2(EDGE, 0, 210, foot)]
	if _goal.visible:
		var wide := maxf(_goal_text.filled().size.x, 90.0 + mini(_most, 10) * 26.0)
		out.append(Rect2(size.x - EDGE - wide, 0, wide, _goal_foot()))
	return out


## What stands at the sides: the card of the first minutes at the left, short lines at the right.
func _aside() -> Array[Rect2]:
	var out: Array[Rect2] = []
	if _step:
		out.append(Rect2(_step.position, _card))
	if _toasts.get_child_count():
		out.append(Rect2(_toasts.position, _toasts.size))
	if chart.visible:
		out.append(Rect2(chart.position, chart.size))
	return out


## How strong words stay that nobody needs just now. Colours are blended as light: thin ink on white paper turns pale grey.
func _rest(k: float) -> float:
	return k if Ink.light == Ink.PAPER else 1.0


## ---- flame and Light, top left

func _make_flame() -> void:
	_flame_box = Control.new()
	_flame_box.position = Vector2(EDGE, EDGE - 8)
	_flame_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flame_box.draw.connect(_draw_flames)
	add_child(_flame_box)
	_light = Control.new()
	_light.position = Vector2(EDGE, EDGE + 40)
	_light.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_light.draw.connect(_draw_light)
	add_child(_light)
	_level = Words.make("", 25, "text", "paper")
	_light.add_child(_level)
	_gained = Words.make("", 25, "text", "paper")
	_gained.modulate.a = 0.0
	_light.add_child(_gained)
	_boon = HBoxContainer.new()
	_boon.add_theme_constant_override("separation", 12)
	_boon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_boon.add_child(KeyCap.make("boon", 34))
	_boon.add_child(Words.make("ui.boon.waiting", 26, "text", "paper"))
	_boon.position = Vector2(EDGE, EDGE + 96)
	_boon.draw.connect(func() -> void: Ink.wash(_boon, Rect2(Vector2.ZERO, _boon.size), WASH))
	_boon.visible = false
	add_child(_boon)
	_shown_light = _filled()


func _filled() -> float:
	return clampf(Game.light / float(Game.need()), 0.0, 1.0)


func _burn(delta: float) -> void:
	var most := Game.most_flame()
	while _flames.size() < most:
		_flames.append(1.0 if _flames.size() < Game.flame else 0.0)
	_flames.resize(most)
	for i in most:
		# one after another, so a loss can be seen
		var to := 1.0 if i < Game.flame else 0.0
		if i == 0 or to < 0.5 and (i == most - 1 or _flames[i + 1] < 0.4) or to > 0.5 and _flames[i - 1] > 0.6:
			_flames[i] = move_toward(_flames[i], to, delta * (3.2 if to > 0.5 else 2.0))
	# redrawn by hand, so to speak: a dozen pictures a second
	_next_flame -= delta
	if _next_flame <= 0.0:
		_next_flame = 0.08
		_flame_box.queue_redraw()
	if _shown_light != _filled():
		_shown_light = lerpf(_shown_light, _filled(), 1.0 - exp(-delta * 5.0))
		if absf(_shown_light - _filled()) < 0.002:
			_shown_light = _filled()
		_light.queue_redraw()
	_awake = maxf(0.0, _awake - delta)
	_light.modulate.a = move_toward(_light.modulate.a, 1.0 if _awake > 0.0 or _boon.visible else _rest(0.72), delta * 1.2)


func _draw_flames() -> void:
	var t := Time.get_ticks_msec() * 0.001
	var step := minf(27.0, 760.0 / maxf(_flames.size(), 1.0))      # after many rounds they stand closer, clear of the goal
	for i in _flames.size():
		var sway := 0.0 if Ink.calm else sin(t * 2.3 + i * 1.7) * 0.5 + sin(t * 5.1 + i * 2.9) * 0.22
		Ink.flame(_flame_box, Vector2(11 + i * step, 32), 30.0, _flames[i], sway)


func _draw_light() -> void:
	var y := _level.get_combined_minimum_size().y + 6.0
	var wide := 168.0
	Ink.wash(_light, Rect2(0, 0, wide * 0.8, y), WASH * 0.8, 26.0)
	Ink.line(_light, Vector2(0, y), Vector2(wide, y), 6.0, Color(Ink.dark, 0.2))
	Ink.line(_light, Vector2(0, y), Vector2(wide, y), 1.2, Color(Ink.light, 0.6))
	if _shown_light > 0.005:
		Ink.line(_light, Vector2(0, y), Vector2(wide * _shown_light, y), 3.6, Ink.light, 0.35)


func _on_light(amount: int, _at: Vector3) -> void:
	_gain_sum = amount + (_gain_sum if _gained.modulate.a > 0.05 else 0)
	_awake = 5.0
	_gained.say("+%d" % _gain_sum)
	_gained.position = Vector2(182, _level.get_combined_minimum_size().y * 0.5 + 2)
	_gained.modulate.a = 1.0
	var t := _light.create_tween()
	if _gained.has_meta("t") and _gained.get_meta("t"):
		(_gained.get_meta("t") as Tween).kill()
	_gained.set_meta("t", t)
	t.tween_interval(1.4)
	t.tween_property(_gained, "modulate:a", 0.0, 0.8)


func _on_level(_n: int) -> void:
	_shown_light = 0.0
	_awake = 8.0
	refresh()


## The small mark that a boon waits to be chosen.
func boon_mark(on: bool) -> void:
	if on != (_boon.visible and _boon.get_meta("on", false)):
		_boon.set_meta("on", on)
		Ink.fade(_boon, on, 0.5, Vector2(-14, 0))


## ---- the goal, top right

func _make_goal() -> void:
	_goal = Control.new()
	_goal.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_goal.visible = false
	_goal.draw.connect(_wash_goal)
	add_child(_goal)
	_goal_text = Words.make("", 29, "text", "paper", 620)
	_goal_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_goal.add_child(_goal_text)
	_goal_under = Control.new()
	_goal_under.size = Vector2(620, 40)
	_goal_under.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_goal_under.draw.connect(_draw_goal)
	_goal.add_child(_goal_under)
	_goal_far = Words.make("", 24, "text", "paper", 620)
	_goal_far.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_goal_under.add_child(_goal_far)


## A new one has to ask three times in a row, which takes half a second: on the edge of two places the goal may turn over many times,
## and nobody could read that.
func goal(key: String, at: Vector3, have: int, most: int, args := {}) -> void:
	var same := key == _goal_key and args == _goal_args
	if not same and key != "" and _goal_key != "":
		_goal_asked = _goal_asked + 1 if [key, args] == _goal_next else 1
		_goal_next = [key, args]
		if _goal_asked < 3:
			return
	_goal_next = []
	marker.aim(at if key != "" else Vector3.INF, key + str(args))
	if same and have == _have and most == _most:
		return
	var fresh := not same
	_goal_awake = 7.0
	_have = have
	_most = most
	_goal_key = key
	_goal_args = args
	if key == "":
		Ink.fade(_goal, false, 0.5)
		return
	if fresh and _goal.visible:
		await Ink.fade(_goal, false, 0.3).finished
	_goal_text.args = _goal_args
	_goal_text.key = _goal_key
	_goal_text.self_modulate.a = 1.0
	_lay()
	if _goal_key != "" and not _goal.visible:
		Ink.fade(_goal, true, 0.5, Vector2(18, 0))


func _wash_goal() -> void:
	var box := _goal_text.filled()
	box.position.x -= 620.0
	box.size.y += 38.0          # the line with the way still to go
	Ink.wash(_goal, box, WASH * 1.4)      # over white clouds, too, one has to read at a glance where to go


func _draw_goal() -> void:
	var right := 620.0 - 4.0
	var gap := 0.0
	if _goal_far.text != "":
		gap = _goal_far.label_settings.font.get_string_size(_goal_far.text, HORIZONTAL_ALIGNMENT_LEFT, -1, _goal_far.label_settings.font_size).x + 20.0
	if _most <= 0:
		return
	if _most > 10:
		var s := "%d / %d" % [_have, _most]
		var f := _goal_far.label_settings
		var w := f.font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, f.font_size).x
		Ink.lantern(_goal_under, Vector2(right - gap - w - 18, 19), 9.0, 1.0, Ink.light)
		_goal_under.draw_string_outline(f.font, Vector2(right - gap - w, 25), s, HORIZONTAL_ALIGNMENT_LEFT, -1, f.font_size, 5, Color(Ink.dark, 0.25))
		_goal_under.draw_string(f.font, Vector2(right - gap - w, 25), s, HORIZONTAL_ALIGNMENT_LEFT, -1, f.font_size, Ink.light)
		return
	for i in _most:
		var c := Vector2(right - gap - 10 - (_most - 1 - i) * 26.0, 19)
		Ink.disc(_goal_under, c, 12.0, Color(Ink.dark, 0.14))
		Ink.lantern(_goal_under, c, 9.0, 1.0 if i < _have else 0.0, Ink.light)


## ---- the prompt, lower middle

func _make_hint() -> void:
	_hint = HBoxContainer.new()
	_hint.add_theme_constant_override("separation", 14)
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint.visible = false
	_hint.add_child(KeyCap.make("use", 42))
	_hint_text = Words.make("", 29, "text", "paper")
	_hint.add_child(_hint_text)
	_hint.draw.connect(func() -> void: Ink.wash(_hint, Rect2(Vector2.ZERO, _hint.size), WASH))
	add_child(_hint)


func hint(key: String) -> void:
	if key == _hint_key:
		return
	_hint_key = key
	if key == "":
		Ink.fade(_hint, false, 0.2)
		return
	_hint_text.key = key
	_place_hint()
	Ink.fade(_hint, true, 0.25, Vector2(0, 10))


func _place_hint() -> void:
	_hint.reset_size()
	Ink.rest(_hint, Vector2((size.x - _hint.get_combined_minimum_size().x) * 0.5, size.y * 0.765))


## ---- a short line at the side

func toast(key: String, args: Dictionary) -> void:
	var row := Control.new()
	var w := Words.make(key, 27, "text", "paper", 480)
	w.args = args
	w.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(w)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fit := func() -> void: row.custom_minimum_size = Vector2(520, w.get_combined_minimum_size().y)
	w.minimum_size_changed.connect(fit)
	fit.call()
	row.draw.connect(func() -> void:
		Ink.wash(row, w.filled(), WASH)
		Ink.fill(row, Ink.diamond(Vector2(508, w.get_line_height() * 0.5), 5.0), Ink.SEAL))
	row.modulate.a = 0.0
	_toasts.add_child(row)
	while _toasts.get_child_count() > 3:
		_toasts.get_child(0).free()
	_tell(row)


## The line comes, stays until it can have been read, and goes. While the name of a world stands there it waits, and one that is on its way
## when such a name comes begins anew after it: the last letters of a long one reach over to here.
func _tell(row: Control) -> void:
	var w: Words = row.get_child(0)
	if row.has_meta("tween"):
		(row.get_meta("tween") as Tween).kill()
	var t := row.create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	row.set_meta("tween", t)
	if _naming and _naming.is_valid():
		t.tween_property(row, "modulate:a", 0.0, 0.2)
		t.tween_interval(maxf(0.01, NAMED - 0.2 - _naming.get_total_elapsed_time()))
	t.tween_property(row, "modulate:a", 1.0, 0.35)
	t.parallel().tween_property(w, "position:x", 0.0, 0.35).from(0.0 if Ink.calm else 24.0)
	t.tween_interval(3.2 + w.text.length() * (0.09 if Text.lang == "zh" else 0.035))
	t.tween_property(row, "modulate:a", 0.0, 0.6)
	t.tween_callback(row.queue_free)


## ---- the name of a place

func place(key: String, under: String) -> void:
	if _place:
		_place.queue_free()
	_place = Control.new()
	_place.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place.process_mode = Node.PROCESS_MODE_PAUSABLE
	names.add_child(_place)
	var big := key.begins_with("story.")
	var w := Words.make(key, 128 if big else 76, "brush", "paper").fit(size.x * 0.8)
	w.size = w.get_combined_minimum_size()
	w.position = Vector2(-w.size.x * 0.5, 0)
	_place.add_child(w)
	var rule := Rule.make(maxf(w.size.x * 0.9, 260.0), 1.8, Ink.PAPER, true)
	rule.position = Vector2(-rule.size.x * 0.5, w.size.y + 6)
	rule.drawn = 0.0
	_place.add_child(rule)
	var small := Words.make(under, 25, "soft", "paper")
	var n := Game.WORLDS.find(key.trim_prefix("story.")) if big else -1
	if under == "" and n >= 0:
		small.key = "ui.nest." + Ink.NUMERALS[n]
	_place.add_child(small)
	small.size = small.get_combined_minimum_size()
	small.position = Vector2(-small.size.x * 0.5, w.size.y + 22)
	var around := Rect2(-w.size.x * 0.5, 0, w.size.x, w.size.y + 46.0)
	_place.draw.connect(func() -> void: Ink.wash(_place, around, WASH * 0.8, 60.0))
	_place.position = Vector2(size.x * 0.5, size.y * (0.2 if big else 0.17))
	_place.modulate.a = 0.0
	small.modulate.a = 0.0
	var home := _place.position.y
	if not Ink.calm:
		_place.position.y += 14.0
	var t := _place.create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	t.tween_property(_place, "modulate:a", 1.0, 0.9)
	t.parallel().tween_property(_place, "position:y", home, 1.2)
	t.parallel().tween_property(rule, "drawn", 1.0, 1.1).set_delay(0.3)
	t.parallel().tween_property(small, "modulate:a", 1.0, 0.8).set_delay(0.8)
	t.tween_interval(3.0 if big else 2.0 + small.text.length() * (0.10 if Text.lang == "zh" else 0.035))     # until the line below it can have been read, too
	t.tween_property(_place, "modulate:a", 0.0, 1.2)
	t.tween_callback(_place.queue_free)
	_naming = t if big else null
	if big:
		for row: Control in _toasts.get_children():
			_tell(row)


## ---- step cards, left

func step(id: String, action: String, key: String) -> void:
	if Game.steps.has("all") or id == _step_id:
		return
	if _step:
		if not _next_steps.any(func(s: Array) -> bool: return s[0] == id):
			_next_steps.append([id, action, key])
		return
	_step_id = id
	_tick = 0.0
	_step = Control.new()
	_step.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var cap := KeyCap.make(action, 46)
	cap.name = "cap"
	var line := Words.make(key, 28, "text", "ink", 230.0)
	line.name = "line"
	line.minimum_size_changed.connect(func() -> void: _lay_step.call_deferred())     # it is only known later how many lines it takes
	var skip := HBoxContainer.new()
	skip.name = "skip"
	skip.add_theme_constant_override("separation", 8)
	skip.add_child(KeyCap.make("help", 28))
	skip.add_child(Words.make("ui.step.skip", 21, "text", "faint"))
	skip.mouse_filter = Control.MOUSE_FILTER_STOP
	skip.gui_input.connect(func(e: InputEvent) -> void: if e is InputEventMouseButton and e.pressed: skip_steps())
	var sheet := Sheet.make(Vector4(0.6, 1, 1, 1))
	sheet.name = "sheet"
	_step.add_child(sheet)
	_step.add_child(cap)
	_step.add_child(line)
	_step.add_child(skip)
	var tick := Control.new()
	tick.name = "tick"
	tick.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tick.draw.connect(_draw_tick.bind(tick))
	_step.add_child(tick)
	add_child(_step)
	_step.visible = false
	_lay_step()
	Ink.fade(_step, true, 0.45, Vector2(-40, 0))


## Again whenever the language, the size of the text or the device changes.
func _lay_step() -> void:
	if _step == null:
		return
	var cap: KeyCap = _step.get_node("cap")
	var line: Words = _step.get_node("line")
	var wide := clampf(Words.width(line.key, 28) + 4.0, 230.0 * Ink.text_size, 380.0 * Ink.text_size)
	line.room = wide
	line.even()
	wide = clampf(line.widest() + 4.0, 230.0 * Ink.text_size, wide)
	line.custom_minimum_size.x = wide
	line.size = Vector2(wide, 0)
	var x := 34.0 + maxf(cap.size.x, 58.0) + 22.0
	var tall := maxf(line.get_combined_minimum_size().y, cap.size.y)
	cap.position = Vector2(34.0 + (maxf(cap.size.x, 58.0) - cap.size.x) * 0.5, 28 + (tall - cap.size.y) * 0.5)
	line.position = Vector2(x, 28 + (tall - line.get_combined_minimum_size().y) * 0.5)
	_step.get_node("skip").position = Vector2(x, 28 + tall + 12)
	var box := Vector2(x + wide + 40, 28 + tall + 12 + 36 + 16)
	_card = box
	(_step.get_node("sheet") as Sheet).cover(Rect2(Vector2.ZERO, box))
	_step.get_node("tick").position = Vector2(box.x - 62, box.y - 58)
	Ink.rest(_step, Vector2(EDGE - 18, maxf(size.y * 0.44 if Save.prefs.small_map != "bl" else minf(size.y * 0.44, chart.position.y - _card.y - 16.0), _under_chart("tl"))))


func step_done(id: String) -> void:
	_next_steps = _next_steps.filter(func(s: Array) -> bool: return s[0] != id)
	if id != _step_id or _step == null or _tick > 0.0:
		return
	var card := _step
	var t := create_tween()
	t.tween_property(self, "_tick", 1.0, 0.4)
	t.tween_interval(0.55)
	await t.finished
	if _step == null or card != _step:
		return
	_leave_step()
	if _next_steps.size():
		await get_tree().create_timer(0.3).timeout
		if _next_steps.size() and _step == null:
			var n: Array = _next_steps.pop_front()
			step(n[0], n[1], n[2])


func has_step() -> bool:
	return _step != null


func skip_steps() -> void:
	Game.steps["all"] = true
	_next_steps.clear()
	if _step:
		_leave_step()
	steps_skipped.emit()


## The world all this was about is gone.
func forget() -> void:
	_next_steps.clear()
	if _step:
		_leave_step()
	goal("", Vector3.INF, 0, 0)
	unsaid.clear()
	for t in _toasts.get_children():
		t.queue_free()
	if _place:
		_place.queue_free()


func _leave_step() -> void:
	var card := _step
	_step = null
	_step_id = ""
	_tick = 0.0
	Ink.fade(card, false, 0.4, Vector2(-40, 0)).finished.connect(card.queue_free)


func _draw_tick(on: Control) -> void:
	var pts := Ink.curve([Vector2(0, 14), Vector2(6, 19), Vector2(13, 27), Vector2(22, 12), Vector2(40, -8)], 8)
	var n := int(pts.size() * _tick)
	if n > 1:
		Ink.stroke(on, pts.slice(0, n), 5.6, Ink.SEAL, 0.85)
