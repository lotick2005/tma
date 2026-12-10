extends SceneTree
## Полировка демо 9 — вступление по-настоящему (толпа с новыми моделями, товар на лотках): кадры катсцены в моменты
## times (с) и ошибки в логе. Запуск: xvfb-run -a <godot> --path . -s tools/tests/qa_intro9.gd -- <папка>

const TIMES := [0.6, 3.0, 6.0, 10.0]


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	var out: String = OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else "docs/qa/polish9/intro"
	DirAccess.make_dir_recursive_absolute(out)
	root.content_scale_size = Vector2i(640, 480)
	root.get_node("/root/GameState").intro_done = false
	var lvl: Node3D = (load("res://scenes/levels/level_1_western_street.tscn") as PackedScene).instantiate()
	lvl.set("use_menu", false)  # сразу вступление, без главного меню
	root.add_child(lvl)
	await process_frame
	for c in get_nodes_in_group("click_to_start"):
		c.queue_free()
	paused = false
	var t0 := Time.get_ticks_msec()
	var n := 0
	for t: float in TIMES:
		while (Time.get_ticks_msec() - t0) / 1000.0 < t:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_viewport().get_texture().get_image().save_png("%s/%03d.png" % [out, n])
		var f := FileAccess.open("%s/%03d.txt" % [out, n], FileAccess.WRITE)
		f.store_string("Вступление, %.1f с" % t)
		f.close()
		n += 1
	print("Вступление: кадров %d" % n)
	quit()
