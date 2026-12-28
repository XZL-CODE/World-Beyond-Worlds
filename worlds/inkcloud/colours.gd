class_name InkColours
extends Node3D
## Where the painting has its colours. Keeps a map (1 = still ink) and hands it to every shader as g_hush, so rock, moss, trees and
## water show their pigments only inside it; mixes azurite and malachite into the rock as the last hour comes.

const SIZE := 128
const SPAN := 1536.0
const AZURITE := {rock_warm = Vector3(0.250, 0.390, 0.290), rock_cool = Vector3(0.040, 0.135, 0.235), rock_seam = Vector3(0.500, 0.350, 0.150)}
const INK := {rock_warm = Vector3(0.360, 0.355, 0.340), rock_cool = Vector3(0.118, 0.125, 0.138), rock_seam = Vector3(0.420, 0.400, 0.360)}

var _ink := PackedByteArray()        ## what the traveller has done
var _map: ImageTexture
var _whole := 0.0                    ## the last hour colours everything
var _shown := -1.0


func _ready() -> void:
	name = "Colours"
	_ink.resize(SIZE * SIZE)
	_ink.fill(255)
	_map = ImageTexture.create_from_image(Image.create_from_data(SIZE, SIZE, false, Image.FORMAT_L8, _ink))
	RenderingServer.global_shader_parameter_set("g_hush", _map)
	_mix(0.0)


## How much colour is here, 0..1.
func at(p: Vector3) -> float:
	var c := clampi(int((p.x / SPAN + 0.5) * SIZE), 0, SIZE - 1) + clampi(int((p.z / SPAN + 0.5) * SIZE), 0, SIZE - 1) * SIZE
	return maxf(_whole, 1.0 - _ink[c] / 255.0)


## A ring of colour opens to `radius` and stays.
func open(where: Vector3, radius: float, seconds: float) -> void:
	var t := create_tween()
	t.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	t.tween_method(func(r: float) -> void: _wash(where, r), 0.0, radius, seconds)


func _wash(where: Vector3, radius: float) -> void:
	var cell := SPAN / SIZE
	var c := Vector2(where.x, where.z) / cell + Vector2.ONE * (SIZE * 0.5 - 0.5)
	var r := radius / cell
	for j in range(maxi(0, int(c.y - r) - 1), mini(SIZE, int(c.y + r) + 3)):
		for i in range(maxi(0, int(c.x - r) - 1), mini(SIZE, int(c.x + r) + 3)):
			var k := j * SIZE + i
			var gone := int(255.0 * clampf((Vector2(i, j).distance_to(c) - r) * 0.7 + 0.5, 0.0, 1.0))
			if gone < _ink[k]:
				_ink[k] = gone
	_upload()


## mineral: how far the whole sheet is coloured by the hour itself.
func follow(mineral: float) -> void:
	if absf(mineral - _shown) < 0.004:
		return
	_mix(mineral)
	_shown = mineral
	_whole = smoothstep(0.15, 0.9, mineral)
	_upload()


func _upload() -> void:
	var img := Image.create_from_data(SIZE, SIZE, false, Image.FORMAT_L8, _ink)
	if _whole > 0.0:
		img.adjust_bcs(1.0 - _whole, 1.0, 1.0)
	_map.update(img)


func _mix(k: float) -> void:
	for c: String in INK:
		var from: Vector3 = INK[c]
		RenderingServer.global_shader_parameter_set("g_" + c, from.lerp(AZURITE[c], smoothstep(0.1, 0.9, k)))
