extends StaticBody3D
## NPC: капсула-человек с лёгким «живым» покачиванием и точкой взаимодействия.

var npc_name := ""
var prompt_text := "говорить"
var on_interact: Callable = Callable()
## Мебель-интерактebles не покачиваются.
var sway := true

var _phase := 0.0
var _mesh: Node3D = null

func _ready() -> void:
	add_to_group("interactable")
	_phase = randf() * TAU
	_mesh = get_child(0) if get_child_count() > 0 else null

func _process(_delta: float) -> void:
	if _mesh != null and sway:
		_mesh.rotation.y = sin(Time.get_ticks_msec() / 1000.0 * 0.7 + _phase) * 0.25

func interact(_player: Node3D) -> void:
	if on_interact.is_valid():
		on_interact.call()
