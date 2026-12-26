extends Node
## Рендер функциональных фото: SubViewport с ОБЩЕЙ World3D текущей сцены.
## Камера ставится в точку съёмки (pos) и смотрит на look_at. Awaitable.

var _vp: SubViewport
var _cam: Camera3D

func _ready() -> void:
	_ensure_vp()

func _ensure_vp() -> void:
	if _vp != null:
		return
	_vp = SubViewport.new()
	_vp.size = Vector2i(320, 240)
	_vp.own_world_3d = false
	_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_vp.transparent_bg = false
	add_child(_vp)
	_cam = Camera3D.new()
	_cam.current = true
	_vp.add_child(_cam)

func render(pos: Vector3, target: Vector3, fov: float = 70.0) -> Image:
	_ensure_vp()
	var scene := get_tree().current_scene
	if scene != null:
		for child in scene.get_children():
			if child is WorldEnvironment:
				_cam.environment = child.environment
	_cam.position = pos
	_cam.look_at_from_position(pos, target, Vector3.UP)
	_cam.fov = fov
	_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	return _vp.get_texture().get_image()
