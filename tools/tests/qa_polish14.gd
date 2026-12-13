extends SceneTree
## godot --fixed-fps 30 -s tools/tests/qa_polish14.gd
const OUT := "docs/qa/polish14/"
func _initialize() -> void:
	_run()

func _shot(id: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OUT + id + ".png")
	print("SHOT ", id)

func _key(k: int) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = k
	ev.keycode = k
	ev.pressed = true
	root.push_input(ev)
	ev.pressed = false
	root.push_input(ev)

func _run() -> void:
	await process_frame
	DirAccess.make_dir_recursive_absolute(OUT)
	root.content_scale_size = Vector2i(320, 240)
	SceneLog.enabled = true
	change_scene_to_file("res://scenes/levels/level_1_western_street.tscn")
	await scene_changed
	var lvl = current_scene
	SceneLog.enabled = false
	var vc := preload("res://tools/tests/visible_check.gd").new()
	var menu_floor: float = preload("res://data/level_1_western_street.gd").MENU.origin.y
	var entries := SceneLog.entries.filter(func(e): return e[1].origin.y < menu_floor * 0.5)
	vc.build(lvl, entries, [])
	for i in 4:
		await physics_frame
	var audit := vc.check_all()
	print("СКЛЕП: ", audit.n, " нарушений ", audit.bad)
	vc.holder.queue_free()
	SceneLog.clear()
	await create_timer(0.6).timeout
	await _shot("menu")
	_key(KEY_ENTER)
	lvl._menu._t = 39.0
	await _shot("menu_side")
	_key(KEY_S)
	_key(KEY_ENTER)
	_key(KEY_W)
	_key(KEY_ENTER)
	await _shot("controls")
	_key(KEY_ENTER)
	_key(KEY_S)
	_key(KEY_ENTER)
	_key(KEY_4)
	await create_timer(8.0).timeout
	var pl = lvl._player
	for s in lvl._saints:
		s.process_mode = Node.PROCESS_MODE_DISABLED
	root.get_node("GameState").has_lamp = true
	pl.set_lamp(true, true)
	pl.set_lamp(false, true)
	var cam := Camera3D.new()
	cam.fov = 58
	cam.cull_mask = 0xFFFFF
	lvl.add_child(cam)
	cam.make_current()
	for i in [0,2]:
		var key = lvl._keys._key_nodes[i]
		if key:
			cam.look_at_from_position(key.global_position + Vector3(0,1.52,0.65), key.global_position)
			await create_timer(0.35).timeout
			await _shot("key%d" % i)
	var light := OmniLight3D.new()
	light.light_energy = 1.1
	light.omni_range = 4.0
	cam.add_child(light)
	var survivor = lvl._survivor
	var spot: Vector3 = survivor.global_position
	cam.look_at_from_position(spot + Vector3(0.83,1.15,-1.62), spot + Vector3.UP * 0.57)
	await _shot("survivor")
	var kitchen: Vector3 = lvl.cell_point(24,105)
	cam.look_at_from_position(kitchen + Vector3(0.47,0.55,0.68), kitchen + Vector3.UP * 0.1)
	await _shot("kitchen")
	var steps: Vector3 = lvl.cell_point(16,97)
	cam.look_at_from_position(steps + Vector3(0.2,1.28,0.5), steps)
	await _shot("steps")
	var bodies = preload("res://data/corpse_bake.gd").BODIES
	for i in [3,10,11,1]:
		var xf: Transform3D = bodies["c:%d" % i].xf
		cam.look_at_from_position(xf * Vector3(1.91,0.64,0.2), xf.origin + Vector3.UP * 0.12)
		await _shot("body%d" % i)
		cam.look_at_from_position(xf * Vector3(0.21,1.68,0.0), xf.origin)
		await _shot("above%d" % i)
	unload_current_scene()
	var audio = root.get_node("AudioManager")
	audio.stop_one_shots()
	for key in audio._layers.keys():
		audio.clear_layer(key, 0.01)
	await create_timer(0.5).timeout
	# Звуковой поток освобождает воспроизведение в реальном времени даже с --fixed-fps.
	OS.delay_msec(120)
	await process_frame
	quit(int(audit.n == 0 or not audit.bad.is_empty()))
