class_name Marker
extends Control
## The goal's place in the world: a small vermilion diamond on it, or at the edge of the screen with an arrow towards it.
## It steps back when the place is near, and when it has been looked at long enough.

const NEAR := 7.0
const RIM := Vector2(74, 96)
const CLEAR := 40.0                  ## how far from words the arrow stays

var words: Array[Rect2] = []         ## what is written along the top: the arrow passes below it
var aside: Array[Rect2] = []         ## what stands at the sides: the arrow passes above or below

var _at := Vector3.INF
var _for := ""
var _alpha := 0.0
var _seen := 0.0                     ## seconds it has been in the middle of the view
var _where := Vector2.ZERO
var _arrow := 0.0                    ## 1 at the edge of the screen
var _way := Vector2.RIGHT
var _past := 0.0                     ## the side on which it passes what stands there: -1 above, 1 below, 0 nothing in its way


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func aim(at: Vector3, about: String) -> void:
	if about != _for:
		_seen = 0.0
	_for = about
	_at = at


## How far the goal is, or -1 when it has no place.
func metres() -> float:
	if not _at.is_finite() or World.current == null or not is_instance_valid(World.current) or World.current.player == null:
		return -1.0
	return World.current.player.global_position.distance_to(_at)


func _process(delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	var far := metres()
	var to := 0.0
	if cam and far > NEAR:
		_find(cam)
		var off := (_where - size * 0.5).length() / size.y
		var reading := _arrow < 0.5 and (Ui.verses.busy or Ui.names.get_child_count() > 0)     # not in the middle of a poem or a name
		if not reading:                  # and what is not shown has not been looked at
			_seen = clampf(_seen + (delta if off < 0.2 and _arrow < 0.5 else -delta * 0.7), 0.0, 5.0)
		to = 1.0 if _seen < 3.5 and not reading else 0.0
	_alpha = move_toward(_alpha, to, delta * 2.2)
	if _alpha > 0.0 or visible:
		visible = _alpha > 0.0
		queue_redraw()


func _find(cam: Camera3D) -> void:
	var p := _at + Vector3.UP * 1.9
	var local := cam.global_transform.affine_inverse() * p
	var box := Rect2(RIM, size - RIM * 2.0)
	var on := Vector2.ZERO
	var outside := true
	if local.z < -0.1:
		on = cam.unproject_position(p)
		outside = not box.has_point(on) or words.any(func(r: Rect2) -> bool: return r.grow(10.0).has_point(on))
	var past := 0.0
	if outside:
		_way = Vector2(local.x, -local.y * (1.0 if local.z < 0.0 else 0.3))
		if local.z > 0.0 and absf(_way.x) < 0.2 * absf(local.z):
			_way.x = signf(_way.x + 0.001) * 0.2 * absf(local.z)
		_way = _way.normalized()
		var half := box.size * 0.5
		on = size * 0.5 + _way * minf(half.x / maxf(absf(_way.x), 0.001), half.y / maxf(absf(_way.y), 0.001))
		for r in words:
			# down in a slope beside them, so that it does not leap
			var beside := maxf(r.position.x - on.x, on.x - r.end.x)
			on.y = maxf(on.y, lerpf(r.end.y + CLEAR, RIM.y, smoothstep(CLEAR, CLEAR * 4.0, beside)))
		for r in aside:
			var g := r.grow(CLEAR)
			if g.has_point(on):
				# on the nearer side, and it changes sides late, so that it does not dance
				var off := (on.y - g.get_center().y) / g.size.y
				past = _past if _past != 0.0 and absf(off) < 0.15 else -1.0 if off < 0.0 else 1.0
				on.y = g.position.y if past < 0.0 else g.end.y
	_past = past
	_arrow = 1.0 if outside else 0.0
	_where = on


func _draw() -> void:
	if _alpha <= 0.0:
		return
	var breath := 0.0 if Ink.calm else sin(Time.get_ticks_msec() * 0.0022)
	var r := 8.5 + breath * 0.7
	for k: Array in [[7.0, 0.07], [4.5, 0.12], [2.2, 0.2]]:
		Ink.fill(self, Ink.diamond(_where, r + k[0]), Color(Ink.INK, k[1] * _alpha))
	Ink.fill(self, Ink.diamond(_where, r + 1.6), Color(Ink.PAPER, _alpha))
	Ink.fill(self, Ink.diamond(_where, r), Color(Ink.SEAL, _alpha))
	if _arrow > 0.5:
		var tip := _where + _way * 34.0
		var side := _way.orthogonal()
		var pts := PackedVector2Array([tip - _way * 11.0 + side * 10.0, tip, tip - _way * 11.0 - side * 10.0])
		Ink.stroke(self, pts, 6.0, Color(Ink.dark, 0.25 * _alpha))
		Ink.stroke(self, pts, 2.6, Color(Ink.light, _alpha))
