extends StaticBody3D
## NPC: капсула-человек с лёгким «живым» покачиванием и точкой взаимодействия.

var npc_name := ""
var prompt_text := "говорить"
var on_interact: Callable = Callable()
## Мебель-интерактebles не покачиваются.
var sway := true
## Вариант GLB-модели: guy / girl / friend / npc.
@export var variant := "guy"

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

func _ready() -> void:
	add_to_group("interactable")
	_phase = randf() * TAU
	_mesh = get_child(0) if get_child_count() > 0 else null
	_apply_psx(self, PALETTES.get(variant, PALETTES["guy"]))

## Заменяет импортированные PBR-материалы GLB на PSX-материалы по имени детали.
func _apply_psx(node: Node, pal: Dictionary) -> void:
	for child in node.get_children():
		if child is MeshInstance3D:
			var key := String(child.name).to_lower()
			var col := Color(0.8, 0.8, 0.8)
			for part in pal:
				if key.begins_with(String(part)):
					col = pal[part]
					break
			var mat := ShaderMaterial.new()
			mat.shader = PSX_SHADER
			mat.set_shader_parameter("albedo_color", col)
			mat.set_shader_parameter("snap_resolution", Vector2(160, 120))
			child.material_override = mat
		else:
			_apply_psx(child, pal)

func _process(_delta: float) -> void:
	if _mesh != null and sway:
		_mesh.rotation.y = sin(Time.get_ticks_msec() / 1000.0 * 0.7 + _phase) * 0.25

func interact(_player: Node3D) -> void:
	if on_interact.is_valid():
		on_interact.call()
