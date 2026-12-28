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
## Микро-жизнь головы: дыхание и едва заметные повороты (твоя правка №1).
var _sway_t := 0.0

@onready var camera: Camera3D = $Camera3D

var _pitch := 0.0
var _near_interactable: Node = null

## Финальная механика «не обернись» (сцена 13): мышь сопротивляется,
## отклонение от стартового ракурса фиксируется, сцена решает исход.
var finale_mode := false
var yaw_dev := 0.0
var _finale_yaw0 := 0.0
## Предмет в руке (бутылка): E бросает.
var held_prop: RigidBody3D = null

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
	elif event.is_action_pressed("interact"):
		# Сначала бросок, если что-то в руке.
		if held_prop != null and is_instance_valid(held_prop):
			held_prop.throw(self)
			held_prop = null
		elif _near_interactable != null and not Dialog.active and not Phone.is_open:
			var node: Node = _near_interactable
			node.interact(self)
			# Бутылка сообщила, что теперь в руке.
			if is_instance_valid(node) and node.get("held") == true:
				held_prop = node
				_near_interactable = null
				Dialog.set_prompt("")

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
	_update_head_life(delta)

## Дыхание и микро-повороты головы: амплитуды крошечные, заметно только «живостью».
func _update_head_life(delta: float) -> void:
	_sway_t += delta
	var moving := sqrt(velocity.x * velocity.x + velocity.z * velocity.z) > 0.4
	if Dialog.active or Phone.is_open:
		return
	var breathe := sin(_sway_t * 1.3) * 0.006
	var sway := sin(_sway_t * 0.6) * 0.004
	var drift := sin(_sway_t * 0.23) * 0.0025
	camera.position.y = 1.6 + breathe + (absf(sin(_sway_t * 8.0)) * 0.012 if moving else 0.0)
	camera.rotation.z = sway
	if not moving:
		camera.rotation.y = wrapf(rotation.y, -PI, PI) * 0.0 + drift * 0.6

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
	var fwd := -basis.z
	fwd.y = 0.0
	# Двухпроходный выбор: персонажи важнее мелких предметов (плейтест-жалоба).
	var best_npc: Node = null
	var best_prop: Node = null
	var npc_d := 2.4
	var prop_d := 1.4  # предметы ближе — иначе перебивают персонажей
	for n in get_tree().get_nodes_in_group("interactable"):
		var to: Vector3 = n.global_position - global_position
		to.y = 0.0
		var d := to.length()
		var is_prop: bool = n.has_method("pick_up")
		var max_d := prop_d if is_prop else 2.4
		if d > max_d:
			continue
		if d > 0.5 and fwd.dot(to.normalized()) < 0.35:
			continue
		if is_prop:
			if best_prop == null:
				best_prop = n
		else:
			if best_npc == null or d < npc_d:
				best_npc = n
				npc_d = d
	var best: Node = best_npc if best_npc != null else best_prop
	var best_text := ""
	if best != null:
		best_text = "E — " + str(best.prompt_text)
		if held_prop != null and is_instance_valid(held_prop):
			best_text = "E — бросить"
	if best != _near_interactable:
		_near_interactable = best
		Dialog.set_prompt(best_text)
