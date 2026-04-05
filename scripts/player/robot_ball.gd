extends CharacterBody3D
## Flying robot ball: free 3D flight with a enforced minimum clearance above the floor (never rests on it).

@export var ball_radius: float = 0.5
## Gap between the bottom of the sphere and the floor surface.
@export var min_clearance_above_floor: float = 0.35
@export var fly_speed: float = 14.0
@export var acceleration: float = 32.0
@export var drag: float = 6.0
@export var look_sensitivity: float = 0.0022

@export_group("Floor probe")
@export var floor_ray_length: float = 256.0
## Physics layers the floor probe hits (should include your ground/static floor layer).
@export_flags_3d_physics var floor_collision_mask: int = 1

@onready var _camera_pivot: Node3D = $CameraPivot

func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		rotate_y(-event.relative.x * look_sensitivity)
		_camera_pivot.rotate_x(-event.relative.y * look_sensitivity)
		_camera_pivot.rotation.x = clampf(_camera_pivot.rotation.x, deg_to_rad(-75.0), deg_to_rad(75.0))
	elif event.is_action_pressed("toggle_mouse_capture"):
		Input.mouse_mode = (
			Input.MOUSE_MODE_VISIBLE
			if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
			else Input.MOUSE_MODE_CAPTURED
		)


func _physics_process(delta: float) -> void:
	var input_vec := Vector3(
		Input.get_axis(&"strafe_left", &"strafe_right"),
		Input.get_axis(&"fly_down", &"fly_up"),
		Input.get_axis(&"move_back", &"move_forward")
	)

	var cam_basis := _camera_pivot.global_transform.basis
	var forward := (-cam_basis.z).normalized()
	var right := cam_basis.x.normalized()
	var wish := forward * input_vec.z + right * input_vec.x + Vector3.UP * input_vec.y
	if wish.length_squared() > 1.0:
		wish = wish.normalized()

	var target := wish * fly_speed
	var horizontal := Vector3(velocity.x, 0.0, velocity.z)
	var vertical := Vector3(0.0, velocity.y, 0.0)

	if wish.length_squared() > 0.0001:
		horizontal = horizontal.move_toward(Vector3(target.x, 0.0, target.z), acceleration * delta)
		vertical = vertical.move_toward(Vector3(0.0, target.y, 0.0), acceleration * delta)
	else:
		horizontal = horizontal.move_toward(Vector3.ZERO, drag * delta)
		vertical = vertical.move_toward(Vector3.ZERO, drag * delta)

	velocity = horizontal + vertical
	move_and_slide()
	_enforce_min_height_above_floor()


func _enforce_min_height_above_floor() -> void:
	var space := get_world_3d().direct_space_state
	var from := global_position
	var to := from + Vector3.DOWN * floor_ray_length
	var query := PhysicsRayQueryParameters3D.create(from, to)
	query.collision_mask = floor_collision_mask
	query.exclude = [self]
	var hit := space.intersect_ray(query)
	if hit.is_empty():
		return

	var floor_y: float = hit.position.y
	var min_center_y: float = floor_y + ball_radius + min_clearance_above_floor
	if global_position.y < min_center_y:
		global_position.y = min_center_y
		if velocity.y < 0.0:
			velocity.y = 0.0
