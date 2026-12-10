extends SceneTree
## Полировка демо 11 — вступление с солдатами: днём каждый солдат вблизи (щит и копьё в руках), кадры катсцены,
## лоток в панике (не опрокидывается — товар слетает), солдат бросает щит. Ошибки — в логе.
## Запуск: xvfb-run -a <godot> --path . -s tools/tests/qa_intro11.gd -- <папка>

const TIMES := [0.6, 3.0, 9.0]

var _out := ""
var _n := 0
var _cam: Camera3D


func _initialize() -> void:
	_run()


func _shot(label: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png("%s/%03d.png" % [_out, _n])
	var f := FileAccess.open("%s/%03d.txt" % [_out, _n], FileAccess.WRITE)
	f.store_string(label)
	f.close()
	_n += 1


## Кадр своей камерой (катсцена при этом идёт дальше; камера катсцены возвращается).
func _look(from: Vector3, at: Vector3, label: String) -> void:
	var prev := root.get_viewport().get_camera_3d()
	_cam.global_position = from
	_cam.look_at(at)
	_cam.make_current()
	await process_frame
	await _shot(label)
	if prev:
		prev.make_current()


func _run() -> void:
	await process_frame
	_out = OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else "docs/qa/polish11/intro"
	DirAccess.make_dir_recursive_absolute(_out)
	root.content_scale_size = Vector2i(640, 480)
	root.get_node("/root/GameState").intro_done = false
	var lvl: Node3D = (load("res://scenes/levels/level_1_western_street.tscn") as PackedScene).instantiate()
	lvl.set("use_menu", false)  # сразу вступление, без главного меню
	root.add_child(lvl)
	await process_frame
	for c in get_nodes_in_group("click_to_start"):
		c.queue_free()
	paused = false
	_cam = Camera3D.new()
	_cam.fov = 60.0
	lvl.add_child(_cam)
	var intro: Node = lvl.get_node("Intro")
	var crowd = intro.get("_crowd")
	var t0 := Time.get_ticks_msec()
	await _wait(t0, 0.4)
	var pos: PackedVector3Array = crowd.positions()
	var soldiers := []
	for i in crowd.count():
		if String(crowd.get("_people")[i].model.model) == "soldier":
			soldiers.append(i)
	for i: int in soldiers:
		var m: Node3D = crowd.get("_people")[i].model
		var fwd := -m.global_basis.z.normalized()
		await _look(pos[i] + fwd * 2.4 + Vector3.UP * 1.5 + m.global_basis.x.normalized() * 0.6, pos[i] + Vector3.UP * 1.0,
			"Вступление днём: солдат %d (щит и копьё в руках)" % i)
	for t: float in TIMES:
		await _wait(t0, t)
		await _shot("Вступление, %.1f с (кадр катсцены)" % t)
	# Паника: ждём, пока толпа побежит; кадры лотка и солдата, который бросает щит
	while not crowd.get("_people")[0].has("flee"):
		await process_frame
	var tp := Time.get_ticks_msec()
	var dp: Dictionary = intro.get("_day_props")
	var stall: Node3D = dp.stall.root if dp.has("stall") else null
	var thrower := -1
	for i: int in soldiers:
		if String(intro.get("_d").crowd[i][5]) == "shield":
			thrower = i
	for t: float in [0.6, 1.2, 2.2, 3.5]:
		await _wait(tp, t)
		if thrower >= 0:
			var p: Vector3 = crowd.positions()[thrower]
			var home: Vector3 = pos[thrower]
			await _look(home + Vector3(-2.2, 2.4, 2.0), home + Vector3.UP * 0.2, "Паника +%.1f с: патрульный бросает щит (там, где стоял)" % t)
		if stall:
			var s := stall.global_position
			await _look(s + stall.global_basis.z * -3.2 + Vector3.UP * 1.6 + stall.global_basis.x * 0.8, s + Vector3.UP * 0.4,
				"Паника +%.1f с: лоток толкнули — стоит, товар слетел" % t)
	await _wait(tp, 5.0)
	await _shot("Паника +5 с (кадр катсцены)")
	print("Вступление: кадров %d" % _n)
	quit()


func _wait(t0: int, t: float) -> void:
	while (Time.get_ticks_msec() - t0) / 1000.0 < t:
		await process_frame
