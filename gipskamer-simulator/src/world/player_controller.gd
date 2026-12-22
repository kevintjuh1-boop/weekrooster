class_name PlayerController
extends CharacterBody3D
## First-person besturing met kijk-gebaseerde interactie.

signal focus_changed(label: String)
signal interacted(id: String, node: Node)
signal footstep

const SPEED: float = 2.3
const RUN: float = 4.0

var active: bool = false:
	set(v):
		active = v
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if v else Input.MOUSE_MODE_VISIBLE
var sensitivity: float = 0.0022
var invert_y: bool = false
var cam: Camera3D
var _ray: RayCast3D
var _focus: Node
var _yaw: float = 0.0
var _pitch: float = 0.0
var _bob: float = 0.0
var _step: float = 0.0

func _ready() -> void:
	var cs: CollisionShape3D = CollisionShape3D.new(); var c: CapsuleShape3D = CapsuleShape3D.new(); c.radius = 0.24; c.height = 1.75; cs.shape = c; cs.position.y = 0.875; add_child(cs)
	cam = Camera3D.new(); cam.position.y = 1.66; cam.fov = 72.0; cam.near = 0.03; cam.far = 160.0; add_child(cam)
	_ray = RayCast3D.new(); _ray.target_position = Vector3(0, 0, -2.4); _ray.collision_mask = 1 | 2; _ray.hit_from_inside = false; _ray.collide_with_areas = true; _ray.add_exception(self); cam.add_child(_ray)
	collision_layer = 4; collision_mask = 1

func face(yaw: float, pitch: float = 0.0) -> void:
	_yaw = yaw; _pitch = pitch; _apply()

func _apply() -> void:
	rotation.y = _yaw; cam.rotation.x = _pitch

func _unhandled_input(e: InputEvent) -> void:
	if not active:
		return
	if e is InputEventMouseMotion:
		var m: Vector2 = (e as InputEventMouseMotion).screen_relative
		_yaw -= m.x * sensitivity; _pitch = clampf(_pitch - m.y * sensitivity * (-1.0 if invert_y else 1.0), -1.45, 1.45); _apply()
	elif e.is_action_pressed("interact") and _focus != null:
		interacted.emit(String(_focus.get_meta("interact")), _focus)

func _physics_process(delta: float) -> void:
	var v: Vector3 = Vector3.ZERO
	if active:
		var i: Vector2 = Input.get_vector("left", "right", "forward", "back")
		v = (global_basis * Vector3(i.x, 0, i.y)).normalized() * minf(1.0, i.length()) * (RUN if Input.is_action_pressed("run") else SPEED)
	velocity.x = lerpf(velocity.x, v.x, 1.0 - exp(-12.0 * delta)); velocity.z = lerpf(velocity.z, v.z, 1.0 - exp(-12.0 * delta))
	velocity.y = -0.5 if is_on_floor() else velocity.y - 9.8 * delta
	move_and_slide()
	var sp: float = Vector2(velocity.x, velocity.z).length()
	_bob += sp * delta * 4.4; cam.position.y = 1.66 + sin(_bob) * 0.012 * minf(1.0, sp / SPEED)
	_step += sp * delta
	if _step > 0.72:
		_step = 0.0; footstep.emit()
	_update_focus()

## Richten: aanwijsbare dingen (laag 2) achter alleen muren en deuren (laag 4). Meubels tellen niet mee: hun botsblok is grover dan ze
## eruitzien, en wie op het bed ligt, ligt in dat blok.
const SIGHT: int = 2 | 8

func _aim(off: Vector2, reach: float) -> Node:
	var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(cam.global_position, cam.global_transform * (Vector3(off.x, off.y, -1.0).normalized() * reach), SIGHT, [get_rid()]); q.collide_with_areas = true
	var h: Dictionary = get_world_3d().direct_space_state.intersect_ray(q); var c: Node = h.get("collider") as Node
	return c if c != null and c.has_meta("interact") else null

func _update_focus() -> void:
	var f: Node = null
	if active: f = _aim(Vector2.ZERO, _ray.target_position.length())
	if active and f == null:   # net ernaast gericht telt ook: eerst krap, dan ruimer
		for r: float in [0.035, 0.07]:
			for k: int in 8:
				f = _aim(Vector2.from_angle(TAU * k / 8.0) * r, _ray.target_position.length())
				if f != null: break
			if f != null: break
	if f != _focus:
		_focus = f; focus_changed.emit(String(f.get_meta("label")) if f != null else "")
