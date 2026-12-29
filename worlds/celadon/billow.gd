extends MeshInstance3D
## Soft mist in the shape of something: the bank under a cushion of pine, or the hand that comes for whoever falls.

const NEAR := 420.0                   ## metres after which nothing of it is seen

static var _bank: ArrayMesh
static var _palm: ArrayMesh

var holds := false                    ## the hand is there
var _on := 0.0


## What a cushion rides on. It belongs under its picture, which is larger than the model.
static func bank(seed_of: float) -> MeshInstance3D:
	if _bank == null:
		var all: Array[Vector4] = []
		for i in 9:
			var a := i * TAU / 9.0 + 0.2 * sin(i * 5.0)
			all.append(Vector4(cos(a) * 1.30, -0.50 - 0.07 * sin(i * 3.0), sin(a) * 1.30, 0.44 + 0.07 * cos(i * 4.0)))
		for i in 5:
			var a := i * TAU / 5.0 + 0.5
			all.append(Vector4(cos(a) * 0.75, -0.80, sin(a) * 0.75, 0.62))
		for i in 4:
			all.append(Vector4(0.2 + i * 0.42, -1.10 - i * 0.10, 0.1 + 0.12 * i, 0.46 - i * 0.07))
		_bank = _made(all, 0.6, 0.62)
	var m := _shown(_bank, AABB(Vector3(-4, -4, -4), Vector3(8, 6, 8)))
	m.rotation.y = seed_of
	m.visibility_range_end = NEAR
	return m


## An open palm with its fingers ahead (-z), where one is going, and the arm trailing away below.
func _init() -> void:
	if _palm == null:
		var all: Array[Vector4] = []
		for i in 5:
			all.append(Vector4(-0.10 + i * 0.05, -1.2 - i * 0.45, 0.7 + i * 0.36, 0.34 - i * 0.045))
		for i in 7:
			var a := i * TAU / 6.0
			all.append(Vector4(cos(a) * 0.80, -0.68, sin(a) * 0.80, 0.34) if i < 6 else Vector4(0, -0.80, 0, 0.46))
		for a: float in [-0.78, -0.27, 0.24, 0.74, 1.75]:
			for i in 7:
				var far := 1.15 + 1.25 * sin(i * 0.27) * (0.75 if a > 1.0 else 1.0)
				all.append(Vector4(sin(a) * far, -0.62 + 0.034 * i * i, -cos(a) * far, 0.27 - 0.012 * i))
		_palm = _made(all, 0.15, 0.6)
	mesh = _palm
	_dress(self, AABB(Vector3(-5, -5, -5), Vector3(10, 10, 10)))
	set_instance_shader_parameter("i_billow", Vector4(0, 1.6, -0.6, 1))
	top_level = true
	visible = false


## Closes softly under the feet, and opens again where it sets one down.
func follow(feet: Vector3, moves: Vector3, ahead: Vector3, delta: float) -> void:
	if holds:
		if not visible:
			global_position = feet + Vector3.DOWN * 2.5
			rotation.y = atan2(-ahead.x, -ahead.z)
			visible = true
		global_position = global_position.lerp(feet + moves / 9.0, 1.0 - exp(-delta * 9.0))
		rotation.y = lerp_angle(rotation.y, atan2(-ahead.x, -ahead.z), 1.0 - exp(-delta * 1.6))
	_on = move_toward(_on, 1.0 if holds else 0.0, delta * (1.6 if holds else 0.9))
	visible = _on > 0.0
	var open := 1.0 - smoothstep(0.0, 1.0, _on)
	set_instance_shader_parameter("i_billow", Vector4(1.0 - open, 1.0 + 0.7 * open, -0.6, 1))


## all: x, y, z and the width of each billow.
static func _made(all: Array[Vector4], flat: float, dense: float) -> ArrayMesh:
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var col := PackedColorArray()
	var idx := PackedInt32Array()
	for i in all.size():
		var b := all[i]
		var a := v.size()
		for k in 4:
			v.append(Vector3(b.x, b.y, b.z))
			uv.append(Vector2((k & 1) * 2 - 1, (k >> 1) * 2 - 1))
			col.append(Color(fposmod(i * 0.618, 1.0), b.w, flat, dense))
		idx.append_array([a, a + 1, a + 3, a, a + 3, a + 2])
	return Quads.from_arrays(v, idx, {Mesh.ARRAY_TEX_UV: uv, Mesh.ARRAY_COLOR: col})


static func _shown(of: ArrayMesh, room: AABB) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = of
	_dress(m, room)
	m.set_instance_shader_parameter("i_billow", Vector4(1, 1, -1.0, 0))
	return m


static func _dress(m: MeshInstance3D, room: AABB) -> void:
	m.material_override = Quads.mat("celadon_billow", 2)
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.custom_aabb = room
