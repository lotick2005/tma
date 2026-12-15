extends RefCounted
## Полировка демо 8 — общий помощник проверочных кадров во ТЬМЕ (игровое освещение уровня после вступления).
## Ночная камера повторяет настройки светильника игрока с фиксированной фазой пламени.
## Кадр — 640×480 PNG + .txt с подписью (листы — tools/tests/contact_sheet.py).

const EYE := 1.6

var tree: SceneTree
var lvl: Node3D
var dir := ""
var n := 0
var cam: Camera3D
var light: OmniLight3D
var world: PlaceWorld
## false — не прятать святых (тест шума снимает их самих).
var hide_saints := true


func _init(t: SceneTree, level: Node3D, out_dir: String) -> void:
	tree = t
	lvl = level
	dir = out_dir


## Днём (полировка демо 9): свет дня, светильника у камеры нет.
func setup_day() -> void:
	await setup(true)
	light.visible = false


func setup(day := false) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	tree.paused = false
	tree.root.content_scale_size = Vector2i(640, 480)
	for c in tree.get_nodes_in_group("click_to_start"):
		c.queue_free()
	if not day and lvl.has_method("is_day") and lvl.call("is_day"):
		lvl.call("toggle_day")
	world = (lvl.get("_placer") as PropPlacer).world
	var player: Node3D = lvl.get_node("Player")
	var pcam: Camera3D = player.get_node("Head/Camera3D")
	if hide_saints:
		for s in lvl.get("_saints"):
			(s as Node3D).visible = false
	player.visible = false
	player.process_mode = Node.PROCESS_MODE_DISABLED
	# Подсказки и записки на экране — не в кадр
	for ui in ["Hints", "NotesUI"]:
		var node := lvl.get_node_or_null(ui)
		if node:
			node.process_mode = Node.PROCESS_MODE_DISABLED
			if "visible" in node:
				node.set("visible", false)
	cam = Camera3D.new()
	cam.near = 0.05
	cam.fov = pcam.fov
	cam.cull_mask = pcam.cull_mask
	cam.environment = pcam.environment
	cam.attributes = pcam.attributes
	lvl.add_child(cam)
	cam.current = true
	var lamp: Node = player.get_node("Body/OilLamp")
	light = lamp.get_node("Light").duplicate() as OmniLight3D
	light.visible = true
	light.light_energy = lamp.light_energy * (1.0 - 0.5 * lamp.flicker_amount)
	light.omni_range = lamp.light_range
	cam.add_child(light)
	light.position = Vector3(0.14, -0.38, -0.32)
	for i in 3:
		await tree.process_frame


## Кадр на точку target с расстояния dist: камера на высоте глаз над полом, первое свободное направление.
func shot_at(target: Vector3, dist: float, label: String) -> void:
	var dirs := free_dirs(target, dist)
	if dirs.is_empty():
		dirs = free_dirs(target, dist * 0.6)
		dist *= 0.6
	var d: Vector3 = dirs[0] if not dirs.is_empty() else Vector3(1, 0, 0)
	var g := world.floor_at(target + d * dist + Vector3.UP * 1.0, 1.0, 3.0)
	var eye := Vector3(target.x, (target.y if is_nan(g) else g) + EYE, target.z) + d * dist
	await shot_from(eye, target, label, true)


func shot_from(eye: Vector3, target: Vector3, label: String, keep_y := false, frames := 4) -> void:
	if not keep_y:
		var g := world.floor_at(eye + Vector3.UP * 0.5, 1.0, 3.0)
		if not is_nan(g):
			eye.y = g + EYE
	cam.global_position = eye
	if eye.distance_to(target) > 0.05 and absf((target - eye).normalized().y) < 0.99:
		cam.look_at(target, Vector3.UP)
	if lvl.has_method("_update_fire_shadow"):
		lvl.call("_update_fire_shadow")
	for i in frames:
		await tree.process_frame
	await save(label)


## Направления (по горизонтали), откуда точку видно с высоты глаз: камера не в стене и луч до точки свободен.
func free_dirs(target: Vector3, dist: float) -> Array:
	var out := []
	var space := lvl.get_world_3d().direct_space_state
	for i in 12:
		var a := TAU * i / 12.0 + 0.4
		var d := Vector3(cos(a), 0.0, sin(a))
		var p := target + d * dist
		var g := world.floor_at(p + Vector3.UP * 1.0, 1.0, 3.0)
		if is_nan(g) or absf(g - target.y) > 1.6:
			continue
		var eye := Vector3(p.x, g + EYE, p.z)
		if world.inside(eye, 0.05):
			continue
		var q := PhysicsRayQueryParameters3D.create(eye, target + Vector3.UP * 0.05, 1)
		var hit := space.intersect_ray(q)
		if hit.is_empty() or (hit.position as Vector3).distance_to(target) < 0.3:
			out.append(d)
	return out


func save(label: String) -> void:
	await RenderingServer.frame_post_draw
	var path := "%s/%03d" % [dir, n]
	tree.root.get_viewport().get_texture().get_image().save_png(path + ".png")
	var f := FileAccess.open(path + ".txt", FileAccess.WRITE)
	f.store_string(label)
	f.close()
	n += 1
