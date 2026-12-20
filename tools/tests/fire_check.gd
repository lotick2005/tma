extends SceneTree
## godot --headless --fixed-fps 60 -s tools/tests/fire_check.gd
var failed := 0
var player
var saint


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ", label)
	if not ok:
		failed += 1


func observe(at: Vector3, crouched: bool, lit: bool) -> void:
	player.teleport(at,0)
	player.crouch(crouched)
	saint.setup(at + Vector3.BACK*4.0,0,[],saint.State.PRAY)
	check(saint._clear_to(at + Vector3.UP), "clear view at 4 m")
	saint._look(1.0)
	check(saint.state == (saint.State.ALERT if lit else saint.State.PRAY),
			"lit=%s crouched=%s at %s" % [lit,crouched,at])
	check((saint._lamp_seen_cool > 0) == lit, "shared light cooldown")


func _run() -> void:
	await process_frame
	root.get_node("GameState").intro_done = true
	change_scene_to_file("res://scenes/levels/level_1_western_street.tscn")
	await scene_changed
	for i in 12:
		await physics_frame
	paused = false
	player = current_scene._player
	player.locked = false
	player.set_lamp(false,true)
	saint = current_scene._saints[0]
	var gate: Vector3 = current_scene.cell_point(22,0)
	var source: OmniLight3D
	for light in get_nodes_in_group("exposing_fires"):
		if light.global_position.distance_to(gate) < 6 and light.omni_range > 8:
			source = light
			break
	check(source != null,"gate brazier")
	if source:
		var at := Vector3(source.global_position.x,gate.y,gate.z+5.0)
		observe(at,false,true)
		observe(at,true,true)
		observe(current_scene.cell_point(21,14),false,false)
		# Стена закрывает огни, но оставляет святому прямой вид на игрока.
		var wall := StaticBody3D.new()
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(12,4,0.3)
		shape.shape = box
		wall.add_child(shape)
		current_scene.add_child(wall)
		wall.global_position = at + Vector3(0,1,-1)
		await physics_frame
		observe(at,false,false)
	print("FAILED ",failed)
	quit(1 if failed else 0)
