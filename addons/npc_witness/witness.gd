extends RefCounted
## Sample the actor and the action independently, before moving or deleting the prop.
## World positions are in metres. Pass the *forward vector*, not a Euler rotation.

enum Sight { CLEAR, INVALID, TOO_FAR, OUTSIDE_CONE, BLOCKED }
enum Reaction { IGNORE, INVESTIGATE, ASK_ACTOR }

class Observation:
	var actor: Sight
	var action: Sight

	func _init(actor_sight: Sight, action_sight: Sight) -> void:
		actor = actor_sight
		action = action_sight

	func reaction() -> Reaction:
		if action != Sight.CLEAR:
			return Reaction.IGNORE
		if actor != Sight.CLEAR:
			return Reaction.INVESTIGATE
		return Reaction.ASK_ACTOR

var reach := 6.0
var field_of_view := 100.0
## Shorten each ray at the target so a surface touching it does not hide it.
var surface_margin := 0.002

func observe(eye: Vector3, forward: Vector3, actor: Vector3, action: Vector3,
		is_blocked := Callable()) -> Observation:
	return Observation.new(
		trace(eye, forward, actor, is_blocked),
		trace(eye, forward, action, is_blocked)
	)

## An empty callback tests range and angle only. Otherwise return true on obstruction.
func trace(eye: Vector3, forward: Vector3, point: Vector3, is_blocked := Callable()) -> Sight:
	if not eye.is_finite() or not point.is_finite() or not forward.is_finite():
		return Sight.INVALID
	if not is_finite(reach) or reach <= 0.0 or not is_finite(surface_margin) or surface_margin < 0.0:
		return Sight.INVALID
	if not is_finite(field_of_view) or field_of_view <= 0.0 or field_of_view > 360.0:
		return Sight.INVALID
	var axis := forward.normalized()
	var delta := point - eye
	var distance := delta.length()
	if not axis.is_normalized() or not is_finite(distance) or distance < 0.00001:
		return Sight.INVALID
	if distance > reach:
		return Sight.TOO_FAR
	var direction := delta / distance
	if axis.dot(direction) < cos(deg_to_rad(field_of_view * 0.5)) - 0.000001:
		return Sight.OUTSIDE_CONE
	if not is_blocked.is_null():
		if not is_blocked.is_valid():
			return Sight.INVALID
		var end := point - direction * minf(surface_margin, distance * 0.5)
		var hit: Variant = is_blocked.call(eye, end)
		if typeof(hit) != TYPE_BOOL:
			return Sight.INVALID
		if hit:
			return Sight.BLOCKED
	return Sight.CLEAR

## Use static world-space boxes when no live physics space is available.
static func boxes(bounds: Array[AABB]) -> Callable:
	return func(start: Vector3, end: Vector3) -> bool:
		for box in bounds:
			if box.has_point(start) or box.intersects_segment(start, end) != null:
				return true
		return false

## Call in _physics_process with a current space. Only bodies on the mask block sight.
## Exclude the observer, actor and prop if they share a layer with walls.
static func physics(space: PhysicsDirectSpaceState3D, wall_mask: int,
		exclude: Array[RID] = []) -> Callable:
	return func(start: Vector3, end: Vector3) -> bool:
		if not is_instance_valid(space):
			return true
		var query := PhysicsRayQueryParameters3D.create(start, end, wall_mask, exclude)
		query.hit_from_inside = true
		return not space.intersect_ray(query).is_empty()
