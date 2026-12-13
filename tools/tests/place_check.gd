extends SceneTree
## Полировка демо 7, п. 2 — проверка «стоит как надо» по видимой модели для всех предметов и тел уровня 1
## (tools/tests/visible_check.gd). Печатает нарушения и итог.
## Запуск: <godot> --headless --path . -s tools/tests/place_check.gd [-- --day]  (--day — со вступлением: лотки днём)

const VC := preload("res://tools/tests/visible_check.gd")


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	SceneLog.enabled = true
	SceneLog.clear()
	var day := OS.get_cmdline_user_args().has("--day")
	root.get_node("/root/GameState").intro_done = not day
	var lvl: Node3D = (load("res://scenes/levels/level_1_western_street.tscn") as PackedScene).instantiate()
	lvl.set("use_menu", false)  # сразу вступление, без главного меню
	root.add_child(lvl)
	# Днём — проверить, как стоят лотки до паники: вступление не запускать
	if day and lvl.has_node("Intro"):
		lvl.get_node("Intro").process_mode = Node.PROCESS_MODE_DISABLED
	for i in 5:
		await process_frame
	paused = false
	SceneLog.enabled = false
	var nodes := []
	_collect(lvl, nodes)
	var vc := VC.new()
	var t0 := Time.get_ticks_msec()
	var entries := SceneLog.entries
	if day:
		# Днём «после тьмы» спрятано (узел Aftermath): его предметы с дневными не встречаются
		entries = SceneLog.entries.filter(func(e: Array) -> bool: return not String(e[3]).contains("_build_aftermath"))
	vc.build(lvl, entries, nodes)
	for i in 3:
		await physics_frame
	if OS.get_cmdline_user_args().has("--floors"):
		_floors(lvl, vc)
	var r := vc.check_all()
	var by_kind := {}
	for s: String in r.bad:
		print("  НАРУШЕНИЕ: " + s)
		var k := s.get_slice(" у ", 0)
		by_kind[k] = int(by_kind.get(k, 0)) + 1
	print("По видам: ", by_kind)
	print("ПРОВЕРКА ПО ВИДИМОЙ МОДЕЛИ: проверено %d, нарушений %d (%d мс)" % [r.n, r.bad.size(), Time.get_ticks_msec() - t0])
	# Второй проход (полировка демо 9, п. 3): через SETTLE_S с симуляции, как увидит игрок — все предметы с физикой
	# разбужены (не заморожены), святые и герой не мешают
	var bad: int = r.bad.size()
	# Огоньки не внутри соседних моделей (полировка демо 11, п. 8): ядра огней (тёплые) обоих Glows уровня
	var glow_bad := 0
	var glow_n := 0
	for gname in ["_glows", "_after_glows", "_beacon_glows"]:
		var g = lvl.get(gname)
		if g == null or (day and gname == "_after_glows"):
			continue
		var quads: Dictionary = g.get("_quads")
		for kind in quads:
			for q: Array in quads[kind]:
				if q.size() > 3 and not q[3]:
					continue
				glow_n += 1
				var why: String = vc.check_glow(q[0])
				if why != "":
					glow_bad += 1
					print("  НАРУШЕНИЕ (огонёк): у %s: %s" % [(lvl.get("_placer") as PropPlacer)._where(q[0]), why])
	print("ОГОНЬКИ: проверено %d, внутри чужих моделей %d" % [glow_n, glow_bad])
	bad += glow_bad
	if not day:
		var bodies := preload("res://data/corpse_bake.gd").BODIES
		var contacts := 0
		for id in bodies:
			var body: Dictionary = bodies[id]
			var pm := CorpsePlacer.pose_mesh(body.model, body.pose)
			for part in pm.support:
				var point: Vector3 = body.xf * pm.support[part]
				var q := PhysicsRayQueryParameters3D.create(point + Vector3.UP * 0.01, point + Vector3.DOWN * 0.01, VC.GEO_LAYER)
				if lvl.get_world_3d().direct_space_state.intersect_ray(q).is_empty():
					print("НАРУШЕНИЕ: нет опоры ", id, " ", part)
				else:
					contacts += 1
		var expected := 6 * CorpsePlacer.placed_bodies.size()
		print("ОПОРА ТЕЛ: ", contacts, "/", expected)
		if contacts != expected or expected == 0:
			bad += 1
		CorpsePlacer.free_models()
		var r2 := await _second_pass(lvl, entries, vc)
		print("ВТОРОЙ ПРОХОД (через %.0f с физики): проверено %d, нарушений %d" % [SETTLE_S, r2.n, r2.bad.size()])
		bad += r2.bad.size()
	# Код выхода: 1 — есть нарушения (для автоматического прогона)
	quit(1 if bad > 0 else 0)


const SETTLE_S := 10.0


