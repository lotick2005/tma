extends SceneTree
## Полировка демо 11, п. 5 — кадры удара первого святого: в момент, когда камень ближе всего к голове жертвы (сбоку и
## спереди). Запуск: xvfb-run -a <godot> --path . -s tools/tests/qa_first_saint11.gd -- <папка>
const QaDark := preload("res://tools/tests/qa_dark.gd")


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	var out: String = OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else "docs/qa/polish11/first_saint"
	root.get_node("/root/GameState").intro_done = true
	var lvl: Node3D = (load("res://scenes/levels/level_1_western_street.tscn") as PackedScene).instantiate()
	root.add_child(lvl)
	for i in 10:
		await process_frame
	var qa = QaDark.new(self, lvl, out)
	qa.hide_saints = false
	await qa.setup()
	var fs: Node3D = lvl.get("_first_saint")
	fs.visible = true
	var head: Vector3 = lvl._victim_head()
	fs.strike_target = head
	fs.start_strikes()
	fs.strike_steady(true)
	var shots := 0
	var near := false
	for i in 900:
		await process_frame
		var d: float = (fs.stone_point() as Vector3).distance_to(head)
		if d < 0.1 and not near and shots < 2:
			near = true
			var side := (head - fs.global_position)
			side.y = 0.0
			var perp := Vector3(-side.z, 0.0, side.x).normalized()
			paused = true
			# Сбоку — с той стороны, где не стена
			var q := PhysicsRayQueryParameters3D.create(head + Vector3.UP * 0.9, head + perp * 1.6 + Vector3.UP * 0.9)
			if not lvl.get_world_3d().direct_space_state.intersect_ray(q).is_empty():
				perp = -perp
			await qa.shot_from(head + perp * 1.3 + Vector3.UP * 0.9 - side.normalized() * 0.6, head + Vector3.UP * 0.2,
				"Первый святой: камень опускается на голову (сбоку), до головы %.2f м" % d, true)
			await qa.shot_from(head + side.normalized() * 1.5 + Vector3.UP * 1.1, head + Vector3.UP * 0.2,
				"Первый святой: удар по голове (спереди)", true)
			paused = false
			shots += 1
		elif d > 0.3:
			near = false
	quit()
