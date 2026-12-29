extends Updraft
## A dust devil: rising air that is seen from the other end of the desert. It carries an umbrella far up and never moves from its place.

const ROUND := 28
const RINGS := 22

static var _funnel: ArrayMesh

var _dust: MeshInstance3D


func _init(r := 4.5, h := 55.0, s := 11.0) -> void:
	super(r, h, s)
	tint = Color(0.88, 0.74, 0.56)


func _ready() -> void:
	super()
	_look.set_instance_shader_parameter("i_dust", 1.0)
	if _funnel == null:
		_funnel = _turned()
	var w := radius * 3.2
	_dust = Quads.show(_funnel, "sandfall_devil", AABB(Vector3(-w, 0, -w), Vector3(w * 2.0, height * 1.1, w * 2.0)), 1)
	add_child(_dust)


func _process(delta: float) -> void:
	super(delta)
	_dust.visible = _blows > 0.0
	_dust.set_instance_shader_parameter("i_air", Vector4(radius, height, _blows, 1.0))


## Two tubes; the shader gives them their shape.
static func _turned() -> ArrayMesh:
	var uv := PackedVector2Array()
	var layer := PackedVector2Array()
	var idx := PackedInt32Array()
	for l in 2:
		for j in RINGS + 1:
			for i in ROUND + 1:
				if j < RINGS and i < ROUND:
					var a := uv.size()
					idx.append_array([a, a + 1, a + ROUND + 2, a, a + ROUND + 2, a + ROUND + 1])
				uv.append(Vector2(float(i) / ROUND, float(j) / RINGS))
				layer.append(Vector2(l, 0))
	var v := PackedVector3Array()
	v.resize(uv.size())
	return Quads.from_arrays(v, idx, {Mesh.ARRAY_TEX_UV: uv, Mesh.ARRAY_TEX_UV2: layer})
