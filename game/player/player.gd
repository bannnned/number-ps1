extends CharacterBody3D
## Игрок: WASD + мышь. Head bob выключен (укачивание), FOV 70, спринт по Shift.

const WALK_SPEED := 3.2
const SPRINT_SPEED := 5.4
const MOUSE_SENSITIVITY := 0.0025
const MAX_PITCH := 1.4

const STEP_RATE := 22050
var _step_player: AudioStreamPlayer
var _step_accum := 0.0
var _step_stream_a: AudioStream = null
var _step_stream_b: AudioStream = null

@onready var camera: Camera3D = $Camera3D

var _pitch := 0.0
var _near_interactable: Node = null

## Финальная механика «не обернись» (сцена 13): мышь сопротивляется,
## отклонение от стартового ракурса фиксируется, сцена решает исход.
var finale_mode := false
var yaw_dev := 0.0
var _finale_yaw0 := 0.0

func set_finale(on: bool) -> void:
	finale_mode = on
	if on:
		_finale_yaw0 = rotation.y
		yaw_dev = 0.0
		if Phone.is_open:
			Phone.toggle()
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _ready() -> void:
	add_to_group("player")
	if not TestHarness.test_mode:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_build_steps()

func _build_steps() -> void:
	# Шаги: реальные записи (CC0) с рандомом, синтез — fallback.
	var variants: Array[String] = [
		"res://assets/sfx/bonus_footstep_concrete_01.ogg",
		"res://assets/sfx/bonus_footstep_concrete_02.ogg",
	]
	_step_stream_a = load(variants[0])
	_step_stream_b = load(variants[1])
	if _step_stream_a == null or _step_stream_b == null:
		_build_steps_synthetic()
		return
	_step_player = AudioStreamPlayer.new()
	_step_player.volume_db = -9.0
	add_child(_step_player)

func _build_steps_synthetic() -> void:
	# Fallback: синтез шороха + щелчка пятки.
	var rate := 22050
	var n := int(rate * 0.16)
	var samples := PackedFloat32Array()
	samples.resize(n)
	for i in n:
		var t := float(i) / rate
		var noise_env := exp(-t * 34.0)
		var click := sin(TAU * 92.0 * t) * exp(-t * 60.0) * 0.6
		samples[i] = noise_env * 0.35 + click * 0.5
	var bytes := PackedByteArray()
	bytes.resize(n * 2)
	for i in n:
		bytes.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 30000.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = rate
	stream.data = bytes
	_step_player = AudioStreamPlayer.new()
	_step_player.stream = stream
	_step_player.volume_db = -9.0
	add_child(_step_player)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and not Dialog.active:
		var sens := MOUSE_SENSITIVITY * (0.35 if finale_mode else 1.0)
		rotate_y(-event.relative.x * sens)
		_pitch = clampf(_pitch - event.relative.y * MOUSE_SENSITIVITY, -MAX_PITCH, MAX_PITCH)
		camera.rotation.x = _pitch
		if finale_mode:
			yaw_dev = absf(wrapf(rotation.y - _finale_yaw0, -PI, PI))
	elif event.is_action_pressed("ui_cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event is InputEventMouseButton and event.pressed \
			and event.button_index == MOUSE_BUTTON_LEFT \
			and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED \
			and not TestHarness.test_mode:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event.is_action_pressed("interact") and _near_interactable != null \
			and not Dialog.active and not Phone.is_open:
		_near_interactable.interact(self)

func _physics_process(delta: float) -> void:
	if Dialog.active:
		# Диалог по-скайримски: игрок стоит и слушает.
		velocity.x = 0.0
		velocity.z = 0.0
		if is_on_floor():
			velocity.y = 0.0
		else:
			velocity.y -= 9.8 * delta
		move_and_slide()
		_update_interactable()
		return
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
	_update_interactable()
	_update_steps(delta)

func _update_steps(delta: float) -> void:
	if not is_on_floor():
		return
	var hspeed := sqrt(velocity.x * velocity.x + velocity.z * velocity.z)
	if hspeed < 0.4:
		_step_accum = minf(_step_accum, 1.6)
		return
	_step_accum += hspeed * delta
	var thresh := 2.4 if Input.is_action_pressed("sprint") else 1.9
	if _step_accum >= thresh:
		_step_accum = 0.0
		if _step_stream_a != null:
			_step_player.stream = _step_stream_b if randf() < 0.5 else _step_stream_a
			_step_player.pitch_scale = randf_range(0.92, 1.08)
		_step_player.play()

func _update_interactable() -> void:
	if Dialog.active or Phone.is_open or finale_mode:
		if _near_interactable != null:
			_near_interactable = null
			Dialog.set_prompt("")
		return
	var best: Node = null
	var best_d := 2.4
	var fwd := -basis.z
	fwd.y = 0.0
	for n in get_tree().get_nodes_in_group("interactable"):
		var to: Vector3 = n.global_position - global_position
		to.y = 0.0
		var d := to.length()
		if d > best_d:
			continue
		if d > 0.5 and fwd.dot(to.normalized()) < 0.35:
			continue
		best = n
		best_d = d
	if best != _near_interactable:
		_near_interactable = best
		if best != null:
			Dialog.set_prompt("E — " + str(best.prompt_text))
		else:
			Dialog.set_prompt("")
