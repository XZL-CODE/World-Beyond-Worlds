extends Page
## Taking a picture. The world stands still, nothing is written over it, and the camera goes where the hands send it. The light of every
## hour already seen here can be tried. What is saved is the picture alone, as large as the window, in the folder for pictures.

const ROOM := 45.0                    ## metres the camera may go from where it was
const LENS := Vector2(14.0, 84.0)     ## the longest and the widest, in degrees
const FOLDER := "World Beyond Worlds"
const EDGE := 48.0

var _cam: Camera3D
var _was: Camera3D                    ## the camera to give back
var _from := Vector3.ZERO
var _way := Vector2.ZERO              ## where it looks: round, up
var _lens := 58.0
var _look := {}                       ## the light to give back
var _change := []                     ## and where that light was going
var _hours: Array[String] = []        ## the hours seen here
var _hour := -1                       ## which of them is tried, -1 for the one it is
var _tried := false
var _busy := false
var _since := 0.0                     ## for so many seconds
var _row: HBoxContainer
var _zoom_words: Words
var _card: Control                    ## the small print of the last picture
var _cast := PhysicsShapeQueryParameters3D.new()


func _init() -> void:
	super()
	name = "Picture"


func _ready() -> void:
	var w := World.current
	_was = get_viewport().get_camera_3d()
	_from = _was.global_position
	_look = w.sky.now
	_change = w.sky.on_its_way()
	var all := w.stages()
	_hours = all if Game.cycle > 1 else all.slice(0, all.find(w.stage()) + 1)
	_cam = Camera3D.new()
	_cam.near = 0.08
	_cam.far = 4000.0
	_cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	w.add_child(_cam)
	_cam.global_position = _from
	_lens = _was.fov
	var turned := _was.global_basis.get_euler()
	_way = Vector2(turned.y, turned.x)
	_cam.make_current()
	# A photograph on High gets the full pixel budget, even after a demanding view.
	if is_instance_valid(Main.it):
		Main.it.quality.photograph(true)
		if w.id == "celadon" and Quality.high_view(get_window()):
			w.tick(0.0)
	var ball := SphereShape3D.new()
	ball.radius = 0.25
	_cast.shape = ball
	_cast.collision_mask = 2
	_make_row()
	resized.connect(_lay)
	Keys.device_changed.connect(_on_device)
	_on_device(Keys.pad)


func _exit_tree() -> void:
	_give_back()


func _process(delta: float) -> void:
	_since += delta
	if _cam == null or _busy:
		return
	var caught := Input.MOUSE_MODE_VISIBLE if Ui.elsewhere else Input.MOUSE_MODE_CAPTURED
	if not Keys.bot and Input.mouse_mode != caught:
		Input.mouse_mode = caught        # here the mouse turns the head, as it does in play
	if Keys.struck("ability"):
		World.current.player.visible = not World.current.player.visible
		Sound.play("ui_move")
	if Keys.struck("map") and _hours.size() > 1:
		_tried = true
		_hour = _hour + 1 if _hour < _hours.size() - 1 else -1
		_light(_look if _hour < 0 else World.current.hour(_hours[_hour]))
		Sound.play("ui_page")
	_zoom(exp((Input.get_joy_axis(Keys.joy, JOY_AXIS_TRIGGER_LEFT) - Input.get_joy_axis(Keys.joy, JOY_AXIS_TRIGGER_RIGHT)) * delta))
	var l := Keys.look(delta, true) * _lens / 58.0
	_way = Vector2(wrapf(_way.x - l.x, -PI, PI), clampf(_way.y + l.y, -1.5, 1.5))
	_cam.basis = Basis.from_euler(Vector3(_way.y, _way.x, 0))
	_cam.fov = _lens
	var go := Keys.move(true) * (14.0 if Input.is_action_pressed("sprint") else 4.0) * delta
	_go(_cam.basis * Vector3(go.x, 0, -go.y))
	for part: Node3D in [World.current.sky, World.current.terrain, World.current.grass]:
		if part:
			part.follow(_cam.global_position)


func _input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed:
		match e.button_index:
			MOUSE_BUTTON_WHEEL_UP: _zoom(0.94)
			MOUSE_BUTTON_WHEEL_DOWN: _zoom(1.0 / 0.94)
			MOUSE_BUTTON_LEFT: accept()
	elif e is InputEventPanGesture:
		_zoom(exp(e.delta.y * 0.03))
	elif e is InputEventMagnifyGesture:
		_zoom(1.0 / e.factor)


func _zoom(by: float) -> void:
	_lens = clampf(_lens * by, LENS.x, LENS.y)


## Moves the camera, but not through things, into the ground, through the glass or out of the neighbourhood.
func _go(by: Vector3) -> void:
	var w := World.current
	_cast.transform = Transform3D(Basis(), _cam.global_position)
	_cast.motion = by
	var to := _cam.global_position + by * w.get_world_3d().direct_space_state.cast_motion(_cast)[0]
	to = _from + (to - _from).limit_length(ROOM)
	var out := Vector2(to.x, to.z).limit_length(maxf(w.wall() - 4.0, Vector2(_from.x, _from.z).length()))
	to = Vector3(out.x, to.y, out.y)
	to.y = maxf(to.y, maxf(w.land.y_at(to.x, to.z), 0.0 if w.has_sea() else -INF) + 0.25)
	_cam.global_position = to