func _second_pass(lvl: Node3D, entries: Array, vc0) -> Dictionary:
	vc0.holder.queue_free()
	for c in get_nodes_in_group("click_to_start"):
		c.queue_free()
	await process_frame
	paused = false
	for sn in lvl.get("_saints"):
		(sn as Node).process_mode = Node.PROCESS_MODE_DISABLED
		(sn as CollisionObject3D).collision_layer = 0
	var player: Node = lvl.get_node("Player")
	player.process_mode = Node.PROCESS_MODE_DISABLED
	var phys: Node = lvl.get("_phys")
	var start := {}
	if phys:
		phys.set_physics_process(false)
		var rng := RandomNumberGenerator.new()
		rng.seed = 9
		for b: RigidBody3D in phys.get("bodies"):
			b.freeze = false
			b.sleeping = false
			start[b] = b.global_position
			# Герой задел бегом (data/stealth.gd: толчок высоко) — к ближайшей стене, если она рядом, иначе куда попало
			var dir := Vector3(cos(rng.randf() * TAU), 0.0, sin(rng.randf() * TAU)).normalized()
			var space := lvl.get_world_3d().direct_space_state
			var best := INF
			for k in 8:
				var d := Vector3(cos(TAU * k / 8.0), 0.0, sin(TAU * k / 8.0))
				var o := b.global_position + Vector3.UP * 0.1
				var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(o, o + d * 1.5, 1))
				if not hit.is_empty() and o.distance_to(hit.position) < best:
					best = o.distance_to(hit.position)
					dir = d
			var h: float = b.call("height")
			b.apply_impulse(dir * b.mass * 2.5, Vector3.UP * h * 0.85)
	for i in roundi(SETTLE_S * Engine.physics_ticks_per_second):
		await physics_frame
	var moved := []
	for b: RigidBody3D in start:
		if is_instance_valid(b):
			var d: float = (b.global_position - (start[b] as Vector3)).length()
			if d > 0.03:
				moved.append("%s %s: сдвинулся на %.0f см" % [b.get("kind"), (lvl.get("_placer") as PropPlacer)._where(b.global_position), d * 100.0])
	for m: String in moved:
		print("  физика: " + m)
	print("Предметов с физикой сдвинулось: %d из %d" % [moved.size(), start.size()])
	var nodes := []
	_collect(lvl, nodes)
	var vc := VC.new()
	vc.build(lvl, entries, nodes)
	for i in 3:
		await physics_frame
	var r: Dictionary = vc.check_all()
	# Скатился на ступени террасы: там коллизия — пандус под видимыми ступенями (герой идёт по ступеням без рывков),
	# предмет лежит на пандусе — зазор до видимой ступени. Не нарушение расстановки: печатается отдельно.
	var q: QuarterBuilder = lvl.get("_quarter")
	var D := load("res://data/level_1_western_street.gd") as GDScript
	var terr: Array = D.get_script_constant_map().TERRACES
	var keep := []
	for s2: String in r.bad:
		var subj := s2.get_slice(" у ", 0)
		var why := s2.get_slice(": ", 1)
		# Только «висит» на высоту ступени и только в клетке, которая сама ступень террасы (улица в рядах перехода)
		var on_steps := false
		if subj.ends_with("(узел)") and why.begins_with("висит на ") and not why.contains(";") \
				and float(why.trim_prefix("висит на ").get_slice(" ", 0)) <= STEP_GAP_CM:
			var v := s2.get_slice(" у (", 1).get_slice(")", 0).split(", ")
			var col := floori(float(v[0]) - q.x0)
			var row := floori(float(v[2]) - q.z0)
			for t: Array in terr:
				if row >= int(t[0]) and row < int(t[0]) + int(t[1]) and q.cell(col, row) in ".+,":
					on_steps = true
		# Предмет с физикой после толчка въехал в мелочь без коллизии (плоды, черепки): её он не чувствует.
		# Одна сторона — узел (предмет с физикой), другая — низкое без коллизии; уходит одно в другое и больше ничего
		var other := s2.get_slice("«", 1).get_slice("»", 0)
		var soft := false
		if why.begins_with("уходит в «") and not why.contains(";"):
			if subj.ends_with("(узел)") and not other.ends_with("(узел)"):
				soft = _soft(other)
			elif other.ends_with("(узел)") and not subj.ends_with("(узел)"):
				soft = _soft(subj)
		if on_steps:
			print("  на ступенях террасы (лежит на пандусе коллизии): " + s2)
		elif soft:
			print("  предмет с физикой поверх мелочи без коллизии: " + s2)
		else:
			keep.append(s2)
			print("  НАРУШЕНИЕ (2-й проход): " + s2)
	r.bad = keep
	return r


## Ступень террасы — 0,2 м: на пандусе коллизии предмет не выше этого над видимой ступенью, см.
const STEP_GAP_CM := 10.0


func _soft(kind: String) -> bool:
	var inf := PropLibrary.info(kind)
	return inf.get("low", false) and inf.get("collide", Vector3.ZERO) == Vector3.ZERO


## Отдельные узлы-предметы: физические предметы и то, что расстановщик поставил узлом.
func _collect(n: Node, acc: Array) -> void:
	if n is MeshInstance3D and n.has_meta("placed_by") and String(n.get_meta("placed_by")) in ["prop_placer", "physics"]:
		acc.append(n)
	for c in n.get_children():
		_collect(c, acc)


## Сравнить пол расстановщика (PlaceWorld) с видимым полом в точках предметов: разница, см.
func _floors(lvl: Node3D, vc) -> void:
	var placer: PropPlacer = lvl.get("_placer")
	var space := lvl.get_world_3d().direct_space_state
	var hist := {}
	var worst := []
	for e: Array in placer.placed:
		var xf: Transform3D = e[1]
		var o := xf.origin
		var a := placer.world.floor_at(o + Vector3.UP * 0.3, 0.6)
		var q := PhysicsRayQueryParameters3D.create(o + Vector3.UP * 0.6, o + Vector3.DOWN * 0.6, VC.GEO_LAYER)
		var hit := space.intersect_ray(q)
		if is_nan(a) or hit.is_empty():
			continue
		var d := roundi(((hit.position as Vector3).y - a) * 100.0)
		hist[d] = int(hist.get(d, 0)) + 1
		if absi(d) >= 1:
			worst.append("%s %s: видимый пол %+d см" % [e[0], placer._where(o), d])
	print("Видимый пол минус пол расстановщика (см → сколько предметов): ", hist)
	for w in worst.slice(0, 30):
		print("   ", w)
