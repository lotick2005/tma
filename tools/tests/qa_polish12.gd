extends SceneTree
## Полировка демо 12 — проверочные кадры во тьме (свет светильника у камеры).
## Запуск: xvfb-run -a <godot> --path . -s tools/tests/qa_polish12.gd -- <папка> [набор]
## Наборы: places (молельня с черепами, гончарня с фигурками, сгоревший дом сверху и снизу, доска у ворот, кувшин
## с подсказкой, блик ключа), hands (руки из глаз героя: вниз, со светильником, с камнем в левой), end (конец демо —
## 4 кадра из глаз и экран «Конец демо», затем ПКМ — уровень заново), all — всё.

const QaDark := preload("res://tools/tests/qa_dark.gd")

var _lvl: Node3D
var _qa
var _q: QuarterBuilder
var _out := ""
var _n := 200


func _initialize() -> void:
	_run()


func _c(c: float, r: float) -> Vector3:
	var rr := clampi(floori(r), 0, _q.h - 1)
	return Vector3(_q.x0 + c, _q.ground[rr], _q.z0 + r)


func _roof(c: float, r: float) -> Vector3:
	var p := _c(c, r)
	var g: float = _qa.world.floor_at(p + Vector3.UP * 6.0, 8.0, 4.0)
	p.y = p.y if is_nan(g) else g
	return p


func _load() -> void:
	if _lvl:
		_lvl.queue_free()
		await process_frame
	_lvl = (load("res://scenes/levels/level_1_western_street.tscn") as PackedScene).instantiate()
	root.add_child(_lvl)
	for i in 12:
		await physics_frame
	_q = _lvl.get("_quarter")


func _run() -> void:
	await process_frame
	var args := OS.get_cmdline_user_args()
	_out = args[0] if args.size() > 0 else "docs/qa/polish12"
	var set_name: String = args[1] if args.size() > 1 else "all"
	root.get_node("/root/GameState").intro_done = true
	DirAccess.make_dir_recursive_absolute(_out)
	for s: String in (["places", "hands", "end"] if set_name == "all" else [set_name]):
		await _load()
		await call("_" + s)
	quit()


func _places() -> void:
	_qa = QaDark.new(self, _lvl, _out)
	_qa.hide_saints = false
	await _qa.setup()
	for i in 90:
		await physics_frame
	var up := Vector3.UP * 1.6
	# Молельня: святой на коленях перед грудой черепов, кровь
	await _qa.shot_from(_c(20.6, 31.5) + up, _c(17.0, 31.3) + Vector3.UP * 0.3, "Молельня: святой молится перед грудой черепов", true)
	await _qa.shot_from(_c(18.5, 33.6) + up, _c(16.8, 31.0) + Vector3.UP * 0.1, "Молельня: черепа и кровь вблизи", true)
	# Гончарня: фигурки с повязкой на глазах
	await _qa.shot_from(_c(5.4, 161.2) + up, _c(7.9, 160.4) + Vector3.UP * 0.9, "Гончарня: полка с фигурками (повязка на глазах)", true)
	await _qa.shot_from(_c(5.8, 162.6) + up, _c(4.0, 160.8) + Vector3.UP * 0.1, "Гончарня: фигурки на полу у круга", true)
	await _qa.shot_from(_c(4.9, 162.0) + Vector3.UP * 1.3, _c(4.2, 160.8) + Vector3.UP * 0.75, "Гончарня: недоделанная фигурка на круге, кровь к двери", true)
	# Сгоревший дом: сверху с балок и снизу
	var saint_pos := _c(18.5, 91.0)
	for s in _lvl.get("_saints"):
		var p: Vector3 = (s as Node3D).global_position
		if p.x > _q.x0 + 14 and p.x < _q.x0 + 22 and p.z > _q.z0 + 87 and p.z < _q.z0 + 95:
			saint_pos = p
	await _qa.shot_from(_roof(20.5, 93.6) + up, _roof(17.0, 91.5) + Vector3.DOWN * 0.8, "Сгоревший дом сверху: балки от лестницы", true)
	await _qa.shot_from(_roof(18.0, 91.5) + up, saint_pos + Vector3.UP * 0.5, "Сгоревший дом с балки: святой внизу", true)
	await _qa.shot_from(_c(16.5, 93.3) + up, _c(18.5, 91.5) + Vector3.UP * 3.4, "Сгоревший дом снизу: балки, закопчённые стены", true)
	await _qa.shot_from(_c(16.5, 96.5) + up, _c(16.5, 93.0) + Vector3.UP * 1.2, "Сгоревший дом: дверь на улицу открыта", true)
	# Доска у ворот Антонии
	var placer: PropPlacer = _lvl.get("_placer")
	for s: Array in placer.signs:
		if String(s[0]).contains("edict") or String(s[0]).contains("board"):
			var at: Vector3 = s[1]
			var nrm: Vector3 = s[2]
			await _qa.shot_from(at + nrm * 1.4 + Vector3.UP * 0.3, at, "Доска с указом у ворот Антонии, у поста", true)
			await _qa.shot_from(at + nrm * 4.0 + Vector3.UP * 0.6, at + Vector3.UP * 0.5, "Доска у ворот: издали", true)
	# Кувшин с крестом: ПКМ — качнулся, «Запечатан.»
	var kc: Node = _lvl.get("_keys")
	var phys = _lvl.get_node("PhysProps")
	for p in phys.bodies:
		if p.kind == "jar_marked":
			var jp: Vector3 = p.global_position
			kc.call("_shake_jar")
			await _qa.shot_from(jp + Vector3(1.2, 1.2, 0.4), jp + Vector3.UP * 0.4, "Кувшин с крестом после ПКМ: подсказка «Запечатан.»", false, 6)
	# Блик ключа у тела на рынке (светильник в руке)
	root.get_node("/root/GameState").lamp_out = true
	for sn in _lvl.get("_saints"):
		(sn as Node3D).visible = false
	var keys: Array = kc.get("_key_nodes")
	if keys[0] != null:
		var kp: Vector3 = (keys[0] as Node3D).global_position
		await _qa.shot_at(kp, 3.5, "Блик ключа с 3,5 м (светильник в руке)")
		await _qa.shot_at(kp, 1.6, "Блик ключа вблизи")
		root.get_node("/root/GameState").lamp_out = false
		await _qa.shot_at(kp, 1.6, "Ключ вблизи без блика (светильник убран) — для сравнения")