func _light(look: Dictionary) -> void:
	var w := World.current
	w.sky.set_hour(look)
	w.sky.refresh_shade()
	w.post.apply(look)
	w.tick(0.0)


## Takes the picture.
func accept() -> void:
	if _cam == null or _busy:
		return
	_busy = true
	_since = 0.0
	_row.visible = false
	if is_instance_valid(_card):
		_card.queue_free()
	var img := await _print()
	if img:
		Sound.play("ui_page")
		var kept := await _keep(img)
		_lay_down(img, kept)
	_row.visible = true
	_busy = false


## The picture as the screen shows it. The game draws in linear light; the graphics chip turns it into the colours of a file.
func _print() -> Image:
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var seen := get_tree().root.get_texture()
	var v := SubViewport.new()
	v.size = seen.get_size()
	v.disable_3d = true
	v.render_target_update_mode = SubViewport.UPDATE_ONCE
	var r := TextureRect.new()
	r.texture = seen
	r.size = v.size
	r.material = ShaderMaterial.new()
	r.material.shader = load("res://shaders/ui_picture.gdshader")
	v.add_child(r)
	add_child(v)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var img := v.get_texture().get_image()
	v.queue_free()
	if img:
		img.convert(Image.FORMAT_RGB8)
	return img


func _keep(img: Image) -> bool:
	if Keys.bot:
		return true                    # a test leaves nothing in anybody's folders
	var at := OS.get_system_dir(OS.SYSTEM_DIR_PICTURES)
	at = (at if at != "" else OS.get_user_data_dir()).path_join(FOLDER)
	DirAccess.make_dir_recursive_absolute(at)
	at = at.path_join("%s %s.png" % [Text.t(Game.here()), Time.get_datetime_string_from_system(false, true).replace(":", ".")])
	var said := [FAILED]
	var job := WorkerThreadPool.add_task(func() -> void: said[0] = img.save_png(at))
	while not WorkerThreadPool.is_task_completed(job):
		await get_tree().process_frame
	WorkerThreadPool.wait_for_task_completion(job)
	return said[0] == OK


## A flash of paper, and a small print of it slides in at the corner.
func _lay_down(img: Image, kept: bool) -> void:
	var flash := ColorRect.new()
	flash.color = Color(Ink.PAPER, 0.75)
	flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(flash)
	create_tween().tween_property(flash, "color:a", 0.0, 0.45).finished.connect(flash.queue_free)
	var small: Image = img.duplicate()
	small.resize(320, 320 * img.get_height() / img.get_width(), Image.INTERPOLATE_TRILINEAR)
	var card := Control.new()
	_card = card
	var sheet := ColorRect.new()
	sheet.color = Ink.PAPER
	sheet.position = Vector2(-10, -10)
	sheet.size = Vector2(small.get_size()) + Vector2(20, 20)
	card.add_child(sheet)
	var view := TextureRect.new()
	view.texture = ImageTexture.create_from_image(small)
	card.add_child(view)
	card.rotation = -0.03
	add_child(card)
	var said := Words.make("ui.picture.saved" if kept else "ui.picture.failed", 21, "text", "paper")
	said.position = Vector2(0, sheet.size.y + 4)
	card.add_child(said)
	card.position = Vector2(size.x - EDGE - sheet.size.x, size.y)
	var t := create_tween()
	t.tween_property(card, "position:y", size.y - EDGE - sheet.size.y - 96.0, 0.5).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	t.tween_interval(2.6)
	t.tween_property(card, "modulate:a", 0.0, 0.5)
	t.finished.connect(card.queue_free)


func back() -> void:
	if _busy and _since < 3.0:       # a window that is not drawn takes no pictures, but it can always be left
		return
	_give_back()
	if not Keys.bot:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	super()


## Camera, light and traveller as they were.
func _give_back() -> void:
	if _cam == null:
		return
	var w := World.current
	if is_instance_valid(_was) and _was.is_inside_tree():
		_was.make_current()
	_cam.queue_free()
	_cam = null
	if is_instance_valid(Main.it) and is_instance_valid(Main.it.quality):
		Main.it.quality.photograph(false)
	if w == null or not is_instance_valid(w) or w.player == null:
		return
	w.player.visible = true
	if _tried:
		_light(_look)
		if not _change.is_empty():
			w.sky.go_on(_change)


## ---- what the keys do, along the foot

func _make_row() -> void:
	_row = HBoxContainer.new()
	_row.add_theme_constant_override("separation", 12)
	_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pairs := [["move", "move"], ["look", "look"], ["use", "take"], ["ability", "self"]]
	if _hours.size() > 1:
		pairs.append(["map", "hour"])
	for p: Array in pairs:
		_say(p[0], "ui.picture." + p[1])
	_zoom_words = _say("", "ui.picture.zoom")
	_say("menu", "ui.foot.back")
	add_child(_row)
	_row.resized.connect(_lay)


func _say(action: String, key: String) -> Words:
	if action != "":
		_row.add_child(KeyCap.make(action, 30))
	var words := Words.make(key, 20, "text", "paper")
	_row.add_child(words)
	var gap := Control.new()
	gap.custom_minimum_size.x = 14
	_row.add_child(gap)
	return words


func _on_device(pad: bool) -> void:
	_zoom_words.key = "ui.picture.zoom_pad" if pad else "ui.picture.zoom"
	_lay.call_deferred()


func _lay() -> void:
	_row.position = Vector2((size.x - _row.size.x) * 0.5, size.y - EDGE - _row.size.y)
