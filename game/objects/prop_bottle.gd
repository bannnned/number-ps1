extends RigidBody3D
## Бутылка: E — взять в руку, E ещё раз — бросить. При сильном ударе разбивается.

var held := false
var broken := false
var prompt_text := "взять"

var _clink: AudioStreamPlayer
var _glass := 0.0

func _ready() -> void:
	add_to_group("interactable")
	var cs := CollisionShape3D.new()
	var sh := CylinderShape3D.new()
	sh.radius = 0.045
	sh.height = 0.24
	cs.shape = sh
	cs.position = Vector3(0, 0.12, 0)
	add_child(cs)
	contact_monitor = true
	max_contacts_reported = 2
	body_entered.connect(_on_hit)
	freeze = true
	_build_clink()

func _build_clink() -> void:
	# Стеклянный звенящий осколочный burst: короткий шум + высокий звон.
	var rate := 22050
	var n := int(rate * 0.22)
	var samples := PackedFloat32Array()
	samples.resize(n)
	for i in n:
		var t := float(i) / rate
		var burst := sin(TAU * 2400.0 * t) * exp(-t * 26.0) * 0.4
		burst += sin(TAU * 1700.0 * t) * exp(-t * 18.0) * 0.3
		burst += sin(TAU * 3200.0 * t) * exp(-t * 40.0) * 0.25
		samples[i] = burst
	var bytes := PackedByteArray()
	bytes.resize(n * 2)
	for i in n:
		bytes.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 28000.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = rate
	stream.data = bytes
	_clink = AudioStreamPlayer.new()
	_clink.stream = stream
	_clink.volume_db = -6.0
	add_child(_clink)

func interact(player: Node3D) -> void:
	if broken:
		return
	pick_up(player)

func pick_up(player: Node3D) -> void:
	held = true
	prompt_text = ""
	remove_from_group("interactable")
	freeze = true
	var cam: Node3D = player.get_node_or_null("Camera3D")
	if cam == null:
		return
	get_parent().remove_child(self)
	cam.add_child(self)
	transform = Transform3D(Basis(), Vector3(0.28, -0.2, -0.5))

func throw(player: Node3D) -> void:
	if broken or not held:
		return
	held = false
	var cam: Node3D = player.get_node_or_null("Camera3D")
	var xf: Transform3D = cam.global_transform
	get_parent().remove_child(self)
	player.get_parent().add_child(self)
	global_transform = xf.translated(Vector3(0, -0.1, 0))
	freeze = false
	sleeping = false
	linear_velocity = (-xf.basis.z.normalized()) * 7.0 + Vector3.UP * 1.6
	angular_velocity = Vector3(randf_range(-5, 5), randf_range(-5, 5), randf_range(-5, 5))
	TestHarness.log_event("bottle_thrown", {})

func _on_hit(_body: Node) -> void:
	if broken or held:
		return
	if linear_velocity.length() > 3.0:
		_break()

func _break() -> void:
	broken = true
	if _clink != null:
		_clink.play()
	remove_from_group("interactable")
	# Осколки: маленькие ригиды разлетаются и исчезают.
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	for i in 6:
		var shard := RigidBody3D.new()
		var mesh := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.05, 0.005, 0.07)
		mesh.mesh = bm
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.6, 0.72, 0.6, 0.9)
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mesh.material_override = mat
		shard.add_child(mesh)
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = Vector3(0.05, 0.01, 0.07)
		cs.shape = sh
		shard.add_child(cs)
		get_parent().add_child(shard)
		shard.global_position = global_position + Vector3(0, 0.05, 0)
		shard.linear_velocity = Vector3(rng.randf_range(-2, 2), rng.randf_range(1, 3), rng.randf_range(-2, 2))
		shard.angular_velocity = Vector3(rng.randf_range(-8, 8), rng.randf_range(-8, 8), rng.randf_range(-8, 8))
		var timer := shard.get_tree().create_timer(5.0)
		timer.timeout.connect(shard.queue_free)
	visible = false
	freeze = true
	set_deferred("collision_layer", 0)
	set_deferred("collision_mask", 0)
	TestHarness.log_event("bottle_broken", {})
