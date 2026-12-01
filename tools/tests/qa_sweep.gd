extends SceneTree
## Полировка демо 7, п. 7 — проверочные кадры с высоты глаз героя (1,6 м над полом): каждое тело на виду, груда
## в подвале с двух сторон, каждая жаровня (посты, ворота Антонии, маяк), рынок, дом трапезы, гончарня, по кадру на
## каждый вид предмета из реестра (data/props.gd — первый такой на уровне) и предметы в левой руке (вид из глаз).
## Свет — дневной (во тьме на кадре почти ничего не видно), герой и святые спрятаны.
## Запуск (нужно окно): xvfb-run -a <godot> --path . -s tools/tests/qa_sweep.gd -- <папка кадров>
## Потом листы: python3 tools/tests/contact_sheet.py <папка кадров> docs/qa/polish7/sheet 4 12

const P := preload("res://data/props.gd")
const EYE := 1.6
## Места: [подпись, колонка, ряд, куда смотреть (колонка, ряд)].
const PLACES := [
	["рынок под мостом Уилсона", 15, 141, Vector2(14, 146)],
	["дом прерванной трапезы", 24, 117, Vector2(26, 114)],
	["мастерская гончара", 6, 158, Vector2(4, 161)],
	["двор гончара: печь", 3, 152, Vector2(4, 155)],
	["римский пост у ворот Антонии", 21, 11, Vector2(20, 4)],
	["последний бой римлянина", 11, 57, Vector2(13, 54)],
	["комната над подвалом: оссуарий", 13, 161, Vector2(15, 158)],
]

var _lvl: Node3D
var _cam: Camera3D
var _dir := ""
var _n := 0
var _world: PlaceWorld


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	_dir = args[0] if args.size() > 0 else "/tmp/qa_frames"
	_run()


func _run() -> void:
	await process_frame
	DirAccess.make_dir_recursive_absolute(_dir)
	root.get_node("/root/GameState").intro_done = true
	_lvl = (load("res://scenes/levels/level_1_western_street.tscn") as PackedScene).instantiate()
	root.add_child(_lvl)
	for i in 5:
		await process_frame
	paused = false
	root.content_scale_size = Vector2i(640, 480)
	for c in get_nodes_in_group("click_to_start"):
		c.queue_free()
	_lvl.toggle_day()
	_world = (_lvl.get("_placer") as PropPlacer).world
	var player: Node3D = _lvl.get_node("Player")
	for s in _lvl.get("_saints"):
		(s as Node3D).visible = false
	await _held(player)
	player.visible = false
	_cam = Camera3D.new()
	_cam.near = 0.05
	_lvl.add_child(_cam)
	_cam.current = true
	# Тела на виду и груда
	var heap_c := Vector3.ZERO
	var heap_n := 0
	for b: Array in CorpsePlacer.placed_bodies:
		if b[2]:
			heap_c += b[1]
			heap_n += 1
			continue
		await _shot_at(b[1], 2.2, "тело: " + String(b[0]))
	if heap_n > 0:
		heap_c /= heap_n
		var dirs := _free_dirs(heap_c, 1.7)
		for i in mini(2, dirs.size()):
			await _shot_from(heap_c + dirs[i * (dirs.size() / 2 if dirs.size() > 1 else 1) % dirs.size()] * 1.7, heap_c,
				"груда в подвале, сторона %d" % (i + 1))
	# Жаровни (посты, ворота, маяк)
	for it: Array in PropRegistry.items():
		if String(it[0]).begins_with("brazier"):
			await _shot_at((it[1] as Transform3D).origin, 2.4, "жаровня: %s" % it[0])
	# Места
	for pl: Array in PLACES:
		var from: Vector3 = _lvl.cell_point(pl[1], pl[2])
		var to: Vector3 = _lvl.cell_point(int((pl[3] as Vector2).x), int((pl[3] as Vector2).y))
		await _shot_from(from + Vector3.UP * EYE, to + Vector3.UP * 0.5, "место: " + String(pl[0]), true)
	# По кадру на каждый вид предмета
	var seen := {}
	var missing := []
	for kind: String in P.PROPS:
		var found := false
		for it: Array in PropRegistry.items():
			if it[0] == kind:
				var xf: Transform3D = it[1]
				var ab: AABB = it[2]
				var size := (ab.size * xf.basis.get_scale()).length()
				await _shot_at(xf * ab.get_center(), clampf(size * 1.8, 1.1, 4.5), "вид: " + kind)
				found = true
				break
		if not found:
			# Предмет с физикой — его узел; иначе (на уровне его нет) — на пустом месте площади, низом на пол
			var node: Node3D = null
			var phys := _lvl.get_node_or_null("PhysProps")
			if phys:
				for c in phys.get_children():
					if c is RigidBody3D and String(c.get("kind")) == kind:
						node = c
						break
			if node:
				await _shot_at(node.global_position + Vector3.UP * 0.05, 1.1, "вид: %s (предмет с физикой)" % kind)
			else:
				missing.append(kind)
				var at: Vector3 = _lvl.map_point(Vector2(-2.0, -20.0))
				var g := _world.floor_at(at + Vector3.UP * 1.0, 1.0, 3.0)
				at.y = at.y if is_nan(g) else g
				var mi := MeshInstance3D.new()
				mi.mesh = PropLibrary.mesh(kind)
				mi.material_override = PropLibrary.material_for(kind)
				_lvl.add_child(mi)
				mi.global_position = at
				var ab := mi.mesh.get_aabb()
				await _shot_at(at + ab.get_center(), clampf(ab.size.length() * 1.8, 1.1, 4.5), "вид: %s (на уровне нет — показан отдельно)" % kind)
				mi.queue_free()
		seen[kind] = found
	print("Видов, которых на уровне нет (сняты отдельно на площади): %d — %s" % [missing.size(), ", ".join(missing)])
	print("Кадров: %d → %s" % [_n, _dir])
	quit()


