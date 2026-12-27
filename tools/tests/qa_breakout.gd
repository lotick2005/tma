extends "res://tools/tests/breakout_check.gd"
## Кадры прорыва из глаз героя: сцена идёт сама, снимок — каждые STEP секунд.
## Запуск: xvfb-run -a <godot> --path . --fixed-fps 60 -s tools/tests/qa_breakout.gd -- <папка> [шаг, с] [с какой секунды] [по какую]

var _out := ""
var _worst := [0, 0]


func _shot(label: String) -> void:
	RenderingServer.render_loop_enabled = true
	for i in 2:
		await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	var tris := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
	var calls := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
	_worst = [maxi(_worst[0], tris), maxi(_worst[1], calls)]
	RenderingServer.render_loop_enabled = false
	img.save_png("%s/%s.png" % [_out, label])


func _run() -> void:
	await process_frame
	var args := OS.get_cmdline_user_args()
	_out = args[0] if args.size() > 0 else "docs/qa/breakout"
	var step := float(args[1]) if args.size() > 1 else 0.5
	var from := float(args[2]) if args.size() > 2 else 0.0
	var till := float(args[3]) if args.size() > 3 else 99.0
	DirAccess.make_dir_recursive_absolute(_out)
	# Рисуются только кадры снимков: без видеокарты остальные съедают почти всё время
	RenderingServer.render_loop_enabled = false
	_gs = root.get_node("/root/GameState")
	_aw = root.get_node("/root/Awaken")
	await _load(1)
	await _start_scene()
	var t := 0.0
	var next := from
	while not _ended and t < till:
		await physics_frame
		t += 1.0 / 60.0
		if t >= next:
			next += step
			await _shot("%05.2f_%s_%.1f" % [t, _bo.Phase.keys()[_bo.phase], _bo.hero_s])
	print("СЦЕНА %.1f с; больше всего треугольников %d, вызовов %d; ближе всего двое — %.2f м; застрял %d" % [t, _worst[0], _worst[1],
		_bo.closest, _bo.stuck])
	quit()
