extends Page
## The first page: the living world behind, the name of the book, and where to begin.

const FOV := 46.0

var _list: Choices
var _doing: Array[String] = []
var _sure := false
var _note: Words
var _name: Control
var _cam: Camera3D
var _time := 0.0
var _dark := 1.0                      ## 1 while the world behind is still blank paper


func _init() -> void:
	super()
	name = "Title"
	add_to_group("inked")


func _ready() -> void:
	_name = Control.new()
	_name.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_name.draw.connect(_draw_name)
	add_child(_name)
	_list = Choices.new(12)
	add_child(_list)
	_list.picked.connect(_on_pick)
	_note = Words.make("", 22, "text", "paper", 460)
	add_child(_note)
	resized.connect(_lay)
	Updates.changed.connect(_on_update)
	_fill()


func _fill() -> void:
	_list.clear()
	_doing = ["new", "guide", "lang", "settings", "quit"]
	if Save.has_journey():
		_doing.push_front("continue")
	if Updates.found:
		_doing.insert(_doing.size() - 1, "update")
	if _sure:
		_doing = ["sure", "unsure"]
	for d in _doing:
		var c := _list.add("ui.title." + d, 34, "paper")
		if d == "update":
			c.words.args = {v = Updates.found.version}
	_note.key = "ui.title.ask" if _sure else ""
	_note.text = Text.t(_note.key) if _sure else ""
	if _sure:
		_list.show_at(1, false)
	_lay.call_deferred()


## A newer version has been found while somebody was looking at this page: one line more, and the same one stays chosen.
func _on_update() -> void:
	if _sure or Updates.found.is_empty() or _doing.has("update"):
		return
	var was := _doing[_list.at]
	_fill()
	_list.show_at(_doing.find(was), false)


func _lay() -> void:
	_list.reset_size()
	_list.position = Vector2(96, size.y - 96 - _list.get_combined_minimum_size().y)
	_note.reset_size()
	_note.position = _list.position + Vector2(Choice.LEAD, -_note.get_combined_minimum_size().y - 24)
	_name.queue_redraw()


## Written in ink while there is only paper, in light on the picture.
func _ink_all(k: float) -> void:
	for c in _list.lines:
		c.words.inked = k
	_note.inked = k
	if k != _dark:
		_dark = k
		_name.queue_redraw()


func refresh() -> void:
	_lay.call_deferred()


## The name runs down the right side as on the cover of an old book.
func _draw_name() -> void:
	var f := Ink.face("brush")
	var s := 172
	var light := Ink.light.lerp(Ink.INK, _dark)
	var x := size.x - 262.0
	var y := size.y * 0.5 - 372.0
	var word := Text.t("ui.title.brush")
	for i in word.length():
		var c := word[i]
		var w := f.get_string_size(c, HORIZONTAL_ALIGNMENT_LEFT, -1, s).x
		var p := Vector2(x - w * 0.5, y + s * 0.86)
		for k: Array in [[70, 0.05], [44, 0.07], [22, 0.12], [9, 0.18]]:
			_name.draw_string_outline(f, p + Vector2(0, 2), c, HORIZONTAL_ALIGNMENT_LEFT, -1, s, k[0], Color(Ink.dark, k[1] * (1.0 - _dark)))
		y += 176.0
		_name.draw_string(f, p, c, HORIZONTAL_ALIGNMENT_LEFT, -1, s, light)
	var top := size.y * 0.5 - 352.0
	var rule := x + 128.0
	Ink.line(_name, Vector2(rule, top), Vector2(rule, top + 676), 6.0, Color(Ink.dark, 0.16 * (1.0 - _dark)))
	Ink.line(_name, Vector2(rule, top), Vector2(rule, top + 676), 1.5, light, 0.5)
	# the Latin name beside the rule, turned to read downwards
	var latin := Text.t("ui.title.latin")
	var g := Ink.face("strong")
	_name.draw_set_transform(Vector2(rule + 20, top + 2), PI * 0.5)
	var at := 0.0
	var step := (676.0 - 74.0 - _spread(g, latin, 23)) / maxf(1.0, latin.length() - 1.0)
	for c in latin:
		for k: Array in [[16, 0.1], [7, 0.2]]:
			_name.draw_string_outline(g, Vector2(at, 0), c, HORIZONTAL_ALIGNMENT_LEFT, -1, 23, k[0], Color(Ink.dark, k[1] * (1.0 - _dark)))
		_name.draw_string(g, Vector2(at, 0), c, HORIZONTAL_ALIGNMENT_LEFT, -1, 23, light)
		at += g.get_string_size(c, HORIZONTAL_ALIGNMENT_LEFT, -1, 23).x + step
	_name.draw_set_transform(Vector2.ZERO)
	Ink.seal(_name, Rect2(rule + 8, top + 676 - 44, 44, 44), Text.t("ui.title.seal"))


func _spread(f: Font, s: String, points: int) -> float:
	var w := 0.0
	for c in s:
		w += f.get_string_size(c, HORIZONTAL_ALIGNMENT_LEFT, -1, points).x
	return w


## A slow look at the world when nobody else holds a camera.
func _eye() -> void:
	if World.current == null or not is_instance_valid(World.current) or World.current.land == null or get_viewport().get_camera_3d():
		return
	_cam = Camera3D.new()
	_cam.far = 4000.0
	_cam.fov = FOV
	_cam.cull_mask &= ~World.GUIDE
	_cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	World.current.add_child(_cam)
	_cam.make_current()
	_drift(0.0)


func _drift(delta: float) -> void:
	if not Main.it._sheet.visible:          # until then the painted picture is seen, and that stands still
		_time += delta * (0.0 if Ink.calm else 1.0)
	_cam.global_transform = view(World.current, _time)


## Where it looks from after so many seconds.
static func view(w: World, time: float) -> Transform3D:
	var from := w.arrival().origin
	var a := 0.32 + sin(time * 0.016) * 0.22
	var away := maxf(Vector2(from.x, from.z).length(), 180.0) + 60.0
	var side := Vector2(from.x, from.z).normalized() if Vector2(from.x, from.z).length() > 20.0 else Vector2(0, 1)
	var p := side.rotated(a) * away
	var eye := Vector3(p.x, maxf(w.land.y_at(p.x, p.y), 0.0) + 15.0, p.y)
	var to := side.rotated(a + 0.9) * 40.0
	return Transform3D(Basis(), eye).looking_at(Vector3(to.x, eye.y + 15.0, to.y))


func _process(delta: float) -> void:
	_ink_all(Ui.on_paper())
	if _cam == null:
		# the page is there before the world is
		if Main.it and not Main.it.travelling:
			_eye()
	elif is_instance_valid(_cam) and is_instance_valid(World.current):
		_drift(delta)


func _exit_tree() -> void:
	if _cam and is_instance_valid(_cam):
		_cam.queue_free()


func _on_pick(i: int) -> void:
	match _doing[i]:
		"continue": asked.emit("continue", "")
		"new":
			if Save.has_journey():
				_sure = true
				_fill()
			else:
				asked.emit("new", "")
		"sure": asked.emit("new", "")
		"unsure": back()
		"lang":
			Save.prefs.lang = "en" if Text.lang == "zh" else "zh"
			asked.emit("prefs", "lang")
			_lay.call_deferred()
		"guide", "settings", "update": asked.emit("open", _doing[i])
		"quit": asked.emit("quit", "")


func move(by: Vector2i) -> void:
	if by.y != 0:
		_list.move(by.y)


func accept() -> void:
	_list.accept()


func back() -> void:
	if _sure:
		_sure = false
		_fill()
