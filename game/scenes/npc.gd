extends StaticBody3D
## NPC: GLB-персонаж с PSX-палитрой, режиссёрской анимацией (позы из целевых
## значений со сглаживанием), ходьбой с движением рук/ног, focus/phone/laugh
## оверлеями. Люди в кадре делают осмысленные вещи, а не дёргаются на месте.

var npc_name := ""
var prompt_text := "говорить"
var on_interact: Callable = Callable()
## Мебель-интерactebles не анимируются.
var sway := true
## Фоновые фигуры улицы: не интерактивны (нет подсказки E).
@export var interactive := true
## Вариант GLB-модели: guy / girl / friend / npc.
@export var variant := "guy"
## Поведение: "party", "idle", "talk", "drink", "lean".
@export var mode := "idle"
## Размах dance 0..1.
@export var energy := 0.6
@export var lean_side := 1.0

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

var talk_other: Node3D = null
var listen := false
var listen_auto := true
var focus_target: Node3D = null
var focus_weight := 1.0
var focus_height := 1.35
var _phone_on := false
var _laugh_t := 0.0
var _laugh_focus: Node3D = null
var _target_yaw = null
var _swap_t := 0.0
var _glance_yaw := 0.0
var _glance_t := 0.0
var _mode_t := 0.0
var _pose_cur := {}
var _rest := {}
var _leg_l: Node3D = null
var _leg_r: Node3D = null

var _phase := 0.0
var _mesh: Node3D = null
var _head: Node3D = null
var _arm_l: Node3D = null
var _arm_r: Node3D = null
var _base_y := 0.0
## Волосы должны вращаться вместе с головой (v3 GLB отдаёт их корневыми нодами).
var _hair_nodes: Array[Node3D] = []

var _walk_target := Vector3.INF
var _walk_speed := 1.6
var _arrived_callback: Callable = Callable()

func _ready() -> void:
	if interactive:
		add_to_group("interactable")
	_phase = randf() * TAU
	_mesh = get_child(0) if get_child_count() > 0 else null
	if _mesh != null:
		_base_y = _mesh.position.y
		var s := randf_range(0.93, 1.08)
		_mesh.scale = Vector3(s, s, s)
	_apply_psx(self, PALETTES.get(variant, PALETTES["guy"]), randf_range(0.85, 1.15))
	_find_parts(self)
	# Волосы v3 — корневые ноды: репарентим под пивот головы (вращаются вместе).
	for hair in _hair_nodes:
		if _head == null or not is_instance_valid(hair) or hair.get_parent() == _head:
			continue
		var xf: Transform3D = hair.global_transform
		hair.get_parent().remove_child(hair)
		_head.add_child(hair)
		hair.global_transform = xf
	for node in [_head, _arm_l, _arm_r, _leg_l, _leg_r]:
		if node != null:
			_rest[node] = node.rotation

## Заменяет импортированные PBR-материалы GLB на PSX-материалы по имени детали.
func _apply_psx(node: Node, pal: Dictionary, tint_j: float) -> void:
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
				# Один множитель на персонажа: торс и рукава не расходятся в оттенке.
				col = Color(col.r * tint_j, col.g * tint_j, col.b * tint_j)
			var mat := ShaderMaterial.new()
			mat.shader = PSX_SHADER
			mat.set_shader_parameter("albedo_color", col)
			mat.set_shader_parameter("snap_resolution", Vector2(160, 120))
			child.material_override = mat
		else:
			_apply_psx(child, pal, tint_j)

func _find_parts(node: Node) -> void:
	for child in node.get_children():
		var n := String(child.name).to_lower()
		if n.begins_with("head"):
			_head = child
		elif n.begins_with("hair"):
			_hair_nodes.append(child)
		elif n.begins_with("arml"):
			_arm_l = child
		elif n.begins_with("armr"):
			_arm_r = child
		elif n.begins_with("legl"):
			_leg_l = child
		elif n.begins_with("legr"):
			_leg_r = child
		_find_parts(child)

# --- Публичное управление -------------------------------------------------

func face_point(point: Vector3) -> void:
	var d := point - global_position
	d.y = 0.0
	if d.length() > 0.05:
		_target_yaw = atan2(-d.x, -d.z)

func focus_on(target: Node3D, weight := 1.0, height := 1.35) -> void:
	focus_target = target
	focus_weight = weight
	focus_height = height

func clear_focus() -> void:
	focus_target = null

func talk_to(other: Node3D, as_listener := false, auto_swap := true) -> void:
	talk_other = other
	listen = as_listener
	listen_auto = auto_swap
	mode = "talk"
	_mode_t = 0.0
	_swap_t = randf_range(3.5, 5.0)

func set_phone(on: bool) -> void:
	_phone_on = on

func laugh(dur := 1.4, then_look: Node3D = null) -> void:
	_laugh_t = dur
	_laugh_focus = then_look

func walk_to(target: Vector3, speed: float = 1.6, on_arrive: Callable = Callable()) -> void:
	_walk_target = target
	_walk_speed = speed
	_arrived_callback = on_arrive

