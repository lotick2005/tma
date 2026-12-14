extends SceneTree
## godot --fixed-fps 60 -s tools/tests/qa_polish15.gd
const OUT := "docs/qa/polish15/"
var failed := 0
var render := DisplayServer.get_name() != "headless"

func _initialize() -> void:
	_run()

func _shot(id: String) -> void:
	if render:
		await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(OUT + id + ".png")

func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ", label)
	if not ok:
		failed += 1

func _drag(pl, point: Vector3, motion: Vector2) -> void:
	var angles: Vector2 = pl.look_at_angles(point)
	pl.set_look(angles.x, angles.y)
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_RIGHT
	click.pressed = true
	root.push_input(click)
	var drag := InputEventMouseMotion.new()
	drag.relative = motion
	drag.screen_relative = motion
	root.push_input(drag)
	click.pressed = false
	root.push_input(click)

func _run() -> void:
	await process_frame
	DirAccess.make_dir_recursive_absolute(OUT)
	root.content_scale_size = Vector2i(320, 240)
	var gs = root.get_node("GameState")
	gs.intro_done = true
	change_scene_to_file("res://scenes/levels/level_1_western_street.tscn")
	await scene_changed
	var lvl = current_scene
	for i in 12:
		await physics_frame
	paused = false
	var pl = lvl._player
	for s in lvl._saints:
		s.process_mode = Node.PROCESS_MODE_DISABLED
	pl.locked = true
	var hub = lvl._refuge
	check(hub.screens.size() == 6, "six screens")
	check(hub.targets.size() == 2, "two discs")
	var cam := Camera3D.new()
	cam.fov = 58
	cam.cull_mask &= ~((1 << (pl.BODY_LAYER-1)) | (1 << (pl.VIEW_LAYER-1)) | (1 << (pl.HEAD_LAYER-1)))
	lvl.add_child(cam)
	cam.make_current()
	var light := OmniLight3D.new()
	light.light_energy = 1.1
	light.omni_range = 4.0
	cam.add_child(light)
	lvl.get_node("ClickToStart").blocked = true
	var siege = lvl._siege
	check(siege.chest != null, "chest")
	if siege.chest:
		var origin: Vector3 = siege.global_position
		print("chest ", siege.chest.position)
		pl.teleport(origin + Vector3(0,0,2.24),0)
		pl.locked = false
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		await physics_frame
		await physics_frame
		cam.look_at_from_position(origin + Vector3(0,1.34,2.94), origin + Vector3.UP*0.68)
		await _shot("door")
		_drag(pl, siege.pivot.get_child(0).global_position, Vector2(0,-158))
		check(siege.pivot.rotation.y > 0.1 and siege.pivot.rotation.y < 0.4, "crack")
		await physics_frame
		_drag(pl, siege.pivot.get_child(0).global_position, Vector2(0,-90))
		check(siege.pivot.rotation.y < 0.05, "close")
		await physics_frame
		_drag(pl, siege.chest.global_position + Vector3.UP*0.26, Vector2(260,0))
		check(absf(siege.chest.position.x)<0.1, "barricade")
		siege.visitor.position.z = -0.18
		lvl._keys._msg_t = 0
		siege.elapsed = 7.99
		await create_timer(0.35).timeout
		check(siege.held, "stopped")
		cam.look_at_from_position(origin + Vector3(0,1.27,2.88), origin + Vector3.UP*0.52)
		await _shot("barricade")
		_drag(pl, siege.chest.global_position + Vector3.UP*0.23, Vector2(-270,0))
		siege.elapsed = 9.39
		await create_timer(0.35).timeout
		check(not siege.held and siege.pivot.rotation.y > 0.5, "breach")
		cam.look_at_from_position(origin + Vector3(-0.69,1.46,2.38), origin + Vector3.UP*1.12)
		await _shot("breach")
		siege.reset()
		pl.locked = true
	var guard = lvl._saints[0]
	var guard_start: Transform3D = guard.global_transform
	var idx := 0
	for screen in hub.screens:
		var at: Vector3 = screen.global_position
		var eye: Vector3 = screen.to_global(Vector3(-0.58,1.35,-2.38))
		cam.look_at_from_position(eye, at + Vector3.UP)
		pl.teleport(at, 0)
		gs.lamp_out = false
		await physics_frame
		await physics_frame
		check(pl.cover == screen and not pl.concealed_from(eye), "standing %s" % at)
		pl.crouch(true)
		check(pl.concealed_from(eye) and not pl.concealed_from(at), "cloth")
		guard.global_position = screen.to_global(Vector3(0,0,-0.96))
		check(guard._player_hidden(), "saint loses sight")
		guard.global_transform = guard_start
		gs.lamp_out = true
		check(not pl.concealed_from(eye) and not guard._player_hidden(), "lamp")
		gs.lamp_out = false
		pl.teleport(eye - Vector3.UP*1.3, PI)
		await _shot("hide%d" % idx)
		idx += 1
	var spot: Vector3 = lvl._survivor.global_position
	cam.look_at_from_position(spot + Vector3(0.83,1.15,-1.62), spot + Vector3.UP * 0.64)
	pl.teleport(spot + Vector3(0.83,0,-1.62),0)
	await create_timer(0.7).timeout
	check(hub._speaks, "survivor notices player")
	await _shot("survivor")
	gs.lamp_out = true
	await create_timer(0.7).timeout
	check(lvl._survivor.anim == "kneel_inspect", "survivor fears light")
	await _shot("fear")
	gs.lamp_out = false
	for kind in hub.targets.keys():
		var disc = hub.targets[kind]
		var at: Vector3 = disc.global_position
		var dir: Vector3 = -disc.global_basis.z
		print(kind, " ", at, " ", dir)
		cam.look_at_from_position(at + dir*1.85, at)
		await _shot(kind)
		var rock = lvl._phys.spawn("stone_throw", at + dir * 1.25, 0.0, false)
		rock.launch(-dir*9.0 + Vector3.UP*0.68, Vector3.ZERO)
		await create_timer(0.45).timeout
		check(gs.bolt_open if kind == "latch_pin" else hub._ring > 0.0, kind)
		lvl._phys.forget(rock)
		rock.queue_free()
	var hearth: Vector3 = lvl.cell_point(17,90)
	cam.look_at_from_position(hearth + Vector3(1.0,1.1,1.55), hearth + Vector3.UP*0.63)
	await create_timer(1.1).timeout
	await _shot("ash")
	print("FAILED ", failed)
	unload_current_scene()
	await create_timer(0.5).timeout
	quit(int(failed > 0))
