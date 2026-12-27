extends StaticBody3D
## NPC: GLB-персонаж с PSX-палитрой, поведением (party/idle), ходьбой,
## джиттером масштаба и цвета куртки — чтобы люди были разные и живые.

var npc_name := ""
var prompt_text := "говорить"
var on_interact: Callable = Callable()
## Мебель-интерactebles не анимируются.
var sway := true
## Вариант GLB-модели: guy / girl / friend / npc.
@export var variant := "guy"
## Поведение: "party" (двигается в ритм), "idle" (осматривается), "still".
@export var mode := "idle"

const PSX_SHADER := preload("res://shaders/psx_vertex.gdshader")
const PALETTES := {
	"guy": {
		"skin": Color(0.78, 0.64, 0.53), "hair": Color(0.17, 0.13, 0.09),
		"torso": Color(0.23, 0.27, 0.38), "arm": Color(0.23, 0.27, 0.38), "hand": Color(0.78, 0.64, 0.53),
		"hips": Color(0.17, 0.18, 0.23), "leg": Color(0.17, 0.18, 0.23), "foot": Color(0.1, 0.1, 0.1),
	},
	"girl": {
		"skin": Color(0.83, 0.69, 0.58), "hair": Color(0.29, 0.17, 0.1),
		"torso": Color(0.54, 0.23, 0.29), "arm": Color(0.54, 0.23, 0.29), "hand": Color(0.83, 0.69, 0.58),
		"hips": Color(0.2, 0.21, 0.24), "leg": Color(0.2, 0.21, 0.24), "foot": Color(0.11, 0.11, 0.12),
	},
	"friend": {
		"skin": Color(0.72, 0.59, 0.47), "hair": Color(0.11, 0.1, 0.09),
		"torso": Color(0.18, 0.26, 0.2), "arm": Color(0.18, 0.26, 0.2), "hand": Color(0.72, 0.59, 0.47),
		"hips": Color(0.15, 0.16, 0.17), "leg": Color(0.15, 0.16, 0.17), "foot": Color(0.06, 0.06, 0.06),
	},
	"npc": {
		"skin": Color(0.75, 0.63, 0.52), "hair": Color(0.2, 0.15, 0.11),
		"torso": Color(0.33, 0.31, 0.29), "arm": Color(0.33, 0.31, 0.29), "hand": Color(0.75, 0.63, 0.52),
		"hips": Color(0.24, 0.24, 0.25), "leg": Color(0.24, 0.24, 0.25), "foot": Color(0.08, 0.08, 0.08),
	},
}

var _phase := 0.0
var _mesh: Node3D = null
var _head: Node3D = null
var _arm_l: Node3D = null
var _arm_r: Node3D = null
var _base_y := 0.0

var _walk_target := Vector3.INF
var _walk_speed := 1.6
var _arrived_callback: Callable = Callable()

func _ready() -> void:
	add_to_group("interactable")
	_phase = randf() * TAU
	_mesh = get_child(0) if get_child_count() > 0 else null
	if _mesh != null:
		_base_y = _mesh.position.y
		# Джиттер: каждый человек чуть другого роста и сложения.
		var s := randf_range(0.93, 1.08)
		_mesh.scale = Vector3(s, s, s)
	_apply_psx(self, PALETTES.get(variant, PALETTES["guy"]))
	_find_parts(self)

## Заменяет импортированные PBR-материалы GLB на PSX-материалы по имени детали,
## с лёгким разбросом цвета куртки — люди на тусовке не в униформе.
func _apply_psx(node: Node, pal: Dictionary) -> void:
	for child in node.get_children():
		if child is MeshInstance3D:
			var key := String(child.name).to_lower()
			var col := Color(0.8, 0.8, 0.8)
			var matched := false
			for part in pal:
				if key.begins_with(String(part)):
					col = pal[part]
					matched = true
					break
			if matched and (key.begins_with("torso") or key.begins_with("arm")):
				var j := randf_range(0.8, 1.2)
				col = Color(col.r * j, col.g * j, col.b * j)
			var mat := ShaderMaterial.new()
			mat.shader = PSX_SHADER
			mat.set_shader_parameter("albedo_color", col)
			mat.set_shader_parameter("snap_resolution", Vector2(160, 120))
			child.material_override = mat
		else:
			_apply_psx(child, pal)

func _find_parts(node: Node) -> void:
	for child in node.get_children():
		var n := String(child.name).to_lower()
		if n.begins_with("head"):
			_head = child
		elif n.begins_with("arml"):
			_arm_l = child
		elif n.begins_with("armr"):
			_arm_r = child
		_find_parts(child)

func walk_to(target: Vector3, speed: float = 1.6, on_arrive: Callable = Callable()) -> void:
	_walk_target = target
	_walk_speed = speed
	_arrived_callback = on_arrive

func _physics_process(delta: float) -> void:
	if _walk_target.x == INF:
		return
	var to := _walk_target - global_position
	to.y = 0.0
	var d := to.length()
	if d < 0.08:
		_walk_target.x = INF
		if _mesh != null:
			_mesh.position.y = _base_y
		if _arrived_callback.is_valid():
			_arrived_callback.call()
		return
	global_position += to.normalized() * minf(d, _walk_speed * delta)
	var look := _walk_target
	look.y = global_position.y
	look_at(look)
	if _mesh != null:
		_mesh.position.y = _base_y + absf(sin(Time.get_ticks_msec() / 1000.0 * 10.0)) * 0.04

func _process(_delta: float) -> void:
	if not sway or _mesh == null or _walk_target.x != INF:
		return
	var t := Time.get_ticks_msec() / 1000.0
	match mode:
		"party":
			# Лёгкое движение в ритм: присед-подъём, качание корпуса, жестикуляция.
			var beat := t * 6.4 + _phase
			_mesh.position.y = _base_y + absf(sin(beat)) * 0.055
			_mesh.rotation.z = sin(beat * 0.5) * 0.05
			if _arm_l != null:
				_arm_l.rotation.x = sin(beat) * 0.3
			if _arm_r != null:
				_arm_r.rotation.x = sin(beat + PI) * 0.3
			if _head != null:
				_head.rotation.y = sin(t * 1.7 + _phase) * 0.2
		"idle":
			_mesh.position.y = _base_y
			_mesh.rotation.z = sin(t * 0.8 + _phase) * 0.02
			if _head != null:
				_head.rotation.y = sin(t * 0.5 + _phase) * 0.35
			if _arm_l != null:
				_arm_l.rotation.x = sin(t * 0.6 + _phase) * 0.08

func interact(_player: Node3D) -> void:
	if on_interact.is_valid():
		on_interact.call()