# --- Движение ------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if _walk_target.x == INF:
		return
	var to := _walk_target - global_position
	to.y = 0.0
	var d := to.length()
	if d < 0.08:
		_walk_target.x = INF
		if _arrived_callback.is_valid():
			_arrived_callback.call()
		return
	global_position += to.normalized() * minf(d, _walk_speed * delta)
	var look := _walk_target
	look.y = global_position.y
	look_at(look)

# --- Анимация: целевая поза -> сглаживание -------------------------------

func _process(delta: float) -> void:
	if not sway or _mesh == null:
		return
	var t := Time.get_ticks_msec() / 1000.0
	_mode_t += delta
	var p := {"my": 0.0, "mrx": 0.0, "mry": 0.0, "mrz": 0.0, "hx": 0.0, "hy": 0.0,
		"al": 0.06, "ar": 0.06, "ll": 0.0, "lr": 0.0}
	if _walk_target.x != INF:
		_pose_walk(p)
	else:
		match mode:
			"party":
				_pose_dance(t, p)
			"idle":
				_pose_idle(t, delta, p)
			"talk":
				_pose_talk(t, delta, p)
			"drink":
				_pose_drink(t, p)
			"lean":
				_pose_lean(t, p)
	_pose_focus(p)
	_pose_phone(t, p)
	_pose_laugh(t, delta, p)
	var r := 1.0 - exp(-12.0 * delta)
	_mesh.position.y = _base_y + _blend("my", p["my"], r)
	_mesh.rotation = Vector3(_blend("mrx", p["mrx"], r), _blend("mry", p["mry"], r), _blend("mrz", p["mrz"], r))
	if _head != null:
		var hr: Vector3 = _rest.get(_head, Vector3.ZERO)
		_head.rotation = hr + Vector3(_blend("hx", p["hx"], r), _blend("hy", p["hy"], r), 0.0)
	if _arm_l != null:
		var a1: Vector3 = _rest.get(_arm_l, Vector3.ZERO)
		_arm_l.rotation = a1 + Vector3(_blend("al", p["al"], r), 0.0, 0.0)
	if _arm_r != null:
		var a2: Vector3 = _rest.get(_arm_r, Vector3.ZERO)
		_arm_r.rotation = a2 + Vector3(_blend("ar", p["ar"], r), 0.0, 0.0)
	if _leg_l != null:
		_leg_l.rotation.x = _rest.get(_leg_l, Vector3.ZERO).x + _blend("ll", p["ll"], r)
	if _leg_r != null:
		_leg_r.rotation.x = _rest.get(_leg_r, Vector3.ZERO).x + _blend("lr", p["lr"], r)
	_update_yaw(delta)

func _blend(key: String, target: float, r: float) -> float:
	var cur: float = _pose_cur.get(key, target)
	var new_val := lerpf(cur, target, r)
	_pose_cur[key] = new_val
	return new_val

func _pose_dance(t: float, p: Dictionary) -> void:
	var tl := _mode_t
	var e := energy
	p["my"] = absf(sin(6.4 * tl + _phase)) * 0.06 * e
	p["mrz"] = sin(3.2 * tl + _phase) * 0.07 * e
	p["mry"] = sin(3.2 * tl + _phase + 1.3) * 0.09 * e
	p["mrx"] = sin(3.2 * tl) * 0.04 * e
	# Знак X положительный = жест ПЕРЕД собой (руки висят вниз, пивот в плече).
	p["al"] = (sin(6.4 * tl + _phase) * 0.38 + 0.15) * e
	p["ar"] = (sin(6.4 * tl + _phase + PI) * 0.38 + 0.15) * e
	p["hx"] = sin(12.8 * tl + _phase) * 0.1 * e
	p["hy"] = sin(0.8 * t + _phase) * 0.25

func _pose_idle(t: float, delta: float, p: Dictionary) -> void:
	var tl := _mode_t
	p["mrz"] = sin(0.7 * tl + _phase) * 0.025
	# Дискретные взгляды с удержанием; амплитуда скромная, стартовая задержка.
	_glance_t -= delta
	if _glance_t <= 0.0:
		var options := [0.0, 0.25, -0.25]
		_glance_yaw = options[randi() % options.size()]
		_glance_t = randf_range(2.2, 3.8)
	p["hy"] = _glance_yaw
	p["al"] = 0.06 + sin(t * 0.6 + _phase) * 0.03
	p["ar"] = 0.06 + sin(t * 0.6 + _phase + 1.0) * 0.03

func _pose_talk(t: float, delta: float, p: Dictionary) -> void:
	listen_auto_tick(delta)
	var tl := _mode_t
	if not listen:
		# Говорит: всплеск-огибающая — говорит ~4с, пауза ~4с. Плюс = вперёд.
		var g: float = clampf(sin(0.8 * tl + _phase) * 3.0, 0.0, 1.0)
		p["ar"] = 0.15 + 0.4 * g * absf(sin(5.6 * tl))
		p["hx"] = sin(2.0 * tl) * 0.05
	else:
		# Слушает: кив-кластеры.
		var nod: float = pow(maxf(0.0, sin(1.1 * tl + _phase)), 3.0) * 0.18
		p["hx"] = nod
		p["al"] = 0.05
		p["ar"] = 0.05

