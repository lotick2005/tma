extends "res://tools/tests/breakout_check.gd"
## Кадры прорыва из глаз героя: бот проходит концовку, снимки — в важных местах.
## Запуск: xvfb-run -a <godot> --path . --fixed-fps 60 -s tools/tests/qa_breakout.gd -- <папка> [погоня]
## «погоня» — пропустить сцену у ворот: сразу завал и тропа (быстрее).

var _out := ""
var _n := 0
var _done := {}
var _worst := [0, 0]


func _shot(label: String) -> void:
	if _done.has(label):
		return
	_done[label] = true
	_n += 1
	RenderingServer.render_loop_enabled = true
	for i in 2:
		await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.resize(960, 720, Image.INTERPOLATE_NEAREST)
	var tris := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
	var calls := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
	_worst = [maxi(_worst[0], tris), maxi(_worst[1], calls)]
	RenderingServer.render_loop_enabled = false
	img.save_png("%s/%02d_%s.png" % [_out, _n, label])
	print("  кадр %02d %s: треугольников %d, вызовов %d" % [_n, label, tris, calls])


func _run() -> void:
	await process_frame
	var args := OS.get_cmdline_user_args()
	_out = args[0] if args.size() > 0 else "docs/qa/breakout"
	DirAccess.make_dir_recursive_absolute(_out)
	# Рисуются только кадры снимков: без видеокарты остальные съедают почти всё время. Нужен --fixed-fps; если в игре
	# появятся частицы на видеокарте — убрать.
	RenderingServer.render_loop_enabled = false
	_gs = root.get_node("/root/GameState")
	_aw = root.get_node("/root/Awaken")
	await _load(1)
	_gs.lamp_out = true
	if args.size() > 1:
		_lvl.debug_to_gate()
		_lvl._finished = true
		_pl.teleport(_lvl._gate_point + Vector3(0.6, 0.1, 5.7), 0.0)
		await _frames(10)
		await _bo.prewarm()
		_bo.begin()
	else:
		await _to_gates()
	_watch()
	await _wait_run()
	await _shot("управление_вернулось")
	var res := await _sprint()
	print("итог: %s; больше всего треугольников %d, вызовов %d" % [res, _worst[0], _worst[1]])
	quit()


## Снимки по ходу дела — отдельно от бота.
func _watch() -> void:
	var p0 := 0
	while true:
		await process_frame
		if _lvl.has_node("DemoEnd"):
			var de = _lvl.get_node("DemoEnd")
			if de._cross and is_instance_valid(de._cross) and de._cross.visible and de._cross.global_position.distance_to(de._cross_to) < 0.1:
				await _shot("крест_над_скалой")
		match _bo.phase:
			_bo.Phase.RUN:
				if _bo._near_gap() and _bo.pulls == p0:
					await _shot("завал_%d" % (p0 + 1))
				if _bo.pulls > p0 and _bo._busy_pull:
					p0 = _bo.pulls
					await _wait_f(34)
					await _shot("рывок_%d" % p0)
					await _wait_f(12)
					await _shot("рывок_%d_дальше" % p0)
			_bo.Phase.SQUEEZE:
				await _shot("протискивается")
				if _bo.events.get("shoulder", false) and not _done.has("схватили_за_плечо"):
					await _wait_f(12)
					await _shot("схватили_за_плечо")
			_bo.Phase.TRAIL:
				var s: float = _bo.hero_s
				if _bo.events.has("hands") and not _done.has("схватили_руки"):
					await _wait_f(10)
					await _shot("схватили_руки")
				if _bo._faller_t > 0.45:
					await _shot("срывается")
				if _bo._faller_t > 0.9:
					await _shot("упал")
				if _bo._broken and not _done.has("двое_у_края"):
					await _back()
				for e: Array in [[2.0, "ступени"], [10.3, "толчок"], [13.0, "камни"], [20.0, "расселина_впереди"], [22.0, "руки"],
						[37.2, "обегает"], [44.0, "дальше"], [46.4, "мостки"], [50.5, "на_мостках"], [56.0, "за_мостками"],
						[59.0, "обвал_1"], [63.0, "обвал_2"], [68.0, "обвал_3"]]:
					if s >= float(e[0]) and s < float(e[0]) + 2.5:
						await _shot(e[1])
			_bo.Phase.END:
				await _wait_f(12)
				await _shot("удар_в_спину")
				await _wait_f(10)
				await _shot("падает")
				await _wait_f(8)
				await _shot("на_земле")
				return


func _wait_f(n: int) -> void:
	for i in n:
		await process_frame


## Герой за мостками остановился и обернулся: первый падает, двое встали у края.
func _back() -> void:
	_halt = true
	await _wait_f(10)
	var at: Vector2 = _pl.look_at_angles(_bo.trail.point(47.4) + Vector3.UP * 1.2)
	_pl.set_look(at.x, at.y)
	await _shot("обернулся_мостки_рушатся")
	await _wait_f(110)
	await _shot("двое_у_края")
	_halt = false
