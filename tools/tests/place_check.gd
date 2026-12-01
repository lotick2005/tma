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
	quit()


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
