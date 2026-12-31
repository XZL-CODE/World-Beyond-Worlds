class_name Grip
extends Control
## How long the hands still last: a thin ring beside the traveller, only while climbing and until they have rested. The first half minute of
## a climb it says nothing new, so it stays pale; nearly empty it turns vermilion.

const ROUND := 17.0
const BESIDE := Vector3(0.62, 1.05, 0.0)   ## from the traveller's feet, seen from the camera

var _shown := 0.0                    ## how visible it is
var _full := 1.0                     ## what it shows, eased


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	var w := World.current
	var p := w.player if w and is_instance_valid(w) else null
	var cam := get_viewport().get_camera_3d()
	var on := false
	if p and cam and not p.held and cam == p.cam:
		var now := p.wall.left() / Game.grip()
		_full = lerpf(_full, now, 1.0 - exp(-delta * 14.0))
		on = p.mode == Player.Mode.CLIMB or _full < 0.99
		var feet := p.figure.get_global_transform_interpolated().origin
		var at := feet + Basis(Vector3.UP, cam.global_rotation.y) * BESIDE
		if cam.is_position_behind(at):
			on = false
		else:
			position = cam.unproject_position(at).clamp(Vector2.ONE * 60.0, get_viewport_rect().size - Vector2.ONE * 60.0)
	_shown = move_toward(_shown, 1.0 if on else 0.0, delta * (5.0 if on else 2.5))
	visible = _shown > 0.0
	if visible:
		queue_redraw()


func _draw() -> void:
	var tone := Ink.light.lerp(Ink.SEAL, smoothstep(0.22, 0.12, _full))
	Ink.ring(self, Vector2.ZERO, Vector2.ONE * ROUND, 8.0, Color(Ink.dark, 0.20 * _shown))
	Ink.ring(self, Vector2.ZERO, Vector2.ONE * ROUND, 1.2, Color(Ink.light, 0.38 * _shown))
	if _full > 0.01:
		# from the top round to the right, and gone from there first
		Ink.stroke(self, Ink.oval(Vector2.ZERO, Vector2.ONE * ROUND, -PI * 0.5, -PI * 0.5 - TAU * minf(_full, 0.999), 48), 4.2, Color(tone, 0.95 * _shown))
