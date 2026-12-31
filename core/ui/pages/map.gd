extends Page
## Two leaves: the land one stands in as a woodblock map, and the nest of worlds one inside another.

const MIDDLE := Vector2(590, 506)
const RADIUS := 436.0
const REACH := 620.0                  ## metres from the middle to the ring
const SMALL := 116.0                  ## the same in a small world: beyond that is only the wall of the thing it lies in

## low ground, high ground, water
const INKS := {
	isles = [Color("b9bd93"), Color("b8a88c"), Color("7c9da6")],
	celadon = [Color("a3b89a"), Color("a9ad9a"), Color("88a9a2")],
	sandfall = [Color("dcc198"), Color("c69a78"), Color("8fa8a0")],
	clockmoon = [Color("dadcd8"), Color("aab2bd"), Color("7f92a8")],
	inkcloud = [Color("cfcbc0"), Color("a3a19b"), Color("d9d4c7")],
	candlestar = [Color("e2dccb"), Color("cdbfae"), Color("8b8fae")],
}

var _reach := REACH if Game.mote.is_empty() else SMALL
var _paper: Sheet
var _mat: Sheet                       ## the same paper with a round window, over the nest
var _land_leaf: Control
var _nest_leaf: Control
var _on_nest := false
var _marks: Control
var _title: Words
var _spots: Array[Node3D] = []           ## what can be picked: lamps that burn, beacons that do not yet
var _spot := -1
var _open := {}                          ## beacon -> what there is to do for it
var _pick_name: Words
var _go: HBoxContainer
var _nest: Nest
var _names: Array[Choice] = []
var _which := 0
var _nest_go: HBoxContainer
var _tabs: Array[Words] = []
var _tab_caps: Array[KeyCap] = []       ## for the keyboard, for the gamepad


func _init() -> void:
	super()
	name = "Map"


func _ready() -> void:
	_paper = Sheet.make(Vector4.ZERO)
	add_child(_paper)
	_mat = Sheet.make(Vector4.ZERO)
	add_leaf()
	_land_leaf = _new_leaf()
	_nest_leaf = _new_leaf()
	_nest_leaf.visible = false
	resized.connect(_lay)
	_make_land()
	_make_nest()
	_make_tabs()
	foot([["map", "ui.foot.close"]]).position = Vector2(1130, 918)
	_lay()


func _lay() -> void:
	_paper.cover(Rect2(Vector2.ZERO, size))
	_mat.cover(Rect2(-leaf.position, size))
	_mat.open_window(MIDDLE, RADIUS)


func _new_leaf() -> Control:
	var c := Control.new()
	c.size = LEAF
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	leaf.add_child(c)
	return c


func _make_tabs() -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	row.position = Vector2(1130, 62)
	leaf.add_child(row)
	for k in 2:
		var w := Words.make(["ui.map.land", "ui.map.nest"][k], 24)
		w.mouse_filter = Control.MOUSE_FILTER_STOP
		w.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		w.gui_input.connect(_on_tab.bind(k == 1))
		row.add_child(w)
		_tabs.append(w)
		if k == 0:
			_tab_caps = [KeyCap.make("guide", 28, "keys"), KeyCap.make("LB RB", 28, "pad")]
			for c in _tab_caps:
				row.add_child(c)
	Keys.device_changed.connect(_on_device)
	_on_device(Keys.pad)
	_dim_tabs()


func _on_device(pad: bool) -> void:
	_tab_caps[0].visible = not pad
	_tab_caps[1].visible = pad


func _on_tab(e: InputEvent, nest: bool) -> void:
	if e is InputEventMouseButton and e.pressed and nest != _on_nest:
		turn(1)


func _dim_tabs() -> void:
	for k in 2:
		_tabs[k].self_modulate.a = 1.0 if (k == 1) == _on_nest else 0.45


func turn(_by: int) -> void:
	_on_nest = not _on_nest
	Sound.play("ui_page")
	Ink.fade(_land_leaf, not _on_nest, 0.3, Vector2(-30, 0))
	Ink.fade(_nest_leaf, _on_nest, 0.3, Vector2(30, 0))
	_dim_tabs()


## ---- the land

