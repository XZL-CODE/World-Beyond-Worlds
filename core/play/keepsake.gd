class_name Keepsake
extends Node3D
## A bottle, shell or teacup with a small world inside. E steps into it.

const NEAR := 14.0                   ## metres at which it is told what this is
const GLOW := Color(1.0, 0.72, 0.42)
const ROOM := {bottle = 1.25, shell = 0.8, teacup = 1.55, music_box = 1.0}     ## how wide the land inside may be

var id := ""
var world: World
var prop := "bottle"
var depth := 1
var spot: Spot

var _inside := Vector3(0, 0.42, 0)
var _tiny: MeshInstance3D
var _light: OmniLight3D
var _gleam: MeshInstance3D
var _done := false


func _init(keep_id := "", model := "bottle", how_deep := 1) -> void:
	id = keep_id
	name = "Keep_" + keep_id
	prop = model
	depth = how_deep


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_done = Game.has("keep", id)
	if PropData.exists(prop):
		var p := Prop.make(prop)
		add_child(p)
		_inside = p.data.marks.get("inside", Transform3D(Basis(), _inside)).origin
	_tiny = MeshInstance3D.new()
	_tiny.mesh = _landscape(hash(id))
	_tiny.position = _inside
	_tiny.scale = Vector3.ONE * float(ROOM.get(prop, 1.0))
	_tiny.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_tiny)
	_light = OmniLight3D.new()
	_light.light_color = GLOW
	_light.omni_range = 3.2
	_light.light_energy = 0.3
	_light.position = _inside + Vector3.UP * 0.3
	_light.distance_fade_enabled = true
	_light.distance_fade_begin = 25.0
	add_child(_light)
	_gleam = Fx.gleam(Color(GLOW, 0.5 if _done else 0.3), 0.8, 0.0)
	_gleam.position = _inside
	add_child(_gleam)
	spot = Spot.new("ui.use.enter", 2.2, _enter)
	add_child(spot)


## The little world turns, slower than a clock hand can be seen to.
func _process(delta: float) -> void:
	_tiny.rotation.y += delta * 0.12
	if not _done:
		_light.light_energy = 0.22 + 0.14 * sin(Sky3D.clock * 1.4)
		if world and world.player and not world.player.held and world.near(global_position, NEAR):
			world.tip("keep")


## Down into it. Without a world to enter the camera comes back.
func _enter() -> void:
	var who := world.player
	who.hold(true)
	Ui.quiet(true)
	who.figure.play("bow")
	Sound.play("keepsake_in", global_position)
	Fx.burst("light", _tiny.global_position, {size = 0.6, speed = 0.7})
	var at := _tiny.global_position
	var away := (who.cam.global_position - at).normalized()
	var near := Transform3D(Basis(), at + (away + Vector3.UP * 0.5).normalized() * 0.9).looking_at(at)
	var deep := Transform3D(Basis(), at + (away + Vector3.UP * 0.35).normalized() * 0.16).looking_at(at)
	who.cam.shot(who.cam.global_transform, near, 0.9, 44.0)
	await get_tree().create_timer(0.9, false).timeout
	who.cam.shot(near, deep, 0.9, 62.0)
	create_tween().tween_property(world.post, "passing", 1.0, 0.8)
	await get_tree().create_timer(0.8, false).timeout
	if Main.it and Main.it.has_method("enter_mote"):
		await Main.it.call("enter_mote", self)
		return
	world.post.passing = 0.0
	who.cam.release(0.9)
	Ui.quiet(false)
	who.hold(false)


## An island a hand wide: water, a shore, a hill, a peak and some trees, different for every keepsake.
static func _landscape(seed_value: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var noise := FastNoiseLite.new()
	noise.seed = seed_value & 0xFFFF
	noise.frequency = 9.0
	var peak := Vector2.from_angle(rng.randf() * TAU) * 0.03
	var tall := rng.randf_range(0.06, 0.11)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var height := func(p: Vector2) -> float:
		var r := p.length() / 0.13
		return tall * exp(-(p - peak).length_squared() / 0.0011) + 0.032 * (1.0 - r * r * 1.7) + noise.get_noise_2d(p.x, p.y) * 0.022
	const RINGS := 9
	const SIDES := 26
	for i in RINGS:
		for j in SIDES:
			for q: Vector2i in [Vector2i(0, 0), Vector2i(1, 1), Vector2i(1, 0), Vector2i(0, 0), Vector2i(0, 1), Vector2i(1, 1)]:
				var p := Vector2.from_angle(-TAU * (j + q.y) / SIDES) * 0.13 * (i + q.x) / RINGS
				var h: float = height.call(p)
				var wet := h <= 0.0
				var c := Color(0.025, 0.15, 0.19) if wet else (Color(0.46, 0.37, 0.23) if h < 0.006 else (Color(0.13, 0.20, 0.06) if h < 0.045 else Color(0.20, 0.18, 0.17)))
				st.set_color(c)
				st.set_uv2(Vector2(1.0 if wet else 0.0, 0))
				st.add_vertex(Vector3(p.x, maxf(h, 0.0), p.y))
	for n in 7:
		var p := Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(0.03, 0.085)
		var h: float = height.call(p)
		if h > 0.008:
			var s := rng.randf_range(0.010, 0.017)
			for j in 5:
				st.set_color(Color(0.03, 0.09, 0.05))
				st.set_uv2(Vector2.ZERO)
				var a := Vector2.from_angle(-TAU * j / 5) * s * 0.55
				var b := Vector2.from_angle(-TAU * (j + 1) / 5) * s * 0.55
				st.add_vertex(Vector3(p.x + a.x, h, p.y + a.y))
				st.add_vertex(Vector3(p.x, h + s * 1.9, p.y))
				st.add_vertex(Vector3(p.x + b.x, h, p.y + b.y))
	st.generate_normals()
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/fx_tiny.gdshader")
	st.set_material(mat)
	return st.commit()
