extends Page
## Two leaves: the land one stands in as a woodblock map, and the nest of worlds one inside another.
## Every sign on the land can be picked: to a lamp that burns one goes at once, to all the rest one is led. A click beside the signs
## puts down a mark of one's own; the marks are walked to one after another.

const MIDDLE := Vector2(590, 506)
const RADIUS := 436.0
const NEAR := 20.0                    ## how close to a sign the pointer has to come
const APART := 25.0                   ## how close two signs may lie
const SIDE := 1130.0                  ## where the words at the right begin
const WIDE := 380.0
const PICK := 690.0                   ## and where what is picked stands

var _reach := Chart.whole()
var _paper: Sheet
var _mat: Sheet                       ## the same paper with a round window, over the nest
var _land_leaf: Control
var _nest_leaf: Control
var _on_nest := false
var _marks: Control
var _title: Words
var _spots: Array[Dictionary] = []      ## the signs, see Chart.signs
var _spot := -1
var _open := {}                          ## beacon -> what there is to do for it
var _cross := Vector2.INF                ## where a mark would be put down: under the pointer, or moved with the right stick
var _pick_name: Words
var _pick_says: Words
var _goal_row: HBoxContainer
var _mark_row: HBoxContainer
var _corner: HBoxContainer             ## to the page of the small map; a gamepad goes there by the settings, down is down here
var _wipe: Words
var _go: HBoxContainer
var _nest: Nest
var _names: Array[Choice] = []
var _which := 0
var _nest_go: HBoxContainer
var _note: Words                         ## what was found in that world, in an earlier traveller's hand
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
	foot([["map", "ui.foot.close"]]).position = Vector2(SIDE, 926)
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
	chart.size = Vector2.ONE * RADIUS * 2.0 / Chart.RIM
	chart.position = MIDDLE - chart.size * 0.5
	chart.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chart.material = Chart.land(w, chart.size.x, _reach)
	_land_leaf.add_child(chart)
	_marks = Control.new()
	_marks.size = LEAF
	_marks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_marks.draw.connect(_draw_marks)
	_land_leaf.add_child(_marks)
	if w.beacons.size():
		side.add_child(Words.make("ui.map.to_leave" if Game.cycle == 1 else "ui.map.to_leave.again", 21, "text", "faint", WIDE))
		side.add_child(_count("beacon", Game.count("beacon", Game.world), w.beacons.size()))
		if Game.cycle == 1:
			side.add_child(_count("folk", w.people.size() - w.road.owed().size(), w.people.size()))
		side.add_child(_gap(6))
		side.add_child(Words.make("ui.map.as_you_like", 21, "text", "faint", WIDE))
	var rest := GridContainer.new()
	rest.columns = 2
	rest.add_theme_constant_override("h_separation", 18)
	rest.add_theme_constant_override("v_separation", 4)
	side.add_child(rest)
	var left: Array[String] = ["lamp", "home", "vista", "peak"]
	if Game.cycle > 1:
		left.append("folk")
	for kind in left:
		var most: int = {lamp = w.lamps, vista = w.vistas, peak = w.peaks, folk = w.people, home = w.rooms}[kind].size()
		if most > 0:
			rest.add_child(_count(kind, Game.count(kind, Game.world), most))
	side.add_child(_gap(4))
	_goal_row = HBoxContainer.new()
	_goal_row.add_theme_constant_override("separation", 14)
	side.add_child(_goal_row)
	_pick_name = Words.make("", 30, "strong", "ink", WIDE)
	_land_leaf.add_child(_pick_name)
	_pick_says = Words.make("", 21, "text", "faint", WIDE)
	_land_leaf.add_child(_pick_says)
	_go = _prompt("ui.map.go", _land_leaf, Vector2(SIDE, 800))
	_mark_row = HBoxContainer.new()
	_mark_row.add_theme_constant_override("separation", 12)
	_mark_row.position = Vector2(SIDE, 872)
	_mark_row.add_child(KeyCap.make("ability", 30))
	_mark_row.add_child(Words.make("ui.map.mark", 22))
	_mark_row.add_child(_gap(0))
	_wipe = Words.make("ui.map.wipe", 22, "text", "seal")
	press(_wipe, _wipe_all)
	_mark_row.add_child(_wipe)
	_mark_row.visible = w.id != "mote" and w.player != null and not Game.homing
	_land_leaf.add_child(_mark_row)
	var how := Words.make("ui.map.how", 20, "text", "faint").fit(760)
	how.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	how.size.x = 760
	how.position = Vector2(MIDDLE.x - 380, 956)
	how.visible = _mark_row.visible
	_land_leaf.add_child(how)
	var corner := HBoxContainer.new()
	_corner = corner
	corner.add_theme_constant_override("separation", 10)
	corner.add_child(KeyCap.make("help", 28))
	corner.add_child(Words.make("ui.map.corner", 20, "text", "faint"))
	corner.position = Vector2(64, 40)
	press(corner, asked.emit.bind("open", "corner"))
	_land_leaf.add_child(corner)
	_spots = Chart.signs(w)
	_spread()
	_open = w.open_beacons() if w.player else {}
	var me := w.player.global_position if w.player else Vector3.ZERO
	for i in _spots.size():
		var s := _spots[i]
		if w.road.bound_to(s.kind, s.id):
			_spot = i
			break
		# otherwise the nearest thing that is still to be done
		if s.kind in ["folk", "beacon"] and not s.on and (_spot < 0 or me.distance_to(s.at) < me.distance_to(_spots[_spot].at)):
			_spot = i
	if _spot < 0 and _spots.size():
		_spot = 0
	_show_spot()
	_show_goal()