func _make_land() -> void:
	var w := World.current
	var side := _side(_land_leaf)
	_title = Words.make(Game.here(), 68, "brush").fit(380)
	side.add_child(_title)
	side.add_child(Rule.make(360, 1.6))
	var sub := Words.make("ui.nest." + Ink.NUMERALS[Game.WORLDS.find(Game.world)] if Game.mote.is_empty() else "story." + Game.mote.home, 22, "soft", "faint").fit(400)
	side.add_child(sub)
	side.add_child(_gap(16))
	if w == null or w.land == null:
		return
	var chart := ColorRect.new()
	chart.size = Vector2.ONE * RADIUS * 2.0 / 0.965
	chart.position = MIDDLE - chart.size * 0.5
	chart.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/ui_map.gdshader")
	var l := w.land
	m.set_shader_parameter("u_height", World._height)
	m.set_shader_parameter("u_mask", World._mask)
	m.set_shader_parameter("u_noise", load("res://art/noise.png"))
	m.set_shader_parameter("u_land", Vector4(l.span, l.size, l.low, l.high - l.low))
	m.set_shader_parameter("u_reach", _reach / 0.965)
	m.set_shader_parameter("u_pixels", chart.size.x)
	m.set_shader_parameter("u_water", 1.0 if w.has_sea() else 0.0)
	var inks: Array = INKS.get(Game.world, INKS.isles)
	for k in 3:
		m.set_shader_parameter(["u_low", "u_high", "u_sea"][k], inks[k])
	chart.material = m
	_land_leaf.add_child(chart)
	_marks = Control.new()
	_marks.size = LEAF
	_marks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_marks.draw.connect(_draw_marks)
	_land_leaf.add_child(_marks)
	for kind: String in ["lamp", "beacon", "vista", "peak", "folk", "home"]:
		var most: int = {lamp = w.lamps, beacon = w.beacons, vista = w.vistas, peak = w.peaks, folk = w.people, home = w.rooms}[kind].size()
		if most > 0:
			side.add_child(_count(kind, Game.count(kind, Game.world), most))
	var g := w.current_goal() if w.player else {}
	if not g.is_empty():
		side.add_child(_gap(10))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 14)
		row.add_child(_sign("goal"))
		row.add_child(Words.make(g.text, 25, "text", "ink", 320).low(195.0))     # clear of what can be picked below
		side.add_child(row)
	for lamp: Lamp in w.lamps.values():
		if lamp.lit:
			_spots.append(lamp)
	_pick_name = Words.make("", 30, "strong", "ink", 380)
	_pick_name.position = Vector2(1130, 742)
	_land_leaf.add_child(_pick_name)
	_go = _prompt("ui.map.go", _land_leaf, Vector2(1130, 800))
	if _spots.size():
		_spot = 0
		for i in _spots.size():
			if _spots[i].id == Game.lamp:
				_spot = i
	_open = w.open_beacons() if w.player else {}
	for k: String in _open:
		_spots.append(w.beacons[k])
	if _spot < 0 and _spots.size():
		_spot = 0
	_show_spot()


func _side(on: Control) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	v.position = Vector2(1130, 122)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	on.add_child(v)
	return v


