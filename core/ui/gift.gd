class_name Gift
extends Control
## A new ability, in a quiet moment of its own: the picture goes pale, a large sign, one line, the key.

signal finished

## Which key each one lives on, and whether it is held.
const KEY_OF := {glide = "jump", leap2 = "jump", dash = "sprint", melt = "pulse", gale = "ability", fly = "jump"}

var open := false

var _pale: Sheet
var _box: Control
var _wait := 0.0


func _init() -> void:
	name = "Gift"
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false


func _ready() -> void:
	_pale = Sheet.make(Vector4.ZERO, Color(Ink.PAPER, 0.9))
	add_child(_pale)
	resized.connect(_lay)


func _lay() -> void:
	_pale.cover(Rect2(Vector2.ZERO, size))
	if _box:
		_box.position = size * 0.5


func give(id: String) -> void:
	while open:
		await finished
	open = true
	_wait = 1.1
	if _box:
		_box.queue_free()
	_box = Control.new()
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_box)
	var circle := Control.new()
	circle.set_meta("k", 0.0)
	circle.position = Vector2(0, -130)
	circle.draw.connect(func() -> void:
		# one round stroke, as with a wide brush
		var k: float = circle.get_meta("k")
		if k > 0.02:
			Ink.stroke(circle, Ink.oval(Vector2.ZERO, Vector2(196, 190), -1.9, -1.9 + 6.05 * k, 60), 11.0, Color(Ink.INK, 0.85), 0.75))
	_box.add_child(circle)
	var sign_word := _add("ui.ability.%s.sign" % id, 230, "brush", -268)
	var title := _add("ui.ability.%s" % id, 46, "strong", 112)
	var line := _add("ui.ability.%s.line" % id, 29, "text", 190)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	row.add_child(KeyCap.make(KEY_OF.get(id, "ability"), 46))
	row.add_child(Words.make("ui.ability.%s.key" % id, 25, "text", "faint"))
	_box.add_child(row)
	row.reset_size()
	row.position = Vector2(-row.get_combined_minimum_size().x * 0.5, 262)
	_lay()
	Ink.fade(self, true, 0.6)
	Sound.play("ability")
	var t := _box.create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	t.tween_method(func(k: float) -> void:
		circle.set_meta("k", k)
		circle.queue_redraw(), 0.0, 1.0, 1.1)
	var late := 0.25
	for w: Control in [sign_word, title, line, row]:
		w.modulate.a = 0.0
		t.parallel().tween_property(w, "modulate:a", 1.0, 0.6).set_delay(late)
		late += 0.3
	await finished
	Ink.fade(self, false, 0.6)


func _add(key: String, points: float, face: String, y: float) -> Words:
	var w := Words.make(key, points, face, "ink", 1100)
	w.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if points > 100:
		w.label_settings.font_size = int(points)
	w.position = Vector2(-550, y)
	_box.add_child(w)
	return w


func _process(delta: float) -> void:
	_wait -= delta


func move(_by: Vector2i) -> void:
	pass


func accept() -> void:
	if open and _wait <= 0.0:
		open = false
		finished.emit()
