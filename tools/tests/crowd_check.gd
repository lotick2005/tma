extends SceneTree
## godot --headless --fixed-fps 30 -s tools/tests/crowd_check.gd
func _initialize() -> void:
	_run()

func _run() -> void:
	await process_frame
	var lvl = load("res://scenes/levels/level_1_western_street.tscn").instantiate()
	lvl.use_menu = false
	root.add_child(lvl)
	var intro = lvl._intro
	intro.waiting = true
	intro.panic()
	var crowd = intro._crowd
	var bad := {}
	var pts: Dictionary = intro._points()
	var start: Vector3 = intro._messenger.global_position
	for corner in [pts.m_corner, lvl.map_point(intro._d.messenger.corner)]:
		var last := start
		for point in intro._detour(start, PackedVector3Array([pts.m_path,corner,pts.m_stop,pts.m_flee])):
			if not intro._clear_path(Vector2(last.x,last.z), Vector2(point.x,point.z)):
				print("Вестник ", last, " → ", point)
				bad["messenger"] = true
			last = point
	var count := 0
	for i in crowd.count():
		var person = crowd._people[i]
		if not person.has("flee"):
			continue
		count += 1
		var prev: Vector3 = person.pos
		for point in person.flee.route:
			if not intro._clear_path(Vector2(prev.x, prev.z), Vector2(point.x, point.z)):
				print("Пересечение ", i, " ", prev, " → ", point)
				bad[i] = true
			prev = point
	for frame in 600:
		await process_frame
		for i in crowd.count():
			var person = crowd._people[i]
			if person.has("flee"):
				for rect in crowd.obstacles:
					if rect.has_point(Vector2(person.pos.x, person.pos.z)):
						bad[i] = true
	print("Бегущих ", count, ", препятствий ", crowd.obstacles.size(), ", нарушений ", bad)
	quit(int(not bad.is_empty() or count == 0 or crowd.obstacles.is_empty()))
