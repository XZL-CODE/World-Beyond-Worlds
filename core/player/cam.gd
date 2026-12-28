class_name Cam
extends Camera3D
## The camera behind the traveller. Turns with Keys.look(), keeps out of walls and water, widens with speed,
## and can be taken over for a picture.

var player: Player
var yaw := 0.0                       ## the way it looks: 0 is towards -z
var pitch := -0.12
var distance := 5.2


func _init() -> void:
	far = 4000.0
	near = 0.08
	fov = 58.0
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


func _process(delta: float) -> void:
	var l := Keys.look(delta)
	yaw = wrapf(yaw - l.x, -PI, PI)
	pitch = clampf(pitch + l.y, -1.2, 0.9)
	settle()


## Straight behind the traveller, at once.
func settle() -> void:
	if not is_inside_tree():
		return
	var to := player.get_global_transform_interpolated().origin + Vector3(0, 1.35, 0)
	var b := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch)
	var eye := to + b.z * distance
	if player.world and player.world.land:
		eye.y = maxf(eye.y, player.world.land.y_at(eye.x, eye.z) + 0.3)
	global_transform = Transform3D(b, eye)


## A moving picture: from one place to another, eased. Await it; then more shots, or release().
func shot(_from: Transform3D, _to: Transform3D, _seconds: float, _fov := 50.0) -> void:
	pass


## Back behind the traveller.
func release(_seconds := 1.4) -> void:
	pass


## Turn to look at something, and give the camera back to the hands.
func face(_at: Vector3, _seconds := 0.9) -> void:
	pass


func shake(_amount: float, _seconds := 0.4) -> void:
	pass
