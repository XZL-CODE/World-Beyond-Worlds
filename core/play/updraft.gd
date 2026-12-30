class_name Updraft
extends Node3D
## A column of rising air: an open umbrella is lifted in it, and kept in it until its owner pushes forward.

const STROKES := 44
const ALONG := 26
const PETALS := 46
const PUFFS := 16

static var _mesh: ArrayMesh

var radius := 3.0
var height := 24.0
var strength := 9.0                  ## metres per second at the bottom
var on := true
var still := false                   ## it does not rise: over a small place high up it takes an umbrella's speed away, so that anybody can land there
var tint := Color(0.93, 0.90, 0.84)  ## of the petals or leaves it carries

var _look: MeshInstance3D
var _blows := 1.0


func _init(r := 3.0, h := 24.0, s := 9.0) -> void:
	radius = r
	height = h
	strength = s


func _ready() -> void:
	if _mesh == null:
		_mesh = _strokes()
	var w := radius * 1.6
	_look = Quads.show(_mesh, "updraft", AABB(Vector3(-w, 0, -w), Vector3(w * 2.0, height, w * 2.0)), 2)
	_look.layers = World.GUIDE
	add_child(_look)
	_look.set_instance_shader_parameter("i_tint", tint)
	_blows = 1.0 if on else 0.0


func _exit_tree() -> void:
	Sound.loop("updraft", 0.0, self)


func _process(delta: float) -> void:
	_blows = move_toward(_blows, 1.0 if on else 0.0, delta * 0.8)
	_look.visible = _blows > 0.0
	_look.set_instance_shader_parameter("i_air", Vector4(radius, height, _blows * (0.35 if still else 1.0), clampf(strength / 9.0, 0.5, 1.8) * 24.0 / maxf(height, 8.0)))
	var p := World.current.player if World.current else null
	if p:
		var d := p.global_position - global_position
		var up := clampf(d.y, 0.0, height)
		var far := Vector3(d.x, d.y - up, d.z).length()
		Sound.loop("updraft", _blows * smoothstep(34.0, radius, far), self)


func _physics_process(delta: float) -> void:
	var p := World.current.player if World.current else null
	if p == null or not on:
		return
	var lift := pull(p.global_position)
	if lift <= 0.0:
		return
	p.lift(lift, Vector3(global_position.x - p.global_position.x, 0, global_position.z - p.global_position.z), still)
	if p.mode == Player.Mode.GLIDE:
		# rising air carries the umbrella instead of its own speed, so one can circle in it; pushing forward leads out
		var slow := exp(-delta * (0.6 if Keys.move().y > 0.5 else 2.0))
		p.velocity.x *= slow
		p.velocity.z *= slow


## How fast the air rises at a place in the world, 0 outside.
func pull(at: Vector3) -> float:
	var d := at - global_position
	if d.y < -0.6 or d.y > height or Vector2(d.x, d.z).length() > radius:
		return 0.0
	var k := clampf(d.y / height, 0.0, 1.0)
	return strength * lerpf(1.0, 0.55, k) * smoothstep(1.0, 0.86, k)


static func _strokes() -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var kind := PackedVector2Array()
	var col := PackedColorArray()
	var idx := PackedInt32Array()
	for i in PUFFS:
		# soft bodies of mist, drawn first: by them the place is seen from afar
		var c := Color((i + 0.5) / PUFFS, rng.randf(), rng.randf(), rng.randf())
		var a := uv.size()
		for k in 4:
			uv.append(Vector2((k & 1) * 2 - 1, (k >> 1) * 2 - 1))
			kind.append(Vector2(2, 0))
			col.append(c)
		idx.append_array([a, a + 1, a + 3, a, a + 3, a + 2])
	for i in STROKES:
		var c := Color(rng.randf(), rng.randf(), rng.randf(), rng.randf())
		for j in ALONG + 1:
			for side: float in [-1.0, 1.0]:
				uv.append(Vector2(float(j) / ALONG, side))
				kind.append(Vector2.ZERO)
				col.append(c)
			if j < ALONG:
				var a := uv.size() - 2
				idx.append_array([a, a + 1, a + 3, a, a + 3, a + 2])
	for i in PETALS:
		var c := Color(rng.randf(), rng.randf(), rng.randf(), rng.randf())
		var a := uv.size()
		for k in 4:
			uv.append(Vector2((k & 1) * 2 - 1, (k >> 1) * 2 - 1))
			kind.append(Vector2(1, 0))
			col.append(c)
		idx.append_array([a, a + 1, a + 3, a, a + 3, a + 2])
	v.resize(uv.size())
	return Quads.from_arrays(v, idx, {Mesh.ARRAY_TEX_UV: uv, Mesh.ARRAY_TEX_UV2: kind, Mesh.ARRAY_COLOR: col})
