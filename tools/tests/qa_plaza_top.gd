extends SceneTree
## Полировка демо 10 — площадь вступления сверху (ортографическая камера, срез выше 4 м: арки и леса не мешают) с сеткой
## точек карты через 5 м (подписи — x, y): где стоят лотки, товар и люди толпы. Днём, до паники.
## Запуск: xvfb-run -a <godot> --path . -s tools/tests/qa_plaza_top.gd -- <файл.png> [--dark]

const D := preload("res://data/level_1_western_street.gd")
const SIZE := 28.0
const PX := 1024


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	var args := OS.get_cmdline_user_args()
	var out: String = args[0] if args.size() > 0 else "plaza_top.png"
	var dark := args.has("--dark")
	root.get_node("/root/GameState").intro_done = dark
	var lvl: Node3D = (load("res://scenes/levels/level_1_western_street.tscn") as PackedScene).instantiate()
	lvl.set("use_menu", false)  # сразу вступление, без главного меню
	root.add_child(lvl)
	await process_frame
	for c in get_nodes_in_group("click_to_start"):
		c.queue_free()
	if not dark and lvl.has_node("Intro"):
		lvl.get_node("Intro").process_mode = Node.PROCESS_MODE_DISABLED
	paused = false
	for i in 10:
		await physics_frame
	if dark and lvl.call("is_day"):
		lvl.call("toggle_day")
	if dark:
		lvl.call("toggle_day")
	root.content_scale_size = Vector2i(PX, PX)
	root.size = Vector2i(PX, PX)
	var center: Vector3 = lvl.call("map_point", Vector2(-12.0, -8.0))
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = SIZE
	cam.near = 24.0
	cam.far = 60.0
	lvl.add_child(cam)
	cam.global_position = center + Vector3(0.0, 28.0, 0.0)
	cam.rotation = Vector3(-PI * 0.5, 0.0, 0.0)
	cam.current = true
	var pl := lvl.get_node_or_null("Player")
	if pl:
		pl.visible = false
	for i in 6:
		await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_viewport().get_texture().get_image()
	# Сетка точек карты через 5 м
	var w := img.get_width()
	for gx in range(-40, 35, 5):
		for gy in range(-40, 30, 5):
			var p: Vector3 = lvl.call("map_point", Vector2(gx, gy))
			var u := int((p.x - center.x) / SIZE * w + w * 0.5)
			var v := int((p.z - center.z) / SIZE * w + w * 0.5)
			for d in range(-4, 5):
				for q in [Vector2i(u + d, v), Vector2i(u, v + d)]:
					if q.x >= 0 and q.y >= 0 and q.x < w and q.y < w:
						img.set_pixelv(q, Color(1, 0, 1) if gx % 10 == 0 and gy % 10 == 0 else Color(0, 0.6, 1))
	img.save_png(out)
	print("Площадь сверху: %s (центр карты −12, −8; %.0f м; сетка — 5 м карты, малиновые — кратные 10)" % [out, SIZE])
	quit()
