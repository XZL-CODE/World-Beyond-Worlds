class_name LandData
extends Resource
## The baked shape of one world: a heightfield, what covers it, and where things stand.
## Written by tools/bake/*.py, packed by tools/pack_land.gd.

@export var span := 1536.0            ## metres across
@export var size := 2049              ## samples across
@export var low := 0.0                ## metres at height 0
@export var high := 1.0               ## metres at height 1
@export var height: Image             ## 16 bit, one channel
@export var mask: Image               ## r worn path, g lushness, b sand or drift, a sky seen
@export var lists: Dictionary = {}    ## name -> PackedFloat32Array, eight per item: x y z yaw scale tilt_x tilt_z variant
@export var places: Dictionary = {}   ## name -> {p = Vector3, yaw = float, ...}
@export var lines: Dictionary = {}    ## name -> PackedVector3Array

var heights: PackedFloat32Array       ## metres, row by row from the north-west corner
var cell := 0.75


func unpack() -> void:
	if heights.size() == size * size:
		return
	cell = span / (size - 1)
	var img: Image = height.duplicate()
	img.convert(Image.FORMAT_RF)
	heights = img.get_data().to_float32_array()
	var k := high - low
	for i in heights.size():
		heights[i] = heights[i] * k + low


## Height of the ground, the same two triangles per cell that the collider uses.
func y_at(x: float, z: float) -> float:
	var u := clampf((x / span + 0.5) * (size - 1), 0.0, size - 1.001)
	var v := clampf((z / span + 0.5) * (size - 1), 0.0, size - 1.001)
	var i := int(u)
	var j := int(v)
	var fx := u - i
	var fz := v - j
	var k := j * size + i
	return lerpf(lerpf(heights[k], heights[k + 1], fx), lerpf(heights[k + size], heights[k + size + 1], fx), fz)


func ground(x: float, z: float) -> Vector3:
	return Vector3(x, y_at(x, z), z)


func normal_at(x: float, z: float, e := 0.8) -> Vector3:
	return Vector3(y_at(x - e, z) - y_at(x + e, z), 2.0 * e, y_at(x, z - e) - y_at(x, z + e)).normalized()


func mask_at(x: float, z: float) -> Color:
	var n := mask.get_width()
	return mask.get_pixel(clampi(int((x / span + 0.5) * n), 0, n - 1), clampi(int((z / span + 0.5) * n), 0, n - 1))


func place(name: String) -> Vector3:
	return places[name].p


## No tree of these lists stands within so many metres of these places: x, z, metres.
func bare(names: Array[String], places: Array[Vector3]) -> void:
	for list in names:
		var a: PackedFloat32Array = lists.get(list, PackedFloat32Array())
		var left := PackedFloat32Array()
		for k in range(0, a.size(), 8):
			if not places.any(func(p: Vector3) -> bool: return Vector2(a[k] - p.x, a[k + 2] - p.y).length() < p.z):
				left.append_array(a.slice(k, k + 8))
		lists[list] = left


## Transforms of a scatter list, optionally one variant only.
func transforms(name: String, variant := -1) -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	var a: PackedFloat32Array = lists.get(name, PackedFloat32Array())
	for k in range(0, a.size(), 8):
		if variant >= 0 and int(a[k + 7]) != variant:
			continue
		out.append(row(a, k))
	return out


static func row(a: PackedFloat32Array, k: int) -> Transform3D:
	var b := Basis(Vector3.RIGHT, a[k + 5]) * Basis(Vector3.BACK, a[k + 6]) * Basis(Vector3.UP, a[k + 3])
	return Transform3D(b.scaled(Vector3.ONE * a[k + 4]), Vector3(a[k], a[k + 1], a[k + 2]))
