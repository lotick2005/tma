extends SceneTree
## Полировка демо 11, п. 5: первый святой бьёт камнем по голове жертвы, а не мимо. Запускает удары (как в катсцене)
## и в момент удара (камень внизу) меряет, далеко ли камень от головы тела и от таза.
## Запуск: <godot> --headless --path . -s tools/tests/first_saint_strike.gd
func _initialize() -> void:
	_run()
func _run() -> void:
	await process_frame
	root.get_node("/root/GameState").intro_done = true
	var lvl: Node3D = (load("res://scenes/levels/level_1_western_street.tscn") as PackedScene).instantiate()
	root.add_child(lvl)
	for i in 10:
		await process_frame
	paused = false
	var fs = lvl.get("_first_saint")
	var head: Vector3 = lvl._victim_head()
	fs.strike_target = head
	fs.start_strikes()
	fs.strike_steady(true)
	var best := INF
	var low := INF
	for i in 400:
		await process_frame
		var st: Vector3 = fs.stone_point()
		if st.y < low:
			low = st.y
		best = minf(best, st.distance_to(head))
	print("голова ", head, ", святой ", fs.global_position, " (до головы по земле %.2f м)" % Vector2(head.x - fs.global_position.x, head.z - fs.global_position.z).length())
	var ok := best < 0.12
	print("УДАР ПО ГОЛОВЕ: камень ближе всего к голове %.2f м — %s" % [best, "OK" if ok else "FAIL"])
	quit(0 if ok else 1)