## What comes next, in words: it changes with what is picked here.
func _show_goal() -> void:
	for c in _goal_row.get_children():
		c.queue_free()
	var w := World.current
	var g := w.current_goal() if w.player else {}
	if not g.is_empty():
		_goal_row.add_child(_sign("goal"))
		var t := Words.make(World.winged(g.text), 24, "text", "ink", 330)
		t.args = g.get("args", {})
		t.refresh()
		_goal_row.add_child(t.low(104.0))
	_wipe.visible = w.road.marks().size() > 0


func _side(on: Control) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 5)
	v.position = Vector2(SIDE, 118)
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
	var wide := kind == "beacon" or kind == "folk" and Game.cycle == 1
	var w := Words.make("ui.map." + kind, 24)
	w.custom_minimum_size.x = 230 if wide else 78
	row.add_child(w)
	row.add_child(Words.make("", 24, "strong", "ink" if have >= most or not wide else "seal").say("%d / %d" % [mini(have, most), most]))
	return row


func _sign(kind: String) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(26, 34)
	c.draw.connect(func() -> void: Chart.sign(c, kind, Vector2(13, 18), kind != "folk"))
	return c


func _on_map(p: Vector3) -> Vector2:
	var v := Vector2(p.x, p.z) / _reach
	return MIDDLE + v.limit_length(0.985) * RADIUS


## Signs that would lie on one another move apart a little, so that each can be seen and picked.
func _spread() -> void:
	for s in _spots:
		s.on_map = _on_map(s.at)
	for turn_ in 24:
		for i in _spots.size():
			for j in i:
				var d: Vector2 = _spots[i].on_map - _spots[j].on_map
				if d.length() < APART:
					var push := (d.normalized() if d.length() > 0.1 else Vector2.RIGHT.rotated(i * 2.4)) * (APART - d.length()) * 0.5
					_spots[i].on_map += push
					_spots[j].on_map -= push


func _from_map(p: Vector2) -> Vector3:
	var v := (p - MIDDLE) / RADIUS * _reach
	return Vector3(v.x, World.current.way.floor_at(v.x, v.y), v.y)