func listen_auto_tick(delta: float) -> void:
	if listen_auto:
		_swap_t -= delta
		if _swap_t <= 0.0:
			listen = not listen
			_swap_t = randf_range(3.5, 5.0)
			_mode_t = 0.0

func _pose_drink(t: float, p: Dictionary) -> void:
	# Цикл 6.5с: подъём 0.5с -> глоток 1.1с -> опускание 0.6с -> пауза 4.3с.
	var tl := fmod(_mode_t + _phase, 6.5)
	var w := 0.0
	if tl < 0.5:
		w = tl / 0.5
	elif tl < 1.6:
		w = 1.0
	elif tl < 2.2:
		w = 1.0 - (tl - 1.6) / 0.6
	p["ar"] = 0.06 + 1.2 * w
	p["hx"] = 0.26 * w
	if w <= 0.0:
		_pose_glance(p)

func _pose_lean(t: float, p: Dictionary) -> void:
	p["mrx"] = 0.05
	p["mrz"] = lean_side * 0.09
	p["al"] = 0.12
	p["ar"] = 0.12
	p["my"] = sin(0.9 * _mode_t + _phase) * 0.008
	p["hy"] = lean_side * 0.3
	_pose_glance(p)

func _pose_walk(p: Dictionary) -> void:
	# Ходьба: руки противофазно ногам, лёгкий наклон корпуса.
	var t := Time.get_ticks_msec() / 1000.0
	var w := t * 10.0
	var k: float = clampf(_walk_speed / 1.6, 0.6, 1.3)
	p["my"] = absf(sin(w)) * 0.05
	p["mrx"] = 0.06
	p["al"] = -sin(w) * 0.5 * k
	p["ar"] = sin(w) * 0.5 * k
	p["ll"] = sin(w) * 0.55 * k
	p["lr"] = -sin(w) * 0.55 * k
	p["hx"] = 0.0
	p["hy"] = 0.0

func _pose_glance(p: Dictionary) -> void:
	# Случайный взгляд (для drink/lean пауз) — упрощённый idle-взгляд.
	p["hy"] = _glance_yaw * 0.6

# --- Оверлеи --------------------------------------------------------------

func _pose_focus(p: Dictionary) -> void:
	if focus_target == null or _head == null or not is_instance_valid(focus_target):
		return
	var to := focus_target.global_position + Vector3(0, focus_height, 0) - _head.global_position
	var dxz := sqrt(to.x * to.x + to.z * to.z)
	if dxz < 0.05:
		return
	var yaw_to := atan2(-to.x, -to.z)
	var body_yaw := global_rotation.y
	var yaw_rel: float = wrapf(yaw_to - body_yaw, -PI, PI)
	var weight := focus_weight
	p["hy"] = clampf(yaw_rel, -0.95, 0.95) * weight
	p["hx"] = clampf(atan2(to.y, dxz), -0.5, 0.45) * weight
	# Если смотрим всем телом и цель далеко в сторону — доворачиваем корпус.
	if weight >= 0.9 and absf(yaw_rel) > 1.0:
		_face_yaw(yaw_to)

func _pose_phone(t: float, p: Dictionary) -> void:
	if not _phone_on:
		return
	# Телефон в правой руке, взгляд экран <-> собеседник каждые 1.8с.
	p["ar"] = -1.05
	var cycle := fmod(t, 3.6)
	if cycle < 1.8:
		p["hx"] = -0.32
	# иначе взгляд собеседника — оставляем позу talk/idle.

func _pose_laugh(t: float, delta: float, p: Dictionary) -> void:
	if _laugh_t <= 0.0:
		return
	_laugh_t -= delta
	# Двойной подскок, голова НАЗАД (подбородок вверх), рука вперёд-вверх.
	p["my"] = absf(sin(t * 12.6)) * 0.05
	p["hx"] = 0.3 + sin(t * 25.0) * 0.05
	p["al"] = 0.65
	if _laugh_t <= 0.0 and _laugh_focus != null:
		focus_on(_laugh_focus, 0.85, 1.5)
		_laugh_focus = null

# --- Корпус / взгляд ------------------------------------------------------

func _face_yaw(yaw: float) -> void:
	_target_yaw = yaw

func _update_yaw(delta: float) -> void:
	if _walk_target.x != INF:
		return
	var target_yaw = null
	if talk_other != null and is_instance_valid(talk_other):
		var d := talk_other.global_position - global_position
		d.y = 0.0
		if d.length() > 0.1:
			target_yaw = atan2(-d.x, -d.z)
	elif _target_yaw != null:
		target_yaw = _target_yaw
	if target_yaw == null:
		return
	var cur := global_rotation.y
	var diff: float = wrapf(target_yaw - cur, -PI, PI)
	global_rotation.y = cur + diff * minf(1.0, delta * 8.0)

func interact(_player: Node3D) -> void:
	if on_interact.is_valid():
		on_interact.call()