func _gap(tall: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size.y = tall
	return c


func _prompt(key: String, on: Control, at: Vector2) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.add_child(KeyCap.make("use", 36))
	row.add_child(Words.make(key, 25))
	row.position = at
	press(row, accept)
	on.add_child(row)
	return row


func _count(kind: String, have: int, most: int) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	row.add_child(_sign(kind))
	var w := Words.make("ui.map." + kind, 24)
	w.custom_minimum_size.x = 200
	row.add_child(w)
	row.add_child(Words.make("", 24, "strong").say("%d / %d" % [mini(have, most), most]))
	return row


func _sign(kind: String) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(26, 34)
	c.draw.connect(func() -> void: _mark(c, kind, Vector2(13, 18), true))
	return c


func _on_map(p: Vector3) -> Vector2:
	var v := Vector2(p.x, p.z) / _reach
	return MIDDLE + v.limit_length(0.985) * RADIUS


## The signs of the map. on: kindled, seen or done.
func _mark(at: Control, kind: String, p: Vector2, on: bool) -> void:
	match kind:
		"lamp":
			Ink.disc(at, p, 12.5, Color(Ink.PAPER, 0.85))
			Ink.lantern(at, p, 7.5, 1.0 if on else 0.0, Ink.INK if on else Color(Ink.INK, 0.5))
		"beacon":
			Ink.disc(at, p, 15.0, Color(Ink.PAPER, 0.85))
			Ink.fill(at, PackedVector2Array([p + Vector2(-9, 1), p + Vector2(9, 1), p + Vector2(4, 10), p + Vector2(-4, 10)]), Ink.INK)
			if on:
				Ink.flame(at, p + Vector2(0, 1), 15.0, 1.0, 0.0)
			else:
				Ink.line(at, p + Vector2(-9, -3), p + Vector2(9, -3), 1.6, Ink.INK)
		"vista":
			Ink.fill(at, PackedVector2Array([p + Vector2(-10, 7), p + Vector2(-3, -7), p + Vector2(1, 0), p + Vector2(4, -4), p + Vector2(11, 7)]), Ink.PAPER)
			Ink.stroke(at, PackedVector2Array([p + Vector2(-10, 7), p + Vector2(-3, -7), p + Vector2(1, 0), p + Vector2(4, -4), p + Vector2(11, 7)]), 2.0, Ink.INK)
		"peak":
			Ink.stroke(at, PackedVector2Array([p + Vector2(-9, 9), p + Vector2(-1, -1), p + Vector2(8, 9)]), 5.0, Ink.PAPER)
			Ink.fill(at, PackedVector2Array([p + Vector2(-9, 9), p + Vector2(-1, -1), p + Vector2(8, 9)]), Ink.INK)
			Ink.line(at, p + Vector2(-1, 0), p + Vector2(-1, -13), 1.6, Ink.INK)
			Ink.fill(at, PackedVector2Array([p + Vector2(0, -13), p + Vector2(11, -10), p + Vector2(0, -6)]), Ink.SEAL)
		"folk":
			Ink.disc(at, p, 12.0, Color(Ink.PAPER, 0.85))
			Ink.disc(at, p + Vector2(0, -5), 3.8, Ink.INK)
			Ink.fill(at, PackedVector2Array([p + Vector2(-2, 0), p + Vector2(2, 0), p + Vector2(7, 9), p + Vector2(-7, 9)]), Ink.INK)
		"home":
			Ink.fill(at, PackedVector2Array([p + Vector2(-11, -1), p + Vector2(0, -10), p + Vector2(11, -1), p + Vector2(7, -1), p + Vector2(7, 9), p + Vector2(-7, 9), p + Vector2(-7, -1)]), Ink.INK)
			Ink.fill(at, PackedVector2Array([p + Vector2(-2.5, 2), p + Vector2(2.5, 2), p + Vector2(2.5, 9), p + Vector2(-2.5, 9)]), Ink.PAPER)
		"goal":
			Ink.fill(at, Ink.diamond(p, 11.0), Ink.PAPER)
			Ink.fill(at, Ink.diamond(p, 8.0), Ink.SEAL)


func _draw_marks() -> void:
	var w := World.current
	var north := MIDDLE - Vector2(0, RADIUS + 30)
	Ink.line(_marks, north + Vector2(0, 22), north + Vector2(0, 2), 1.6, Ink.INK)
	Ink.stroke(_marks, PackedVector2Array([north + Vector2(-5, 9), north, north + Vector2(5, 9)]), 1.6, Ink.INK)
	for v: Vista in w.vistas.values():
		if Game.has("vista", v.id):
			_mark(_marks, "vista", _on_map(v.global_position), true)
	for k: Peak in w.peaks.values():
		if k.found:
			_mark(_marks, "peak", _on_map(k.global_position), true)
	for l: Lamp in w.lamps.values():
		_mark(_marks, "lamp", _on_map(l.global_position), l.lit)
	for b: Beacon in w.beacons.values():
		_mark(_marks, "beacon", _on_map(b.global_position), b.lit)
	for f: Folk in w.people.values():
		if f.wants:
			_mark(_marks, "folk", _on_map(f.global_position), true)
	if w.player:
		var g := w.current_goal()
		if not g.is_empty() and w.goal_place(g).is_finite():
			_mark(_marks, "goal", _on_map(w.goal_place(g)), true)
	if _spot >= 0:
		var p := _on_map(_spots[_spot].global_position)
		Ink.ring(_marks, p, Vector2(19, 19), 2.2, Ink.SEAL)
	if w.player:
		var p := _on_map(w.player.global_position)
		var a := w.player.global_rotation.y
		var ahead := Vector2(-sin(a), -cos(a))
		var side := ahead.orthogonal()
		var arrow := PackedVector2Array([p + ahead * 17, p - ahead * 10 + side * 10, p - ahead * 4, p - ahead * 10 - side * 10])
		Ink.stroke(_marks, arrow + PackedVector2Array([arrow[0]]), 6.0, Ink.PAPER)
		Ink.fill(_marks, arrow, Ink.SEAL)


func _show_spot() -> void:
	_go.visible = _spot >= 0
	if _spot >= 0:
		var it := _spots[_spot]
		var key := "%s.lamp.%s" % [Game.world, it.id]
		if it is Beacon:
			_pick_name.key = _open[it.id]
		elif Text.has(key):
			_pick_name.key = key
		else:
			_pick_name.key = "ui.map.lamp_nth"
			_pick_name.args = {n = World.current.lamps.keys().find(it.id) + 1}
		_pick_name.points = 26.0 if it is Beacon else 30.0
		_pick_name.refresh()
		_pick_name.low(102.0)            # the prompt below it stays clear of the foot of the page
		(_go.get_child(1) as Words).key = "ui.map.head" if it is Beacon else "ui.map.go"
		_go.position.y = _pick_name.position.y + maxf(_pick_name.get_combined_minimum_size().y, 44.0) + 14.0
	_marks.queue_redraw()


## ---- the nest

func _seen(i: int) -> bool:
	return i < 0 or Game.known(Game.WORLDS[i])


func _make_nest() -> void:
	_nest = Nest.new()
	_nest.size = Vector2.ONE * RADIUS * 2.0
	_nest.position = MIDDLE - Vector2.ONE * RADIUS
	_nest.looped = Game.cycle > 1
	for i in 6:
		_nest.known[i] = _seen(i)
	_nest_leaf.add_child(_nest)
	_nest_leaf.add_child(_mat)
	var side := _side(_nest_leaf)
	side.add_child(Words.make("ui.map.nest_name", 68, "brush").fit(380))
	side.add_child(Rule.make(360, 1.6))
	var sub := Words.make("ui.map.round", 22, "soft", "faint")
	sub.args = {n = Game.cycle}
	side.add_child(sub)
	side.add_child(_gap(14))
	_which = maxi(Game.WORLDS.find(Game.world if Game.mote.is_empty() else Game.mote.home), 0)
	if Game.mote.is_empty() and Game.finished():
		_which = mini(_which + 1, 5)        # all is done here: the world outside lies ready
	# the largest at the top, as they hold one another
	for i in range(5, -1, -1):
		var c := Choice.make("story." + Game.WORLDS[i] if _seen(i) else "ui.map.unknown", 28)
		side.add_child(c)
		c.live = _seen(i)
		c.hovered.connect(_look_at.bind(i))
		c.picked.connect(_enter.bind(i))
		_names.push_front(c)
		# of what lies further out one only knows that there is something
		c.visible = _seen(i) or _seen(i - 1)
	side.add_child(_gap(6))
	if Game.depth > 0:
		var deep := Words.make("ui.map.depth", 23, "text", "faint", 380)
		deep.args = {n = Game.depth}
		side.add_child(deep)
	_nest_go = _prompt("ui.map.enter", _nest_leaf, Vector2(1130, 800))
	_nest.look = _which
	_look_at(_which)


func _look_at(i: int) -> void:
	if i != _which:
		Sound.play("ui_move")
	_which = i
	for k in 6:
		_names[k].chosen = k == i
	_nest_go.get_child(0).visible = Game.WORLDS[i] != Game.world
	(_nest_go.get_child(1) as Words).key = "ui.map.here" if Game.WORLDS[i] == Game.world else "ui.map.enter"
	var t := _nest.create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	if _nest.has_meta("t"):
		(_nest.get_meta("t") as Tween).kill()
	_nest.set_meta("t", t)
	t.tween_property(_nest, "look", float(i), 0.2 if Ink.calm else 0.75)


func _enter(i: int) -> void:
	_look_at(i)
	if Game.WORLDS[i] != Game.world and _seen(i):
		Sound.play("ui_pick")
		asked.emit("journey", Game.WORLDS[i])


## ---- hands

func move(by: Vector2i) -> void:
	if _on_nest:
		var i := _which
		for k in 6:
			i = posmod(i - by.y, 6)
			if by.y == 0 or _seen(i):
				break
		if by.y != 0:
			_look_at(i)
		elif by.x < 0:
			turn(-1)
	elif _spots.size() > 1:
		# the nearest one in that direction
		var from := _on_map(_spots[_spot].global_position)
		var best := -1
		var least := INF
		for i in _spots.size():
			var d := _on_map(_spots[i].global_position) - from
			var along := d.dot(Vector2(by))
			if i != _spot and along > 2.0:
				var far := along + absf(d.dot(Vector2(by).orthogonal())) * 2.2
				if far < least:
					least = far
					best = i
		if best >= 0:
			_spot = best
			Sound.play("ui_move")
			_show_spot()


func accept() -> void:
	if _on_nest:
		_enter(_which)
	elif _spot >= 0:
		Sound.play("ui_pick")
		asked.emit("beacon" if _spots[_spot] is Beacon else "lamp", _spots[_spot].id)


func _gui_input(e: InputEvent) -> void:
	if _on_nest or not e is InputEventMouse:
		return
	var p: Vector2 = e.position - leaf.position
	for i in _spots.size():
		if _on_map(_spots[i].global_position).distance_to(p) < 22.0:
			if i != _spot:
				_spot = i
				Sound.play("ui_move")
				_show_spot()
			if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
				accept()
			return
