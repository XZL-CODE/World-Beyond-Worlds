extends RefCounted
## What the traveller's body can feel around it: steps to walk up, ledges to climb, how steep the ground is, how far down.

const STEEP := 0.695                 ## upward part of the normal at 46 degrees

var body: CharacterBody3D
var land: LandData
var _try := PhysicsTestMotionParameters3D.new()
var _hit := PhysicsTestMotionResult3D.new()
var _ray := PhysicsRayQueryParameters3D.new()


func _init(of: CharacterBody3D) -> void:
	body = of
	_try.margin = 0.01
	_ray.collision_mask = body.collision_mask
	_ray.exclude = [body.get_rid()]


## Where the body would stand after going up, ahead and down again, or INF: a step or a ledge no higher than reach.
func rise(from: Vector3, dir: Vector3, reach: float, ahead: float, least_up := 0.55) -> Vector3:
	var up := _go(from, Vector3.UP * (reach + 0.04))
	var over := _go(up, dir * ahead)
	if (over - up).dot(dir) < ahead * 0.6:
		return Vector3.INF
	var down := _go(over, Vector3.DOWN * (over.y - from.y))
	if _hit.get_collision_count() == 0 or _hit.get_collision_normal().y < least_up:
		return Vector3.INF
	return down


## Over something low and narrow, a root or a lip of rock, to where nothing is in the way: at the same height, or INF.
func over(from: Vector3, dir: Vector3, reach: float, ahead: float) -> Vector3:
	var up := _go(from, Vector3.UP * (reach + 0.04))
	var there := _go(up, dir * ahead)
	if (there - up).dot(dir) < ahead * 0.95:
		return Vector3.INF
	return _go(there, Vector3.DOWN * (there.y - from.y))


## Like rise, for a real climb: the top must be broad enough to stand on, so nobody vaults a railing into the sea.
func ledge(from: Vector3, dir: Vector3, reach: float, ahead := 0.5) -> Vector3:
	var top := rise(from, dir, reach, ahead, STEEP)
	if top == Vector3.INF or top.y - from.y < 0.2:
		return Vector3.INF
	var beyond := top + dir * 0.3
	var hit := cast(beyond + Vector3.UP * 0.6, beyond + Vector3.DOWN * 0.5)
	if hit.is_empty() or (land and top.y < land.y_at(top.x, top.z) + 0.15 and land.normal_at(top.x, top.z, 0.6).y < STEEP):
		return Vector3.INF
	return top


## Metres of air under the feet, up to a limit.
func drop(most := 6.0) -> float:
	var from := body.global_position + Vector3.UP * 0.2
	var hit := cast(from, from + Vector3.DOWN * (most + 0.2))
	return most if hit.is_empty() else maxf(0.0, from.y - hit.position.y - 0.2)


## The lie of the ground underfoot, over a stride rather than a pebble.
func normal(floor_body: Object, ground: Object) -> Vector3:
	if land and floor_body == ground:
		return land.normal_at(body.global_position.x, body.global_position.z, 0.75)
	return body.get_floor_normal()


func cast(from: Vector3, to: Vector3) -> Dictionary:
	_ray.from = from
	_ray.to = to
	return body.get_world_3d().direct_space_state.intersect_ray(_ray)


func _go(from: Vector3, motion: Vector3) -> Vector3:
	_try.from = Transform3D(body.global_basis, from)
	_try.motion = motion
	PhysicsServer3D.body_test_motion(body.get_rid(), _try, _hit)
	return from + _hit.get_travel()
