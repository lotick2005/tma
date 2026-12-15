extends SceneTree
## godot --fixed-fps 60 -s tools/tests/qa_polish16.gd
const OUT := "docs/qa/polish17/"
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
	check(hub.screens.size() == 3, "three screens")
	check(hub.targets.size() == 1, "market disc")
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
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	var first := InputEventMouseButton.new()
	first.button_index = MOUSE_BUTTON_LEFT
	first.pressed = true
	root.push_input(first)
	first.pressed = false
	root.push_input(first)
	check(gs.clicked_once, "audio unlocked")
	gs.lamp_out = false
	pl.locked = false
	var y = lvl._yard
	check(y.pottery.size()==2,"two jars")
	var well: Vector3 = y.well.global_position
	var boards: Vector3 = y.slats.to_global(Vector3(0,1.2,-0.23))
	cam.look_at_from_position(boards + Vector3(1.78,0.28,0), boards)
	pl.teleport(boards+Vector3(1.5,-1.2,0),0)
	await _shot("slats")
	await _throw(lvl,boards,Vector3.RIGHT)
	check(y.stage == y.Stage.LOOSE,"boards split")
	await _shot("handle")
	await _use(lvl,y.handle.global_position)
	check(y.stage == y.Stage.CARRIED,"handle taken")
	pl.teleport(well + Vector3(0.6,0,-1.46),PI)
	cam.look_at_from_position(well + Vector3(1.46,1.58,-2.16), well+Vector3.UP*0.88)
	await _use(lvl, well+Vector3.UP*1.35)
	check(y.stage == y.Stage.FITTED,"fitted")
	await _shot("well")
	check(not y.pail.visible and not y.key.visible,"out of reach")
	await _use(lvl, well+Vector3.UP*1.35)
	await create_timer(1.2).timeout
	check(y.raised>0.4 and y.raised<0.7,"partial lift")
	await create_timer(1.4).timeout
	check(y.stage == y.Stage.RAISED,"raised")
	cam.look_at_from_position(well+Vector3(0.42,1.71,-0.69),y.key.global_position)
	await _shot("key")
	await _use(lvl, y.key.global_position)
	check(y.stage == y.Stage.KEY,"well key")
	for jar in y.pottery:
		if is_instance_valid(jar):
			var at: Vector3 = jar.global_position + Vector3.UP*0.32
			await _throw(lvl,at,Vector3.LEFT)
			check(not is_instance_valid(jar),"jar shatters")
	var chest: Vector3 = y.chest.global_position
	pl.teleport(chest + Vector3.BACK*1.52, 0)
	cam.look_at_from_position(chest+Vector3(0.77,1.29,1.78), chest+Vector3.UP*0.56)
	await _shot("chest")
	await _use(lvl, chest+Vector3.UP*0.65)
	check(pl.nook=="chest","inside chest")
	await create_timer(0.55).timeout
	check(abs(y.lid.rotation.x)<0.05, "lid closed")
	await _eye(pl,cam,"inside_chest")
	await _use(lvl,chest+Vector3.UP*0.6)
	check(pl.nook=="","left chest")
	var tested := {}
	for entry in y.furniture:
		var kind: String = entry[0]
		var at: Vector3 = entry[1].origin
		if kind=="bed" and at.x < -8:
			continue
		if tested.has(kind):
			continue
		var dir := Vector3.LEFT if kind=="bed" else Vector3.FORWARD
		pl.teleport(at+dir*1.48,0)
		await _use(lvl,at+Vector3.UP*0.42)
		check(pl.nook==kind,kind)
		await _eye(pl,cam,"inside_"+kind)
		if pl.nook == kind:
			tested[kind]=true
			await _use(lvl,at)
	check(tested.size()==1 and not tested.has("bed"),"only tables")
	for door in y.doors:
		pl.teleport(door[0]+Vector3(0,-1.25,1.3),0)
		await create_timer(0.35).timeout
		check(door[2]>0,door[1])
	var spot: Vector3 = hub.survivor.global_position
	pl.teleport(spot+Vector3(0.83,0,-1.62),0)
	await create_timer(0.5).timeout
	check(hub._speaks,"conversation")
	pl.teleport(lvl.cell_point(20,128),PI)
	await create_timer(0.5).timeout
	pl.teleport(spot+Vector3(0.83,0,-1.62),0)
	await create_timer(0.25).timeout
	check(hub.departed and hub.trail.visible and not hub.survivor.visible,"return")
	cam.look_at_from_position(spot+Vector3(-0.49,1.52,-2.2),spot+Vector3(0.88,0,-0.85))
	await _shot("trail")
	var screen = hub.screens[-1]
	var guard = lvl._saints[0]
	pl.teleport(screen.global_position,0)
	pl.locked = true
	pl.crouch(true)
	await physics_frame
	await physics_frame
	pl.locked = false
	pl.process_mode = Node.PROCESS_MODE_DISABLED
	guard.global_position = screen.to_global(Vector3(0,0,1.45))
	guard.rotation.y = screen.rotation.y
	guard.patrol.assign([lvl.cell_point(21,54)])
	guard.state = guard.State.SEARCH
	guard._search_left = 5
	guard.process_mode = Node.PROCESS_MODE_INHERIT
	await create_timer(1.15).timeout
	check(guard._bow > 0.5,"saint listening")
	cam.look_at_from_position(screen.to_global(Vector3(2.4,1.21,1.5)),screen.to_global(Vector3(0,1,-0.7)))
	await _shot("listen")
	await create_timer(6.7).timeout
	check(guard.state == guard.State.WANDER and guard.global_position.distance_to(pl.global_position)>2.5,"saint leaves cover")
	print("FAILED ",failed)
	unload_current_scene()
	var audio = root.get_node("AudioManager")
	audio.stop_one_shots()
	for key in audio._layers.keys():
		audio.clear_layer(key, 0.01)
	await create_timer(3.0).timeout
	quit(int(failed>0))


func _eye(pl,cam,id: String) -> void:
	pl.eye_camera().make_current()
	await _shot(id)
	cam.make_current()


func _throw(lvl, at: Vector3, dir: Vector3) -> void:
	var rock = lvl._phys.spawn("stone_throw", at + dir*0.95, 0.0, false)
	rock.launch(-dir*9.0+Vector3.UP*0.49,Vector3.ZERO)
	await create_timer(0.55).timeout
	lvl._phys.forget(rock)
	rock.queue_free()


func _use(lvl,point: Vector3) -> void:
	await physics_frame
	await physics_frame
	var pl = lvl._player
	var angles: Vector2 = pl.look_at_angles(point)
	pl.set_look(angles.x,angles.y)
	print("ACTION ", lvl._keys._target())
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_RIGHT
	click.pressed = true
	if render:
		root.push_input(click)
	else:
		lvl._keys.interact()
	click.pressed = false
	root.push_input(click)