func _draw_marks() -> void:
	var w := World.current
	Chart.winds(_marks, MIDDLE, RADIUS - 24.0, 0.0, 22, Ink.INK)
	if w.player:
		var pts := PackedVector2Array()
		for p in w.road.way():
			pts.append(_on_map(p))
		Chart.way(_marks, pts, MIDDLE, RADIUS)
	for s in _spots:
		Chart.sign(_marks, s.kind, s.on_map, s.on)
	if w.player:
		var g := w.current_goal()
		if not g.is_empty() and w.road.marks().is_empty() and w.goal_place(g).is_finite():
			Chart.sign(_marks, "goal", _on_map(w.goal_place(g)), true)
		var m := w.road.marks()
		for i in m.size():
			Chart.mark(_marks, _on_map(Road.spot(m[i])), i + 1)
	if _spot >= 0:
		var p := (_spots[_spot].on_map as Vector2)
		Ink.ring(_marks, p, Vector2(19, 19), 2.2, Ink.SEAL)
		var f := Ink.face("strong")
		var wide := f.get_string_size(_pick_name.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
		var q := p + (Vector2(26, 7) if p.x + wide + 30.0 < MIDDLE.x + RADIUS else Vector2(-26.0 - wide, 7))
		_marks.draw_string_outline(f, q, _pick_name.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, 8, Ink.PAPER)
		_marks.draw_string(f, q, _pick_name.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Ink.INK)
	if w.player:
		var a := w.player.global_rotation.y
		var b := w.player.cam.yaw
		Chart.traveller(_marks, _on_map(w.player.global_position), Vector2(-sin(a), -cos(a)), Vector2(-sin(b), -cos(b)), 62.0)
	if Keys.pad and _cross.is_finite():
		for d: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
			Ink.line(_marks, _cross + d * 5.0, _cross + d * 16.0, 2.4, Ink.SEAL)


func _show_spot() -> void:
	_go.visible = _spot >= 0 and World.current.player != null and (not Game.homing or _flies(_spots[_spot]))
	if _spot >= 0:
		var w := World.current
		var s := _spots[_spot]
		_pick_name.say(Road.name_of(w, s.kind, s.id))
		_pick_name.points = 30.0
		_pick_name.refresh()
		_pick_name.low(50.0)
		_pick_name.position = Vector2(SIDE, PICK)
		_pick_says.key = "%s.vista.%s.1" % [w.id, s.id] if s.kind == "vista" else _open[s.id] if s.kind == "beacon" and _open.has(s.id) else "ui.map.%s.%s" % [s.kind, "done" if s.on else "yet"]
		_pick_says.points = 21.0
		_pick_says.refresh()
		_pick_says.low(64.0)
		_pick_says.position = Vector2(SIDE, PICK + _pick_name.get_combined_minimum_size().y + 2.0)
		(_go.get_child(1) as Words).key = "ui.map.go" if _flies(s) else "ui.map.stop" if w.road.bound_to(s.kind, s.id) else "ui.map.lead"
		_go.position.y = _pick_says.position.y + _pick_says.get_combined_minimum_size().y + 10.0
	_marks.queue_redraw()


## To a lamp that burns one is there at once.
func _flies(s: Dictionary) -> bool:
	return s.kind == "lamp" and s.on


## A mark of one's own where the cross is, or away with the one that is there.
func _put_mark(p: Vector2) -> void:
	var w := World.current
	if not _mark_row.visible or not p.is_finite() or p.distance_to(MIDDLE) > RADIUS:
		return
	var m := w.road.marks()
	for i in m.size():
		if _on_map(Road.spot(m[i])).distance_to(p) < NEAR:
			w.road.drop_mark(i)
			Sound.play("ui_back")
			_changed()
			return
	if w.road.add_mark(_from_map(p)):
		Sound.play("ui_pick")
	else:
		Sound.play("ui_back")
		_pick_says.args = {n = Road.MOST}
		_pick_says.key = "ui.toast.marks_full"
		return
	_changed()


func _wipe_all() -> void:
	World.current.road.drop_all()
	Sound.play("ui_back")
	_changed()


func _changed() -> void:
	World.current.show_goal()
	_show_goal()
	_show_spot()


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
	_note = Words.make("", 20, "text", "ink", WIDE)
	side.add_child(_note)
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
	var told := Text.keys(Game.WORLDS[i] + ".note.")
	_note.visible = told.size() > 0 and Game.has("note", "chu", Game.WORLDS[i])
	if _note.visible:
		_note.points = 20.0
		_note.say("\n".join(told.map(func(k: String) -> String: return Text.t(k))))
		_note.refresh()
		_note.low(230.0 if Game.depth == 0 else 190.0)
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
		var from := (_spots[_spot].on_map as Vector2)
		var best := -1
		var least := INF
		for i in _spots.size():
			var d: Vector2 = _spots[i].on_map - from
			var along := d.dot(Vector2(by))
			if i != _spot and along > 2.0:
				var far := along + absf(d.dot(Vector2(by).orthogonal())) * 2.2
				if far < least:
					least = far
					best = i
		if best >= 0:
			_spot = best
			_cross = _spots[best].on_map
			Sound.play("ui_move")
			_show_spot()


func accept() -> void:
	if _on_nest:
		_enter(_which)
	elif _spot >= 0 and World.current.player:
		var s := _spots[_spot]
		Sound.play("ui_pick")
		if _flies(s):
			asked.emit("lamp", s.id)
			return
		if Game.homing:
			return                       # the last errand of a round is the only one
		var road := World.current.road
		if road.bound_to(s.kind, s.id):
			road.let_go()
		else:
			road.head_for(s.kind, s.id)
		_changed()


func _process(delta: float) -> void:
	if _on_nest or _marks == null or Ui.page != self:
		return                           # a page that fades away hears nothing any more
	_corner.visible = not Keys.pad
	if not Keys.pad and Keys.struck("help"):
		asked.emit("open", "corner")
	elif Keys.struck("ability"):
		_put_mark(_cross if _cross.is_finite() else (_spots[_spot].on_map as Vector2) if _spot >= 0 else Vector2.INF)
	if Keys.pad:
		var v := Vector2(Input.get_joy_axis(Keys.joy, JOY_AXIS_RIGHT_X), Input.get_joy_axis(Keys.joy, JOY_AXIS_RIGHT_Y))
		if v.length() > 0.2:
			if not _cross.is_finite():
				_cross = (_spots[_spot].on_map as Vector2) if _spot >= 0 else MIDDLE
			_cross = MIDDLE + (_cross + v * v.length() * 460.0 * delta - MIDDLE).limit_length(RADIUS)
			_point_at(_cross)
			_marks.queue_redraw()


## Picks the sign nearest to there. False when there is none.
func _point_at(p: Vector2) -> bool:
	var best := -1
	for i in _spots.size():
		var far := (_spots[i].on_map as Vector2).distance_to(p)
		if far < NEAR and (best < 0 or far < (_spots[best].on_map as Vector2).distance_to(p)):
			best = i
	if best >= 0 and best != _spot:
		_spot = best
		Sound.play("ui_move")
		_show_spot()
	return best >= 0


func _gui_input(e: InputEvent) -> void:
	if _on_nest or not e is InputEventMouse or _marks == null:
		return
	_cross = e.position - leaf.position
	var on := _point_at(_cross)
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		if on and not World.current.road.marks().any(func(m: Array) -> bool: return _on_map(Road.spot(m)).distance_to(_cross) < 8.0):
			accept()
		else:
			_put_mark(_cross)