## Предметы в левой руке — вид из глаз героя (смотрит чуть вниз, на руку).
func _held(player: Node3D) -> void:
	var hands = player.call("hands")
	if hands == null:
		return
	player.call("teleport", _lvl.cell_point(20, 150) + Vector3.UP * 0.1, 0.0, -0.12)
	for k: String in ["jug_small", "shard_piece", "stone_throw"]:
		hands.held_kind = k
		hands.held_count = 1 if k != "shard_piece" else 2
		hands.call("_update_held")
		# Рука поднимается за 0,3 с (настоящих) — подождать, пока возьмёт
		await create_timer(0.8).timeout
		for i in 4:
			await process_frame
		await _save("в левой руке: %s (из глаз)" % k)
		# Сбоку: та же рука снаружи (камера 6 — облёт), чтобы видеть хват
		var cam := Camera3D.new()
		_lvl.add_child(cam)
		var eye: Camera3D = player.call("eye_camera")
		var b := eye.global_transform.basis
		var hand_at: Vector3 = eye.global_position - b.z * 0.4 - b.x * 0.18 - b.y * 0.35
		cam.global_position = hand_at - b.x * 0.55 - b.z * 0.25 + Vector3.UP * 0.05
		cam.look_at(hand_at)
		cam.current = true
		for i in 4:
			await process_frame
		await _save("в левой руке: %s (сбоку)" % k)
		cam.queue_free()
		eye.current = true
	hands.held_count = 0
	hands.call("_update_held")


## Кадр на точку target с расстояния dist: камера на высоте глаз над полом, первое свободное направление.
func _shot_at(target: Vector3, dist: float, label: String) -> void:
	var dirs := _free_dirs(target, dist)
	if dirs.is_empty():
		dirs = _free_dirs(target, dist * 0.6)
		dist *= 0.6
	var d: Vector3 = dirs[0] if not dirs.is_empty() else Vector3(1, 0, 0)
	var g := _world.floor_at(target + d * dist + Vector3.UP * 1.0, 1.0, 3.0)
	var eye := Vector3(target.x, (target.y if is_nan(g) else g) + EYE, target.z) + d * dist
	await _shot_from(eye, target, label)


func _shot_from(eye: Vector3, target: Vector3, label: String, keep_y := false) -> void:
	if not keep_y:
		var g := _world.floor_at(eye + Vector3.UP * 0.5, 1.0, 3.0)
		if not is_nan(g):
			eye.y = g + EYE
	_cam.global_position = eye
	if eye.distance_to(target) > 0.05:
		_cam.look_at(target, Vector3.UP)
	for i in 4:
		await process_frame
	await _save(label)


## Направления (по горизонтали), откуда точку видно с высоты глаз: камера не в стене и луч до точки свободен.
func _free_dirs(target: Vector3, dist: float) -> Array:
	var out := []
	var space := _lvl.get_world_3d().direct_space_state
	for i in 12:
		var a := TAU * i / 12.0 + 0.4
		var d := Vector3(cos(a), 0.0, sin(a))
		var p := target + d * dist
		var g := _world.floor_at(p + Vector3.UP * 1.0, 1.0, 3.0)
		if is_nan(g) or absf(g - target.y) > 1.5:
			continue
		var eye := Vector3(p.x, g + EYE, p.z)
		if _world.inside(eye, 0.05):
			continue
		var q := PhysicsRayQueryParameters3D.create(eye, target + Vector3.UP * 0.15, 1)
		var hit := space.intersect_ray(q)
		if hit.is_empty() or (hit.position as Vector3).distance_to(target) < 0.6:
			out.append(d)
	return out


func _save(label: String) -> void:
	await RenderingServer.frame_post_draw
	var path := "%s/%03d" % [_dir, _n]
	root.get_viewport().get_texture().get_image().save_png(path + ".png")
	var f := FileAccess.open(path + ".txt", FileAccess.WRITE)
	f.store_string(label)
	f.close()
	_n += 1
