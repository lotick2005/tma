extends Node3D
## Space cycles views. F lights the tent.
var camera := Camera3D.new()
var views := {}
var index := 0
var first := CampTent.new()


func _ready() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("101422")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("727e94")
	env.ambient_light_energy = 0.38
	camera.fov = 56
	camera.environment = env
	add_child(camera)
	var lamp := OilLamp.new()
	var light := OmniLight3D.new()
	light.name = "Light"
	lamp.add_child(light)
	lamp.position = Vector3(0.41, -0.32, -0.78)
	lamp.light_range = 8
	lamp.light_energy = 4
	camera.add_child(lamp)
	var floor_mesh := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(150, 150)
	floor_mesh.mesh = plane
	var earth := StandardMaterial3D.new()
	earth.albedo_color = Color("544134")
	floor_mesh.material_override = earth
	add_child(floor_mesh)
	for kind in ["tent", "tent_closed", "tent_fallen", "tent_command"]:
		var tent := first if kind == "tent" else CampTent.new()
		tent.kind = kind
		tent.position.x = views.size() * 9
		add_child(tent)
		var k := 1.46 if kind == "tent_command" else 1.0
		views[kind] = [tent.position + Vector3(1.95, 1.52, -4.4)*k, tent.position + Vector3.UP*0.83*k]
	views.fire = views.tent
	_show_view()
	if "--qa" in OS.get_cmdline_user_args():
		await get_tree().physics_frame
		_check_entry()
		for key in views:
			index = views.keys().find(key)
			_show_view()
			if key == "fire":
				first.ignite()
				await get_tree().create_timer(1.8).timeout
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_jpg("res://docs/qa/camp/%s.jpg" % key, 0.92)
		get_tree().quit()


func _check_entry() -> void:
	var q := PhysicsShapeQueryParameters3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.3
	q.shape = capsule
	for h in [1.4, 1.8]:
		capsule.height = h
		q.transform = Transform3D(Basis.IDENTITY, Vector3(0,h/2,-1.5))
		assert(get_world_3d().direct_space_state.intersect_shape(q).is_empty() == (h == 1.4))


func _show_view() -> void:
	var view: Array = views.values()[index]
	camera.look_at_from_position(view[0], view[1])


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_pressed():
		if event.keycode == KEY_SPACE:
			index = (index + 1) % views.size()
			_show_view()
		if event.keycode == KEY_F:
			first.ignite()
