extends CharacterBody3D
## Игрок: WASD + мышь. Head bob выключен (укачивание), FOV 70, спринт по Shift.

const WALK_SPEED := 3.2
const SPRINT_SPEED := 5.4
const MOUSE_SENSITIVITY := 0.0025
const MAX_PITCH := 1.4

@onready var camera: Camera3D = $Camera3D

var _pitch := 0.0

func _ready() -> void:
	add_to_group("player")
	if not TestHarness.test_mode:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		rotate_y(-event.relative.x * MOUSE_SENSITIVITY)
		_pitch = clampf(_pitch - event.relative.y * MOUSE_SENSITIVITY, -MAX_PITCH, MAX_PITCH)
		camera.rotation.x = _pitch
	elif event.is_action_pressed("ui_cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event is InputEventMouseButton and event.pressed \
			and event.button_index == MOUSE_BUTTON_LEFT \
			and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED \
			and not TestHarness.test_mode:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _physics_process(delta: float) -> void:
	var input_vec := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var dir := basis * Vector3(input_vec.x, 0.0, input_vec.y)
	if dir.length_squared() > 0.0:
		dir = dir.normalized()
	var speed := SPRINT_SPEED if Input.is_action_pressed("sprint") else WALK_SPEED
	velocity.x = dir.x * speed
	velocity.z = dir.z * speed
	if is_on_floor():
		velocity.y = 0.0
	else:
		velocity.y -= 9.8 * delta
	move_and_slide()
