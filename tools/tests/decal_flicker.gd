extends SceneTree
## Полировка демо 8, п. 2 — мерцают ли кровь и прочие плоские пятна с полом (z-fighting) при медленном движении камеры.
## Во тьме, свет как у светильника в руке. Три места (лужа на главной дороге, след волочения, кровь в гончарне);
## в каждом камера на высоте глаз в 4,5 м от пятна медленно едет вбок (по 3 мм за кадр, 24 кадра) и смотрит на пятно.
## Два прохода: «без сдвига глубины» (depth_pull = 0 у материалов крови, следов, пыли и плоского) и «как в игре».
## Кадры — в папку; мерцание считает tools/tests/decal_flicker.py (пиксели, которые туда-сюда-обратно меняются за
## три кадра подряд, — признак z-fighting; честное движение камеры меняет картинку плавно).
## В браузере буфер глубины бывает 16-битным — точность хуже в сотни раз, мерцание видно уже с 3–4 м; здесь (24 бита)
## это воспроизводится ближней плоскостью камеры NEAR = 0,001 м вместо 0,05 (точность ∝ near).
## Запуск (нужно окно): xvfb-run -a <godot> --path . -s tools/tests/decal_flicker.gd -- <папка>

const QaDark := preload("res://tools/tests/qa_dark.gd")
const FRAMES := 24
const STEP := 0.003
const DIST := 4.5
const NEAR := 0.001

var _lvl: Node3D


func _initialize() -> void:
	_run()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out := args[0] if args.size() > 0 else "/tmp/decal_flicker"
	await process_frame
	root.get_node("/root/GameState").intro_done = true
	_lvl = (load("res://scenes/levels/level_1_western_street.tscn") as PackedScene).instantiate()
	root.add_child(_lvl)
	for i in 5:
		await process_frame
	var q: QuarterBuilder = _lvl.get("_quarter")
	# Места: первое пятно своего вида у клетки (колонка, ряд)
	var places := [["лужа на главной дороге", "blood_pool", Vector2i(20, 154)],
		["след волочения", "blood_trail_", Vector2i(13, 122)],
		["кровь в гончарне", "blood_pool", Vector2i(5, 161)]]
	var mats: Array[ShaderMaterial] = [PropLibrary.blood_material(), PropLibrary.trail_material(), PropLibrary.dust_material(), PropLibrary.flat_material()]
	var qa := QaDark.new(self, _lvl, out)
	await qa.setup()
	qa.cam.near = NEAR
	# Как в игре: внутреннее разрешение 320×240 (дрожание вершин — по его пикселям)
	root.content_scale_size = Vector2i(320, 240)
	for pi in places.size():
		var pl: Array = places[pi]
		var want := Vector3(q.x0 + pl[2].x + 0.5, 0.0, q.z0 + pl[2].y + 0.5)
		var best: Array = []
		var bd := INF
		for it: Array in PropRegistry.items():
			if String(it[0]).begins_with(pl[1]):
				var o: Vector3 = (it[1] as Transform3D).origin
				var d := Vector2(o.x - want.x, o.z - want.z).length()
				if d < bd:
					bd = d
					best = it
		if best.is_empty():
			continue
		var target: Vector3 = (best[1] as Transform3D).origin
		var dirs := qa.free_dirs(target, DIST)
		var d: Vector3 = dirs[0] if not dirs.is_empty() else Vector3(1, 0, 0)
		var g := qa.world.floor_at(target + d * DIST + Vector3.UP, 1.0, 3.0)
		var eye := Vector3(target.x, (target.y if is_nan(g) else g) + QaDark.EYE, target.z) + d * DIST
		var side := Vector3(-d.z, 0.0, d.x)
		for pass_i in 2:
			for m in mats:
				m.set_shader_parameter("depth_pull_base", 0.0 if pass_i == 0 else 0.01)
				m.set_shader_parameter("depth_pull_k", 0.0 if pass_i == 0 else 0.006)
			for f in FRAMES:
				var lbl := "%d|%s|%s|%d" % [pi, pl[0], "без сдвига" if pass_i == 0 else "как в игре", f]
				await qa.shot_from(eye + side * STEP * f, target, lbl, true, 2)
		print("%s: %s у %s" % [pl[0], best[0], target])
	print("Кадров: %d → %s" % [qa.n, out])
	quit()