func _player_shot(label: String, wait := 20) -> void:
	for i in wait:
		await process_frame
	await RenderingServer.frame_post_draw
	var path := "%s/%03d" % [_out, _n]
	root.get_viewport().get_texture().get_image().save_png(path + ".png")
	var f := FileAccess.open(path + ".txt", FileAccess.WRITE)
	f.store_string(label)
	f.close()
	_n += 1


func _prep_player() -> Node3D:
	paused = false
	root.content_scale_size = Vector2i(640, 480)
	for c in get_nodes_in_group("click_to_start"):
		c.queue_free()
	if _lvl.has_method("is_day") and _lvl.call("is_day"):
		_lvl.call("toggle_day")
	root.get_node("/root/GameState").has_lamp = true
	var player: Node3D = _lvl.get_node("Player")
	for s in _lvl.get("_saints"):
		(s as Node3D).visible = false
		(s as Node).process_mode = Node.PROCESS_MODE_DISABLED
	return player


func _hands() -> void:
	var player := _prep_player()
	player.call("teleport", _c(20.5, 150.5) + Vector3.UP * 0.1, 0.0, 0.0)
	player.call("set_lamp", true, true)
	for i in 60:
		await physics_frame
	player.call("set_look", 0.0, -0.15)
	await _player_shot("Руки: светильник в правой, взгляд прямо", 40)
	player.call("set_look", 0.0, -1.2)
	await _player_shot("Руки: взгляд вниз (тело, кисти)", 40)
	# Кисти вблизи: камера у кисти (герой виден со стороны, свет — светильник)
	var body: Node = player.get_node("Body")
	var sk: Skeleton3D = body.get("skeleton")
	var cam := Camera3D.new()
	cam.near = 0.02
	cam.fov = 50.0
	cam.cull_mask = 0xFFFFF
	_lvl.add_child(cam)
	var lt := OmniLight3D.new()
	lt.light_energy = 1.2
	lt.omni_range = 2.0
	cam.add_child(lt)
	for side in ["Right", "Left"]:
		var ba: Node3D = sk.get_node(side + "PalmBone")
		var hp: Vector3 = ba.global_position + (ba.get_child(0) as MeshInstance3D).get_aabb().get_center() * 0.0
		var mi: MeshInstance3D = ba.get_child(0)
		hp = mi.global_transform * mi.get_aabb().get_center()
		for off: Vector3 in [Vector3(0.0, 0.32, 0.05), Vector3(0.3, 0.05, 0.0), Vector3(-0.3, 0.05, 0.0), Vector3(0.0, -0.05, 0.3)]:
			cam.global_position = hp + player.global_basis * off
			cam.look_at(hp, Vector3.UP if absf(off.y) < 0.3 else Vector3.FORWARD)
			cam.current = true
			await _player_shot("Кисть %s вблизи" % ("правая" if side == "Right" else "левая"), 6)
	cam.current = false
	(player.get_node("Head/Camera3D") as Camera3D).current = true
	var hands: Node = player.call("hands")
	if hands:
		hands.call("set_held", "stone_throw", 1)
		player.call("set_look", 0.0, -0.45)
		await _player_shot("Руки: камень в левой, светильник в правой", 40)
		hands.call("set_held", "jug_small", 1)
		await _player_shot("Руки: малый кувшин в левой — за горло", 40)


func _end() -> void:
	var player := _prep_player()
	player.call("set_lamp", true, true)
	var gate: Vector3 = _lvl.get("_gate_point")
	player.call("teleport", gate + Vector3(0.0, 0.1, 1.6), 0.0, 0.0)
	for i in 30:
		await physics_frame
	_lvl.call("_on_exit_body_entered", player)
	var times := [6.5, 9.0, 13.0, 16.8]
	var prev := 0.0
	for t: float in times:
		await create_timer(t - prev).timeout
		prev = t
		await _player_shot("Конец демо: %.1f с после ворот" % t, 1)
	# Экран «Конец демо»: ждать, пока появится «Начать заново (ПКМ)»
	var de: Node = null
	for k in 400:
		await create_timer(0.1, true).timeout
		de = _find_demo_end(_lvl)
		if de and de.get("_can_restart"):
			break
	await _player_shot("Экран «Конец демо»", 2)
	# ПКМ — уровень заново
	var old_id := get_current_scene().get_instance_id() if get_current_scene() else 0
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_RIGHT
	ev.pressed = true
	Input.parse_input_event(ev)
	for k in 20:
		await process_frame
	print("ПКМ на экране конца: перезапуск %s" % ("да" if de == null or not de.get("_can_restart") else "нет"))


func _find_demo_end(n: Node) -> Node:
	for c in n.get_children():
		if c.get("_can_restart") != null:
			return c
		var r := _find_demo_end(c)
		if r:
			return r
	return null
